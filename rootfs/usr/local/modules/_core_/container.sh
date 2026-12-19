#!/bin/sh

ENGINE=firecracker
# For debugging: "--debug --debug-log=/var/log/runsc/"
RUNSC_DEBUG=""
GVISOR_OS_MASKED="hardware-app rpi-eeprom-update openipmi smartmontools NetworkManager NetworkManager-wait-online NetworkManager-dispatcher avahi-daemon wpa_supplicant docker containerd"

helper() {
echo "*******************************************************"
echo "Usage for container [-c -h -i -l -p -r -s -w] [-u cloudname] module"
echo "c:	Create"
echo "h:	Print this usage and exit"
echo "i:	Init"
echo "l:	List the containers and their state (running, suspended, stopped)"
echo "p:	Power off properly: stop the app, sync the disk"
echo "r:	Resume"
echo "s:	Suspend"
echo "u c:	Use with cloudname"
echo "w:	Wake: start or resume if not running"
exit 0
}

ACTION="nothing"
CLOUD=""
while getopts chilprsu:w opt; do
	case "$opt" in
		c) ACTION="create";;
		h) helper;;
		i) ACTION="init";;
		l) ACTION="list";;
		p) ACTION="poweroff";;
		r) ACTION="resume";;
		s) ACTION="suspend";;
		u) CLOUD=$OPTARG;;
		w) ACTION="wake";;
	esac
done
shift $((OPTIND -1))
MODULE=$1

if [ "m`id -u`" != "m0" ]; then
	echo "You need to be root"
	exit 0
fi

status() {
	# The _os_ container has no better-auth above it
	[ "$MODULE" = "_os_" ] && return
	if [ -n "$CLOUD" ]; then
		echo "#status $1"
	else
		echo "{ \"a\":\"status\", \"module\":\"$MODULE\", \"state\":\"$1\" }" | websocat -1 ws://localhost:8094
	fi
}

# App container of scenario hardware (no -u), always gVisor: the app runs as natively, only its memory is in the sandbox.
# Root of the sandbox = root of the host, /disk bound, network of the host (127.0.0.1 = databases, minio, postfix...)
hostRoot() {
	[ "$ENGINE" = "gvisor" ] && [ -z "$CLOUD" ] && [ "$MODULE" != "_os_" ]
}

# IP: 10.<CLOUD_ID / 256>.<CLOUD_ID % 256>.<container.id> (.1 for _os_, 2...254 for modules)
cloudNet() {
	if [ -n "$CLOUD" ]; then
		read -r CLOUD_ID REST < "/var/virtualization/cloud/$CLOUD/haproxy"
	else
		CLOUD_ID=$(jq -r ".info.cloudID" /disk/admin/modules/_config_/_core_.json 2>/dev/null)
	fi
	case "$CLOUD_ID" in ""|*[!0-9]*) echo "No cloud ID"; exit 1;; esac
	NET="10.$((CLOUD_ID / 256)).$((CLOUD_ID % 256))"
}

#Get id, ram (MiB), storage (MiB)
containerValue() {
	V=$(jq -r --arg m "$MODULE" --arg k "$1" '.[$m].container[$k] // empty' "$MODULES")
	case "$V" in ""|*[!0-9]*) echo "No container.$1 for $MODULE"; exit 1;; esac
}

# Tap of the container, also needed after a reboot before resume or wake
# Gateway of every container: 169.254.0.1 on its tap
tapUp() {
	cloudNet
	if [ "$MODULE" = "_os_" ]; then
		CONTAINER_ID=1
	else
		containerValue id
		CONTAINER_ID=$V
		[ "$CONTAINER_ID" -ge 2 ] && [ "$CONTAINER_ID" -le 254 ] || { echo "container.id of $MODULE not in 2-254"; exit 1; }
	fi
	TAP_DEV="fc${CLOUD_ID}-${CONTAINER_ID}"
	CONTAINER_IP="$NET.$CONTAINER_ID"
	ip link del "$TAP_DEV" 2>/dev/null || true
	if [ "$ENGINE" = "gvisor" ]; then
		# runsc takes the interface of a network namespace: a veth whose host end has the name of the tap, eth0 in the namespace
		# The namespace only holds eth0, the routing stays the same as for a tap
		ip netns add "$UNIT"
		ip link add "$TAP_DEV" type veth peer name eth0 netns "$UNIT"
		ip -n "$UNIT" addr add "$CONTAINER_IP/32" dev eth0
		ip -n "$UNIT" link set lo up
		ip -n "$UNIT" link set eth0 up
		ip -n "$UNIT" route add 169.254.0.1/32 dev eth0
		ip -n "$UNIT" route add default via 169.254.0.1 dev eth0
	else
		ip tuntap add dev "$TAP_DEV" mode tap
	fi
	# Same MAC at each creation: a resumed VM (snapshot, checkpoint) still has the one of its gateway in its ARP cache
	ip link set dev "$TAP_DEV" address "$(printf '02:fc:%02x:%02x:%02x:01' $((CLOUD_ID / 256)) $((CLOUD_ID % 256)) "$CONTAINER_ID")"
	sysctl -qw "net.ipv6.conf.$TAP_DEV.disable_ipv6=1"
	ip addr add 169.254.0.1/32 dev "$TAP_DEV"
	ip link set dev "$TAP_DEV" up
	ip route replace "${CONTAINER_IP}/32" dev "$TAP_DEV"
	# Scenario server: the tap may only talk within its container
	[ -n "$CLOUD" ] && nft add element inet maxi vmnet "{ \"$TAP_DEV\" . $NET.0/24 }"
}

# Firecracker leaves its API socket behind when the container stops (reboot, panic, crash): remove unless it still answers
socketFree() {
	[ -S "$SOCKET" ] || return
	if curl -s --max-time 1 --unix-socket "$SOCKET" "http://localhost/" >/dev/null; then
		echo "$SOCKET is used by a running Firecracker"
		exit 1
	fi
	rm -f "$SOCKET"
	rm -f "$DIR/vsock"
}

# Wait until the unit has stopped by itself, at most $1 seconds
unitWait() {
	i=0
	while systemctl -q is-active "$UNIT"; do
		i=$((i + 1))
		[ $i -gt $(($1 * 10)) ] && return 1
		sleep 0.1
	done
}

containerState() {
	if systemctl -q is-active "$1"; then
		echo running
	elif [ -f "$2/firecracker.snapshot" ] || [ -d "$2/gvisor.checkpoint" ]; then
		echo suspended
	else
		echo stopped
	fi
}

# One line "name state" per module container found in folder $1, units named $2<module>
listModules() {
	for D in "$1"/*/; do
		[ -f "$D/engine" ] || continue
		M=$(basename "$D")
		echo "$3$M $(containerState "$2$M" "$D")"
	done
}

# Boot, restore (snapshot), suspend, stop (ask the container to power off), down (clean up once stopped)
firecracker() {
	case "$1" in
		boot)
			socketFree
			# Boots /sbin/init or the base64 command of the module
			if [ -n "$RUN" ]; then
				BOOT_ARG="-- $(printf '%s' "$RUN" | base64 -w0)"
			else
				BOOT_ARG="server_run=1 -- systemd"
			fi
			# Drives in the order of the initramfs: vda the storage (upper), then vdb, vdc the squashfs (lowers)
			DRIVES=""
			for I in $IMAGES; do
				DRIVES="$DRIVES, {
		\"drive_id\": \"$(basename "$I" .img)\",
		\"path_on_host\": \"$I\",
		\"is_root_device\": false,
		\"is_read_only\": true
	}"
			done
			cat << EOF > "$DIR/vm.json"
{
	"boot-source": {
		"kernel_image_path": "/usr/local/modules/firecracker/Image",
		"boot_args": "console=ttyS0 reboot=k panic=1 pci=off ip=$CONTAINER_IP::169.254.0.1:255.255.255.255::eth0:off:1.1.1.1 $BOOT_ARG",
		"initrd_path": "/usr/local/modules/firecracker/initramfs.cpio.gz"
	},
	"drives": [ {
		"drive_id": "rw_storage",
		"path_on_host": "$DIR/storage.ext4",
		"is_root_device": false,
		"is_read_only": false
	}$DRIVES ],
	"network-interfaces": [ {
		"iface_id": "net0",
		"host_dev_name": "$TAP_DEV"
	} ],
	"vsock": {
		"guest_cid": 3,
		"uds_path": "$DIR/vsock"
	},
	"machine-config": {
		"vcpu_count": $VCPU,
		"mem_size_mib": $MEM
	}
}
EOF
			systemd-run --collect --unit="$UNIT" /usr/local/modules/firecracker/firecracker --api-sock "$SOCKET" --config-file "$DIR/vm.json"
			;;
		restore)
			socketFree
			systemd-run --collect --unit="$UNIT" /usr/local/modules/firecracker/firecracker --api-sock "$SOCKET"
			# Wait until the API socket answers
			i=0
			while ! curl -s --unix-socket "$SOCKET" "http://localhost/" >/dev/null; do
				i=$((i + 1))
				[ $i -gt 50 ] && { echo "Firecracker not ready"; exit 1; }
				sleep 0.1
			done
			curl -sS --unix-socket "$SOCKET" -X PUT "http://localhost/snapshot/load" -H "Content-Type: application/json" -d "{ \"snapshot_path\":\"$DIR/firecracker.snapshot\", \"mem_file_path\":\"$DIR/firecracker.ram\", \"enable_diff_snapshots\": false }"
			curl -sS --unix-socket "$SOCKET" -X PATCH "http://localhost/vm" -H "Content-Type: application/json" -d "{ \"state\":\"Resumed\" }"
			# Once resumed, the disk moves on: an old snapshot loaded later would corrupt it
			rm -f "$DIR/firecracker.snapshot" "$DIR/firecracker.ram"
			;;
		suspend)
			curl -sS --unix-socket "$SOCKET" -X PATCH "http://localhost/vm" -H "Content-Type: application/json" -d "{ \"state\":\"Paused\" }"
			curl -sS --unix-socket "$SOCKET" -X PUT "http://localhost/snapshot/create" -H "Content-Type: application/json" -d "{ \"snapshot_type\": \"Full\", \"snapshot_path\":\"$DIR/firecracker.snapshot\", \"mem_file_path\":\"$DIR/firecracker.ram\" }"
			chmod 600 "$DIR/firecracker.ram"
			systemctl stop "$UNIT"
			rm -f "$SOCKET"
			# A Full snapshot writes the whole guest memory, mostly pages never touched: their zeros become holes (sparse file)
			fallocate --dig-holes "$DIR/firecracker.ram"
			;;
		stop)
			# Connection to vsock port 1: the PID 1 of a module container stops the app and syncs the disk, the _os_container runs systemctl poweroff
			[ -S "$DIR/vsock" ] && printf 'CONNECT 1\n' | socat -t 2 - UNIX-CONNECT:"$DIR/vsock" >/dev/null 2>&1
			;;
		down)
			rm -f "$DIR/vsock" "$SOCKET"
			;;
	esac
}

# Mount root for gVisor: squashfs lowers, upper and work on storage.ext4
gvisorMount() {
	mkdir -p "$DIR/mnt/storage" "$DIR/mnt/rootfs"
	mount -o loop "$DIR/storage.ext4" "$DIR/mnt/storage"
	mkdir -p "$DIR/mnt/storage/upper" "$DIR/mnt/storage/work"
	# Patched overlay for the squashfs image
	LOWER=""
	[ -d "$IMG/patch" ] && LOWER="$IMG/patch"
	for I in $IMAGES; do
		L="$DIR/mnt/$(basename "$I" .img)"
		mkdir -p "$L"
		mount -t squashfs -o ro,loop "$I" "$L"
		LOWER="$LOWER${LOWER:+:}$L"
	done
	mount -t overlay none "$DIR/mnt/rootfs" -o "lowerdir=$LOWER,upperdir=$DIR/mnt/storage/upper,workdir=$DIR/mnt/storage/work"
}

# For _os_ container, systemd cannot be PID 1, so systemctl.py (docker-systemctl-replacement)
# As root through sudo for the group admin (what 90-admin.rules of polkit allows with systemd)
gvisorOs() {
	S="$DIR/mnt/storage"
	R="$DIR/mnt/rootfs"
	[ -d "$S/admin" ] || cp -a "$R/home/admin.default" "$S/admin"
	printf '#!/bin/sh\n[ "$(id -u)" = 0 ] && exec /usr/local/lib/systemctl3.py "$@"\nexec sudo -n /usr/local/lib/systemctl3.py "$@"\n' > "$DIR/systemctl"
	chmod 755 "$DIR/systemctl"
	echo "%admin ALL=(root) NOPASSWD: /usr/local/lib/systemctl3.py" > "$DIR/sudoers"
	chmod 440 "$DIR/sudoers"
	for U in $GVISOR_OS_MASKED; do
		ln -sf /dev/null "$R/etc/systemd/system/$U.service"
	done
	# postfix.service of Debian only pulls the instance postfix@-, a name systemctl.py does not handle
	printf '[Unit]\nDescription=Postfix Mail Transport Agent\n\n[Service]\nType=forking\nPIDFile=/var/spool/postfix/pid/master.pid\nExecStart=/usr/sbin/postfix start\nExecStop=/usr/sbin/postfix stop\nExecReload=/usr/sbin/postfix reload\n\n[Install]\nWantedBy=multi-user.target\n' > "$R/etc/systemd/system/postfix.service"
	ln -sf /etc/systemd/system/postfix.service "$R/etc/systemd/system/multi-user.target.wants/postfix.service"
}

# OCI bundle of runsc: $DIR/config.json, root $DIR/mnt/rootfs. The command of the app is run by sh, as by the initramfs init
gvisorConfig() {
	echo "nameserver 1.1.1.1" > "$DIR/resolv.conf"
	ROOT=mnt/rootfs
	hostRoot && ROOT=/
	jq -n --arg run "$RUN" --arg host "$MODULE" --arg netns "/run/netns/$UNIT" --arg resolv "$DIR/resolv.conf" --arg root "$ROOT" '
		["CAP_AUDIT_WRITE", "CAP_CHOWN", "CAP_DAC_OVERRIDE", "CAP_FOWNER", "CAP_FSETID", "CAP_KILL", "CAP_MKNOD", "CAP_NET_BIND_SERVICE",
		"CAP_NET_RAW", "CAP_SETFCAP", "CAP_SETGID", "CAP_SETPCAP", "CAP_SETUID", "CAP_SYS_CHROOT"] as $caps | {
		ociVersion: "1.0.2",
		process: {
			user: { uid: 0, gid: 0 },
			args: ["/bin/sh", "-c", $run],
			env: ["PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin"],
			cwd: "/",
			capabilities: { bounding: $caps, effective: $caps, permitted: $caps }
		},
		root: { path: $root, readonly: false },
		hostname: $host,
		mounts: [
			{ destination: "/proc", type: "proc", source: "proc" },
			{ destination: "/dev", type: "tmpfs", source: "tmpfs", options: ["nosuid", "strictatime", "mode=755", "size=65536k"] },
			{ destination: "/dev/pts", type: "devpts", source: "devpts", options: ["nosuid", "noexec", "newinstance", "ptmxmode=0666", "mode=0620"] },
			{ destination: "/dev/shm", type: "tmpfs", source: "shm", options: ["nosuid", "noexec", "nodev", "mode=1777", "size=65536k"] },
			{ destination: "/sys", type: "sysfs", source: "sysfs", options: ["nosuid", "noexec", "nodev", "ro"] },
			{ destination: "/etc/resolv.conf", type: "bind", source: $resolv, options: ["rbind", "ro"] }
		],
		linux: {
			namespaces: [ { type: "pid" }, { type: "ipc" }, { type: "uts" }, { type: "mount" }, { type: "network", path: $netns } ]
		}
	}' > "$DIR/config.json"
	# App on the root of the host: its own /tmp and /run, the /disk of the host (data written by its reset, _config_...)
	if hostRoot; then
		jq '.linux.namespaces |= map(select(.type != "network")) | .mounts += [
			{ destination: "/tmp", type: "tmpfs", source: "tmpfs", options: ["nosuid", "nodev"] },
			{ destination: "/run", type: "tmpfs", source: "tmpfs", options: ["nosuid", "nodev", "mode=755"] },
			{ destination: "/disk", type: "bind", source: "/disk", options: ["rbind", "rw"] }
		]' "$DIR/config.json" > "$DIR/config.json.new" && mv "$DIR/config.json.new" "$DIR/config.json"
	fi
	[ "$MODULE" = "_os_" ] || return
	# The _os_ container: root, setuid for sudo, storage on /disk
	# systemctl.py, and the socket of the agent (fcagent-<cloud>.socket of run.sh) in place of vsock port 5000
	jq --arg dir "$DIR" '
		["CAP_AUDIT_WRITE", "CAP_CHOWN", "CAP_DAC_OVERRIDE", "CAP_DAC_READ_SEARCH", "CAP_FOWNER", "CAP_FSETID", "CAP_IPC_LOCK", "CAP_IPC_OWNER",
		"CAP_KILL", "CAP_LEASE", "CAP_MKNOD", "CAP_NET_ADMIN", "CAP_NET_BIND_SERVICE", "CAP_NET_BROADCAST", "CAP_NET_RAW", "CAP_SETFCAP",
		"CAP_SETGID", "CAP_SETPCAP", "CAP_SETUID", "CAP_SYS_ADMIN", "CAP_SYS_CHROOT", "CAP_SYS_NICE", "CAP_SYS_PTRACE", "CAP_SYS_RESOURCE"] as $caps
		| .process.args = ["/usr/bin/systemctl"]
		| .process.noNewPrivileges = false
		| .process.capabilities = { bounding: $caps, effective: $caps, permitted: $caps }
		| .process.rlimits = [ { type: "RLIMIT_NOFILE", hard: 65536, soft: 65536 } ]
		| .hostname = "maxi"
		| .mounts += [
			{ destination: "/run", type: "tmpfs", source: "tmpfs", options: ["nosuid", "nodev", "mode=755"] },
			{ destination: "/run/lock", type: "tmpfs", source: "tmpfs", options: ["nosuid", "nodev", "noexec"] },
			{ destination: "/tmp", type: "tmpfs", source: "tmpfs", options: ["nosuid", "nodev"] },
			{ destination: "/disk", type: "bind", source: ($dir + "/mnt/storage"), options: ["rbind", "rw"] },
			{ destination: "/usr/bin/systemctl", type: "bind", source: ($dir + "/systemctl"), options: ["rbind", "ro"] },
			{ destination: "/usr/local/lib/systemctl3.py", type: "bind", source: "/usr/local/modules/gvisor/systemctl3.py", options: ["rbind", "ro"] },
			{ destination: "/etc/sudoers.d/maxi-systemctl", type: "bind", source: ($dir + "/sudoers"), options: ["rbind", "ro"] },
			{ destination: "/run/maxi-agent.sock", type: "bind", source: ($dir + "/vsock_5000"), options: ["rbind"] }
		]' "$DIR/config.json" > "$DIR/config.json.new" && mv "$DIR/config.json.new" "$DIR/config.json"
}

# Boot, restore (checkpoint), suspend, stop (SIGTERM to the app), down (clean up once stopped)
# --overlay2=none: writes go to storage.ext4, not to the memory of the sandbox
gvisor() {
	RUNSC=/usr/local/modules/gvisor/runsc
	# runsc finds a container by a prefix of its ID: fc-<cloud> would be ambiguous with fc-<cloud>-<module>. No name has a dot
	CID="$UNIT.gvisor"
	case "$1" in
		boot|restore)
			hostRoot || gvisorMount
			[ "$MODULE" = "_os_" ] && gvisorOs
			gvisorConfig
			# The _os_ container also needs setuid (sudo) and the host socket of its agent
			OS_OPT=""
			[ "$MODULE" = "_os_" ] && OS_OPT="--allow-suid --host-uds=open"
			if [ "$1" = "boot" ]; then
				OPT="run"
			else
				OPT="restore --image-path $DIR/gvisor.checkpoint"
			fi
			# Memory on demand: _os_ container is reclaimed above 6 GB, never OOM-killed. A module container keeps its hard limit
			LIMIT="MemoryMax=${MEM}M"
			[ "$MODULE" = "_os_" ] && LIMIT="MemoryHigh=6G"
			CPU="$((VCPU * 100))%"
			NETWORK=sandbox
			# App of scenario hardware: CPUs as natively (a quota of 1 CPU slowed starts, openclaw: "database is locked")
			if hostRoot; then
				CPU=""
				NETWORK=host
			fi
			systemd-run --collect --unit="$UNIT" -p "$LIMIT" -p CPUQuota="$CPU" -p TimeoutStopSec=10 \
				"$RUNSC" --root /run/runsc $RUNSC_DEBUG --network=$NETWORK --overlay2=none --ignore-cgroups $OS_OPT $OPT --bundle "$DIR" "$CID"
			[ "$1" = "boot" ] && return
			# Once restored, disk moves on: an old checkpoint loaded later would corrupt it
			# Memory of a checkpoint is read back first (15 s for 1.1 GB of an _os_ container at 80 MB/s)
			i=0
			while [ "$("$RUNSC" --root /run/runsc state "$CID" 2>/dev/null | jq -r .status)" != "running" ]; do
				i=$((i + 1))
				# runsc refused the checkpoint (config.json or runsc changed since): its memory is lost, the files are
				# where it left them, so a cold boot as after a crash
				if ! systemctl -q is-active "$UNIT" || [ $i -gt 1200 ]; then
					echo "gVisor restore of $MODULE failed, cold boot"
					systemctl stop "$UNIT" 2>/dev/null
					rm -rf "$DIR/gvisor.checkpoint"
					gvisor down
					hostRoot || tapUp
					gvisor boot
					return
				fi
				sleep 0.1
			done
			rm -rf "$DIR/gvisor.checkpoint"
			;;
		suspend)
			# Container stops once checkpointed, runsc run then exits
			# A failed checkpoint leaves the container running: stopping it would lose its state
			"$RUNSC" --root /run/runsc $RUNSC_DEBUG checkpoint --image-path "$DIR/gvisor.checkpoint" "$CID" || { rm -rf "$DIR/gvisor.checkpoint"; echo "Checkpoint of $MODULE failed"; exit 1; }
			chmod -R go-rwx "$DIR/gvisor.checkpoint"
			# Usually gone already: runsc run exits with the checkpointed container
			systemctl stop "$UNIT" 2>/dev/null
			gvisor down
			;;
		stop)
			# SIGTERM to systemctl.py (PID 1) for _os_ container, which stops the services. SIGTERM to all processes for a module container
			if [ "$MODULE" = "_os_" ]; then
				"$RUNSC" --root /run/runsc kill "$CID" TERM 2>/dev/null
			else
				"$RUNSC" --root /run/runsc kill --all "$CID" TERM 2>/dev/null
			fi
			;;
		down)
			"$RUNSC" --root /run/runsc delete --force "$CID" 2>/dev/null
			umount "$DIR/mnt/rootfs" 2>/dev/null
			for M in "$DIR"/mnt/*; do
				[ "$M" = "$DIR/mnt/rootfs" ] || umount "$M" 2>/dev/null
			done
			# Its veth goes with it
			ip netns del "$UNIT" 2>/dev/null
			true
			;;
	esac
}

# Generic entry point: boot (cold) or restore (snapshot)
motor() {
	if [ "$MODULE" = "_os_" ]; then
		# _os_ container (scenario server): the whole OS, its init (empty RUN): systemd on Firecracker, systemctl.py on gVisor
		# 1 vCPU (with 2, an arm64 Firecracker snapshoton resumes without timer interrupts -> guest hangs silently)
		VCPU=1
		MEM=2048
		RUN=""
		if [ -f "$IMG/_os_.img" ]; then
			IMAGES="$IMG/_os_.img"
		else
			IMAGES="$IMG/_osfull_.img"
		fi
	else
		VCPU=1
		containerValue ram
		MEM=$V
		RUN=$(jq -r --arg m "$MODULE" '.[$m].container.run // empty' "$MODULES")
		# App of scenario hardware: its own systemd units as natively (EnvironmentFile, User...), systemctl.py as PID 1
		# (logs in /var/log/journal/<unit>.service.log). container.run only for a module without services
		if hostRoot; then
			SERVICES=$(jq -r --arg m "$MODULE" '.[$m].services // [] | join(" ")' "$MODULES")
			[ -n "$SERVICES" ] && RUN="exec /usr/local/modules/gvisor/systemctl3.py init $SERVICES"
		fi
		[ -n "$RUN" ] || { echo "No container.run for $MODULE"; exit 1; }
		I="$IMG/$MODULE-$(jq -r --arg m "$MODULE" '.[$m].version' "$META").img"
		if [ -f "$IMG/_os_.img" ]; then
			IMAGES="$IMG/_os_.img $I"
		else
			IMAGES="$IMG/_osfull_.img"
			# A module added after the distribution of _osfull_.img: its image over it
			[ -f "$I" ] && IMAGES="$IMAGES $I"
		fi
	fi
	for I in $IMAGES; do
		[ -f "$I" ] || { echo "No image $I"; exit 1; }
	done
	# What a crash or a reboot left behind, then network, then engine
	$ENGINE down
	# Network of the host for an app of scenario hardware: no tap, no IP
	hostRoot || tapUp
	$ENGINE "$1"
}

# Idle containers are found by better-auth (modulesIdleWatch), which runs -l (scenario server) and -s

# Scenario server, inside the cloud VM: module VMs are run by the host, not here. Send "<action> <module>"
# to the host, where fcagent-<cloud>.socket starts run.sh -a <cloud>, which runs container.sh on the host
# and answers on the same connection (#status lines are applied here, the rest is printed)
# Firecracker: vsock port 5000 (server_run in the cmdline), relayed by Firecracker to the host socket vsock_5000
# gVisor: that host socket vsock_5000 is bind-mounted at /run/maxi-agent.sock (gvisorConfig, runsc --host-uds=open)
if [ -z "$CLOUD" ] && { grep -qw "server_run" /proc/cmdline || [ -S /run/maxi-agent.sock ]; }; then
	AGENT="VSOCK-CONNECT:2:5000"
	[ -S /run/maxi-agent.sock ] && AGENT="UNIX-CONNECT:/run/maxi-agent.sock"
	echo "$ACTION $MODULE" | socat -t 900 - "$AGENT" | while read -r LINE; do
		case "$LINE" in
			"#status "*) status "${LINE#"#status "}";;
			*) echo "$LINE";;
		esac
	done
	exit
fi

if [ $ACTION = "init" ]; then
	sysctl -qw net.ipv4.ip_forward=1
	nft list table ip fcnat >/dev/null 2>&1 || nft -f - << EOF
table ip fcnat {
	chain postrouting {
	    type nat hook postrouting priority 100;
	    ip saddr 10.0.0.0/8 oifname != "fc*" masquerade
	}
}
EOF
	exit
fi

[ -n "$CLOUD" ] && case "$CLOUD" in *[!a-z0-9_]*) echo "Bad cloudname"; exit 1;; esac

if [ $ACTION = "list" ]; then
	if [ -n "$CLOUD" ]; then
		listModules "/var/virtualization/cloud/$CLOUD" "fc-$CLOUD-" ""
	elif [ -d /var/virtualization/cloud ]; then
		# In scenario server: every _os_ container and the containers of its modules
		for C in /var/virtualization/cloud/*/; do
			C=$(basename "$C")
			echo "$C $(containerState "fc-$C" "/var/virtualization/cloud/$C")"
			listModules "/var/virtualization/cloud/$C" "fc-$C-" "$C/"
		done
	else
		listModules /disk/admin/modules/_container_ "fc-" ""
	fi
	exit
fi

case "$MODULE" in ""|*[!a-z0-9_]*) echo "Bad module"; exit 1;; esac

MODULES=/usr/local/modules/_core_/web/assets/modulesdefault.json
META=/usr/local/modules/_core_/web/assets/modulesmeta.json
TIMEOUT=30
if [ -n "$CLOUD" ]; then
	# In scenario server: one folder, API socket and unit per module of each cloud
	[ -f "/var/virtualization/cloud/$CLOUD/haproxy" ] || { echo "Unknown cloud $CLOUD"; exit 1; }
	DIR="/var/virtualization/cloud/$CLOUD/$MODULE"
	UNIT="fc-$CLOUD-$MODULE"
	if [ "$MODULE" = "_os_" ]; then
		DIR="/var/virtualization/cloud/$CLOUD"
		UNIT="fc-$CLOUD"
		TIMEOUT=60
	fi
	IMG=/var/virtualization/img
else
	[ "$MODULE" = "_os_" ] && { echo "_os_ container of scenario server (-u)"; exit 1; }
	# Not /disk/admin/modules/<module>: that folder holds the data written by the reset of the module on the host.
	# Root only: runsc runs config.json and restores gvisor.checkpoint as root with the host root mounted. Its parent
	# /disk/admin/modules is admin's (admin could rename it and put its own folder instead): refused unless root's
	BASE=/disk/admin/modules/_container_
	mkdir -p "$BASE"
	if [ -L "$BASE" ] || [ "$(stat -c %u "$BASE")" != 0 ] || [ -n "$(find "$BASE" -maxdepth 0 -perm /022)" ]; then
		echo "$BASE is not root only (owner root, not writable by group or others)"
		exit 1
	fi
	DIR="$BASE/$MODULE"
	IMG=/disk/fs/img
	UNIT="fc-$MODULE"
fi
# One API socket per container: several run at the same time
SOCKET="$DIR/firecracker.socket"
# One action at a time per container: an idle suspend (-S) during a poweroff would snapshot a VM shutting down
exec 9> "/run/lock/$UNIT.lock"
flock 9

# From here, ENGINE is the engine of the existing container, NEW_ENGINE the one of a creation
NEW_ENGINE=$ENGINE
[ -z "$CLOUD" ] && NEW_ENGINE=gvisor
if [ -f "$DIR/engine" ]; then
	read -r ENGINE < "$DIR/engine"
elif [ -f "$DIR/vm.json" ]; then
	ENGINE=firecracker
fi
case "$ENGINE" in firecracker|gvisor) ;; *) echo "Bad engine $ENGINE"; exit 1;; esac

if [ $ACTION = "suspend" ] ; then
	# Only a running container has a state to save: a snapshot of anything else would be restored at the next wake
	systemctl -q is-active "$UNIT" || { echo "$MODULE is not running"; exit 1; }
	$ENGINE suspend
	status finish
	exit
fi

if [ $ACTION = "poweroff" ] ; then
	if systemctl -q is-active "$UNIT"; then
		$ENGINE stop
		if ! unitWait "$TIMEOUT"; then
			echo "No proper shutdown of $MODULE after $TIMEOUT s, stopping it"
			systemctl stop "$UNIT"
		fi
		status finish
	fi
	$ENGINE down
	exit
fi

if [ $ACTION = "wake" ] ; then
	systemctl -q is-active "$UNIT" && exit
	if [ -f "$DIR/firecracker.snapshot" ] || [ -d "$DIR/gvisor.checkpoint" ]; then
		ACTION="resume"
	elif [ ! -f "$DIR/engine" ]; then
		# Never created (fresh setup) so create it, which also starts
		[ "$MODULE" = "_os_" ] && { echo "No _os_ container for $CLOUD"; exit 1; }
		ACTION="create"
	else
		motor boot
		status started
		exit
	fi
fi

if [ $ACTION = "resume" ] ; then
	systemctl stop "$UNIT" 2>/dev/null
	# No snapshot (stopped without suspend, reboot of the host): boot from storage disk
	if [ -f "$DIR/firecracker.snapshot" ] || [ -d "$DIR/gvisor.checkpoint" ]; then
		motor restore
	else
		motor boot
	fi
	status started
	exit
fi

if [ $ACTION != "create" ] ; then
	echo "Nothing done"
	exit
fi

# Create a new storage disk then boot
# Size of storage disk: container.storage for any module, 2 GiB for _os_
if [ "$MODULE" = "_os_" ]; then
	STORAGE=2048
else
	containerValue storage
	STORAGE=$V
fi
systemctl stop "$UNIT" 2>/dev/null
$ENGINE down
echo "#Container creation for $MODULE ##################"
if [ "$MODULE" = "_os_" ]; then
	# The folder of the cloud also holds its HAProxy entry, its agent socket and the folders of its modules (run.sh)
	rm -rf "$DIR/storage.ext4" "$DIR/vm.json" "$DIR/firecracker.snapshot" "$DIR/firecracker.ram"
else
	rm -rf "$DIR"
	mkdir -p "$DIR"
fi
ENGINE=$NEW_ENGINE
echo "$ENGINE" > "$DIR/engine"
if hostRoot; then
	motor boot
	status finish
	exit
fi
truncate -s "${STORAGE}M" "$DIR/storage.ext4"
mkfs.ext4 -q "$DIR/storage.ext4"
motor boot
status finish
