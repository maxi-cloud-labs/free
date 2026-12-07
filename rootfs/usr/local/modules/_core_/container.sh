#!/bin/sh

if [ "m`id -u`" != "m0" ]; then
	echo "You need to be root"
	exit 0
fi

# Engine of the VMs created from now on: firecracker (microVM with its own kernel) or gvisor (runsc, application kernel)
# A VM keeps the engine it was created with (file engine in its folder)
ENGINE=firecracker
# Extra flags of runsc, for debugging, e.g. "--debug --debug-log=/var/log/runsc/" (one file per runsc process there)
RUNSC_DEBUG=""
# Cloud VM on gVisor: services of the board, or needing D-Bus (systemctl.py has none), masked there
OS_MASKED="hardware-app rpi-eeprom-update openipmi smartmontools NetworkManager NetworkManager-wait-online NetworkManager-dispatcher avahi-daemon wpa_supplicant"

helper() {
echo "*******************************************************"
echo "Usage for container [-c -h -i -l -p -r -s -w] [-u cloudname] module | -S seconds [module...]"
echo "c:	Create"
echo "h:	Print this usage and exit"
echo "i:	Init"
echo "l:	List the VMs and their state (running, suspended, stopped)"
echo "p:	Power off properly: stop the app, sync the disk"
echo "r:	Resume"
echo "s:	Suspend"
echo "S n:	Suspend every running VM idle for more than seconds (only the modules given, if any: better-auth leaves out noSuspend)"
echo "u c:	Use with cloudname. The module _os_ is then the cloud VM itself"
echo "w:	Wake: start or resume if not running"
exit 0
}

ACTION="nothing"
CLOUD=""
while getopts chilprsS:u:w opt; do
	case "$opt" in
		c) ACTION="create";;
		h) helper;;
		i) ACTION="init";;
		l) ACTION="list";;
		p) ACTION="poweroff";;
		r) ACTION="resume";;
		s) ACTION="suspend";;
		S) ACTION="autosuspend"; IDLE=$OPTARG;;
		u) CLOUD=$OPTARG;;
		w) ACTION="wake";;
	esac
done
shift $((OPTIND -1))
MODULE=$1

status() {
	# The cloud VM has no better-auth above it
	[ "$MODULE" = "_os_" ] && return
	if [ -n "$CLOUD" ]; then
		echo "#status $1"
	else
		echo "{ \"a\":\"status\", \"module\":\"$MODULE\", \"state\":\"$1\" }" | websocat -1 ws://localhost:8094
	fi
}

# Addresses of a cloud: 10.<maxi ID / 256>.<maxi ID % 256>.x, .1 the "cloud" itself,
# .<container.id> (2 to 254) the VMs of its modules. The maxi ID comes from server.maxi.cloud (setup-create-cloud.json)
cloudNet() {
	if [ -n "$CLOUD" ]; then
		read -r MAXI_ID REST < "/var/virtualization/cloud/$CLOUD/haproxy"
	else
		MAXI_ID=$(jq -r ".info.maxiID" /disk/admin/modules/_config_/_core_.json 2>/dev/null)
	fi
	case "$MAXI_ID" in ""|*[!0-9]*) echo "No maxi ID"; exit 1;; esac
	NET="10.$((MAXI_ID / 256)).$((MAXI_ID % 256))"
}

# A number of the property container of the module (default of private/modules/<module>.json): id, ram (MiB), storage (MiB)
# Sets V (a function called in $(...) could not exit the script)
containerNum() {
	V=$(jq -r --arg m "$MODULE" --arg k "$1" '.[$m].container[$k] // empty' "$MODULES")
	case "$V" in ""|*[!0-9]*) echo "No container.$1 for $MODULE"; exit 1;; esac
}

# Tap of the VM, also needed after a reboot before resume or wake
# Gateway of every VM: 169.254.0.1 on its tap
tapUp() {
	cloudNet
	if [ "$MODULE" = "_os_" ]; then
		CONTAINER_ID=1
	else
		containerNum id
		CONTAINER_ID=$V
		[ "$CONTAINER_ID" -ge 2 ] && [ "$CONTAINER_ID" -le 254 ] || { echo "container.id of $MODULE not in 2-254"; exit 1; }
	fi
	TAP_DEV="fc${MAXI_ID}-${CONTAINER_ID}"
	VM_IP="$NET.$CONTAINER_ID"
	ip link del "$TAP_DEV" 2>/dev/null || true
	if [ "$ENGINE" = "gvisor" ]; then
		# runsc takes the interface of a network namespace: a veth whose host end has the name of the tap, eth0 in the namespace
		# The namespace only holds eth0, the routing stays the same as for a tap
		ip netns add "$UNIT"
		ip link add "$TAP_DEV" type veth peer name eth0 netns "$UNIT"
		ip -n "$UNIT" addr add "$VM_IP/32" dev eth0
		ip -n "$UNIT" link set lo up
		ip -n "$UNIT" link set eth0 up
		ip -n "$UNIT" route add 169.254.0.1/32 dev eth0
		ip -n "$UNIT" route add default via 169.254.0.1 dev eth0
	else
		ip tuntap add dev "$TAP_DEV" mode tap
	fi
	# The same MAC at each creation: a resumed VM (snapshot, checkpoint) still has the one of its gateway in its ARP cache
	ip link set dev "$TAP_DEV" address "$(printf '02:fc:%02x:%02x:%02x:01' $((MAXI_ID / 256)) $((MAXI_ID % 256)) "$CONTAINER_ID")"
	sysctl -qw "net.ipv6.conf.$TAP_DEV.disable_ipv6=1"
	ip addr add 169.254.0.1/32 dev "$TAP_DEV"
	ip link set dev "$TAP_DEV" up
	ip route replace "${VM_IP}/32" dev "$TAP_DEV"
	# Scenario B: the tap may only talk within its cloud (rules of the table inet maxi of run.sh -i)
	[ -n "$CLOUD" ] && nft add element inet maxi vmnet "{ \"$TAP_DEV\" . $NET.0/24 }"
}

# Firecracker leaves its API socket behind when the VM stops (reboot, panic, crash): remove it unless a VM still answers
socketFree() {
	[ -S "$SOCKET" ] || return
	if curl -s --max-time 1 --unix-socket "$SOCKET" "http://localhost/" >/dev/null; then
		echo "$SOCKET is used by another running VM"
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

vmState() {
	if systemctl -q is-active "$1"; then
		echo running
	elif [ -f "$2/firecracker.snapshot" ] || [ -d "$2/gvisor.checkpoint" ]; then
		echo suspended
	else
		echo stopped
	fi
}

# One line "name state" per module VM found in folder $1, units named $2<module>
listModules() {
	for D in "$1"/*/; do
		[ -f "$D/storage.ext4" ] || continue
		M=$(basename "$D")
		echo "$3$M $(vmState "$2$M" "$D")"
	done
}

# Firecracker: a microVM with its own kernel. The initramfs init builds the overlay from the drives and runs the cmdline
# $1: boot, restore (snapshot), suspend, stop (ask the VM to power off), down (clean up once stopped)
firecracker() {
	case "$1" in
		boot)
			socketFree
			# "systemd" boots /sbin/init (cloud VM), otherwise the base64 command of the app is run by the init
			# server_run tells container.sh in the cloud VM to exit to the host. It needs "=": a bare word before "--" would be passed to init as $1
			if [ -n "$RUN" ]; then
				BOOT_ARG="-- $(printf '%s' "$RUN" | base64 -w0)"
			else
				BOOT_ARG="server_run=1 -- systemd"
			fi
			# Drives in the order of the initramfs init: vda the storage (upper), then vdb, vdc the squashfs (lowers)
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
		"boot_args": "console=ttyS0 reboot=k panic=1 pci=off ip=$VM_IP::169.254.0.1:255.255.255.255::eth0:off:1.1.1.1 $BOOT_ARG",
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
			curl --unix-socket "$SOCKET" -X PUT "http://localhost/snapshot/load" -H "Content-Type: application/json" -d "{ \"snapshot_path\":\"$DIR/firecracker.snapshot\", \"mem_file_path\":\"$DIR/firecracker.ram\", \"enable_diff_snapshots\": false }"
			curl --unix-socket "$SOCKET" -X PATCH "http://localhost/vm" -H "Content-Type: application/json" -d "{ \"state\":\"Resumed\" }"
			# Once resumed, the disk moves on: an old snapshot loaded later would corrupt it
			rm -f "$DIR/firecracker.snapshot" "$DIR/firecracker.ram"
			;;
		suspend)
			curl --unix-socket "$SOCKET" -X PATCH "http://localhost/vm" -H "Content-Type: application/json" -d "{ \"state\":\"Paused\" }"
			curl --unix-socket "$SOCKET" -X PUT "http://localhost/snapshot/create" -H "Content-Type: application/json" -d "{ \"snapshot_type\": \"Full\", \"snapshot_path\":\"$DIR/firecracker.snapshot\", \"mem_file_path\":\"$DIR/firecracker.ram\" }"
			chmod 600 "$DIR/firecracker.ram"
			systemctl stop "$UNIT"
			rm -f "$SOCKET"
			;;
		stop)
			# A connection to vsock port 1: the PID 1 of a module VM stops the app and syncs the disk, the cloud VM runs systemctl poweroff
			# The VM then exits by itself. Only the host can reach the vsock of a VM
			[ -S "$DIR/vsock" ] && printf 'CONNECT 1\n' | socat -t 2 - UNIX-CONNECT:"$DIR/vsock" >/dev/null 2>&1
			;;
		down)
			rm -f "$DIR/vsock"
			# In scenario hardware, the API socket is shared by the VMs (socketFree cleans it)
			[ -n "$CLOUD" ] && rm -f "$SOCKET"
			;;
	esac
}

# Mount the root of the sandbox like the initramfs init of Firecracker: squashfs lowers, upper and work on storage.ext4
gvisorMount() {
	mkdir -p "$DIR/mnt/storage" "$DIR/mnt/rootfs"
	mount -o loop "$DIR/storage.ext4" "$DIR/mnt/storage"
	mkdir -p "$DIR/mnt/storage/upper" "$DIR/mnt/storage/work"
	LOWER=""
	for I in $IMAGES; do
		L="$DIR/mnt/$(basename "$I" .img)"
		mkdir -p "$L"
		mount -t squashfs -o ro,loop "$I" "$L"
		LOWER="$LOWER${LOWER:+:}$L"
	done
	mount -t overlay none "$DIR/mnt/rootfs" -o "lowerdir=$LOWER,upperdir=$DIR/mnt/storage/upper,workdir=$DIR/mnt/storage/work"
}

# The cloud VM on gVisor, what the initramfs init and systemd do under Firecracker. systemd cannot be PID 1 in gVisor
# (it mounts through /proc/self/fd, refused): systemctl.py (docker-systemctl-replacement) is PID 1 and systemctl,
# always as root, through sudo for the group admin (what 90-admin.rules of polkit allows with systemd)
gvisorOs() {
	S="$DIR/mnt/storage"
	R="$DIR/mnt/rootfs"
	[ -d "$S/admin" ] || cp -a "$R/home/admin.default" "$S/admin"
	printf '#!/bin/sh\n[ "$(id -u)" = 0 ] && exec /usr/local/lib/systemctl3.py "$@"\nexec sudo -n /usr/local/lib/systemctl3.py "$@"\n' > "$DIR/systemctl"
	chmod 755 "$DIR/systemctl"
	echo "%admin ALL=(root) NOPASSWD: /usr/local/lib/systemctl3.py" > "$DIR/sudoers"
	chmod 440 "$DIR/sudoers"
	for U in $OS_MASKED; do
		ln -sf /dev/null "$R/etc/systemd/system/$U.service"
	done
	# postfix.service of Debian only pulls the instance postfix@-, a name systemctl.py does not handle
	printf '[Unit]\nDescription=Postfix Mail Transport Agent\n\n[Service]\nType=forking\nPIDFile=/var/spool/postfix/pid/master.pid\nExecStart=/usr/sbin/postfix start\nExecStop=/usr/sbin/postfix stop\nExecReload=/usr/sbin/postfix reload\n\n[Install]\nWantedBy=multi-user.target\n' > "$R/etc/systemd/system/postfix.service"
	ln -sf /etc/systemd/system/postfix.service "$R/etc/systemd/system/multi-user.target.wants/postfix.service"
}

# OCI bundle of runsc: $DIR/config.json, root $DIR/mnt/rootfs. The command of the app is run by sh, as by the initramfs init
gvisorConfig() {
	echo "nameserver 1.1.1.1" > "$DIR/resolv.conf"
	jq -n --arg run "$RUN" --arg host "$MODULE" --arg netns "/run/netns/$UNIT" --arg resolv "$DIR/resolv.conf" '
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
		root: { path: "mnt/rootfs", readonly: false },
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
	[ "$MODULE" = "_os_" ] || return
	# The cloud VM: root with all its capabilities (only inside gVisor), setuid for sudo, the storage on /disk (as the initramfs init),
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

# gVisor: runsc, an application kernel in user space, on the network namespace of tapUp
# $1: boot, restore (checkpoint), suspend, stop (SIGTERM to the app), down (clean up once stopped)
# --overlay2=none: the writes go to storage.ext4, not to the memory of the sandbox
gvisor() {
	# The binary. Its --root is the state of the sandboxes, in /run: gone after a reboot like the sandboxes themselves
	RUNSC=/usr/local/modules/gvisor/runsc
	# runsc finds a container by a prefix of its ID: fc-<cloud> would be ambiguous with fc-<cloud>-<module>. No name has a dot
	CID="$UNIT.gvisor"
	case "$1" in
		boot|restore)
			gvisorMount
			[ "$MODULE" = "_os_" ] && gvisorOs
			gvisorConfig
			# The cloud VM also needs setuid (sudo) and the host socket of its agent
			OS_OPT=""
			[ "$MODULE" = "_os_" ] && OS_OPT="--allow-suid --host-uds=open"
			if [ "$1" = "boot" ]; then
				OPT="run"
			else
				OPT="restore --image-path $DIR/gvisor.checkpoint"
			fi
			# The limits are the ones of the unit (systemd): runsc must not make its own cgroup, which wants controllers the Pi5 may not have
			systemd-run --collect --unit="$UNIT" -p MemoryMax="${MEM}M" -p CPUQuota="$((VCPU * 100))%" -p TimeoutStopSec=10 \
				"$RUNSC" --root /run/runsc $RUNSC_DEBUG --network=sandbox --overlay2=none --ignore-cgroups $OS_OPT $OPT --bundle "$DIR" "$CID"
			[ "$1" = "boot" ] && return
			# Once restored, the disk moves on: an old checkpoint loaded later would corrupt it
			# The memory of the checkpoint is read back first: about 15 s for the 1.1 GB of a cloud VM at 80 MB/s
			i=0
			while [ "$("$RUNSC" --root /run/runsc state "$CID" 2>/dev/null | jq -r .status)" != "running" ]; do
				i=$((i + 1))
				[ $i -gt 1200 ] && { echo "gVisor not restored after 120 s"; exit 1; }
				sleep 0.1
			done
			rm -rf "$DIR/gvisor.checkpoint"
			;;
		suspend)
			# The container stops once checkpointed, runsc run then exits
			# A failed checkpoint leaves the VM running: stopping it would lose its state
			"$RUNSC" --root /run/runsc $RUNSC_DEBUG checkpoint --image-path "$DIR/gvisor.checkpoint" "$CID" || { rm -rf "$DIR/gvisor.checkpoint"; echo "Checkpoint of $MODULE failed"; exit 1; }
			chmod -R go-rwx "$DIR/gvisor.checkpoint"
			# Usually gone already: runsc run exits with the checkpointed container
			systemctl stop "$UNIT" 2>/dev/null
			gvisor down
			;;
		stop)
			# The cloud VM: SIGTERM to systemctl.py (PID 1), which stops the services. An app: to all its processes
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

# The single point that starts a VM, whatever the engine. $1: boot (cold) or restore (snapshot)
motor() {
	if [ "$MODULE" = "_os_" ]; then
		# The cloud VM (scenario server): the whole OS, its init (empty RUN): systemd on Firecracker, systemctl.py on gVisor
		# 1 vCPU: with 2, a snapshot of Firecracker on arm64 resumes without timer interrupts (the guest hangs silently)
		VCPU=1
		MEM=2048
		RUN=""
		# The server may only have _osfull_.img (run.sh -i mounts it)
		if [ -f "$IMG/_os_.img" ]; then
			IMAGES="$IMG/_os_.img"
		else
			IMAGES="$IMG/_osfull_.img"
		fi
	else
		VCPU=1
		containerNum ram
		MEM=$V
		RUN=$(jq -r --arg m "$MODULE" '.[$m].container.run // empty' "$MODULES")
		[ -n "$RUN" ] || { echo "No container.run for $MODULE"; exit 1; }
		# The OS first: it is above the module in the overlay. _osfull_.img (no _os_.img, as the initramfs) holds the module
		if [ -f "$IMG/_os_.img" ]; then
			IMAGES="$IMG/_os_.img $IMG/$MODULE-$(jq -r --arg m "$MODULE" '.[$m].version' "$MODULES").img"
		else
			IMAGES="$IMG/_osfull_.img"
		fi
	fi
	for I in $IMAGES; do
		[ -f "$I" ] || { echo "No image $I"; exit 1; }
	done
	# What a crash or a reboot left behind, then the network, then the engine
	$ENGINE down
	tapUp
	$ENGINE "$1"
}

# Suspend every running VM idle for IDLE seconds: no request in the Apache2 log of the module and no open connection to it
# Runs where Apache2 runs (Pi5 or cloud VM), the list and the suspends exit to the host
if [ $ACTION = "autosuspend" ]; then
	case "$IDLE" in ""|*[!0-9]*) echo "Bad seconds"; exit 1;; esac
	if [ -d /var/virtualization/cloud ]; then
		echo "No Apache2 here: run it on the Pi5 or in the cloud VM"
		exit 1
	fi
	cloudNet
	ONLY="$*"
	"$0" -l | while read -r M STATE; do
		[ "$STATE" = "running" ] || continue
		[ -z "$ONLY" ] || case " $ONLY " in *" $M "*) ;; *) continue;; esac
		LOG="/var/log/apache2/module-$M.log"
		[ -f "$LOG" ] && [ $(($(date +%s) - $(stat -c %Y "$LOG"))) -lt "$IDLE" ] && continue
		ID=$(jq -r --arg m "$M" '.[$m].container.id' /usr/local/modules/_core_/web/assets/modulesdefault.json)
		[ -n "$(ss -Htn state established dst "$NET.$ID")" ] && continue
		echo "Suspending idle $M"
		"$0" -s "$M"
	done
	exit
fi

# In server run (cloud VM): exit to the host, run.sh -a answers there
# Firecracker: vsock port 5000 (server_run in the cmdline). gVisor: the socket of the agent bound by the host (gvisorConfig)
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
	mkdir -p /disk/admin/modules/firecracker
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
		# In server run: every cloud VM and the VMs of its modules
		for C in /var/virtualization/cloud/*/; do
			C=$(basename "$C")
			echo "$C $(vmState "fc-$C" "/var/virtualization/cloud/$C")"
			listModules "/var/virtualization/cloud/$C" "fc-$C-" "$C/"
		done
	else
		listModules /disk/admin/modules "fc-" ""
	fi
	exit
fi

case "$MODULE" in ""|*[!a-z0-9_]*) echo "Bad module"; exit 1;; esac

TIMEOUT=30
if [ -n "$CLOUD" ]; then
	# In server run: one folder, socket and unit per module of each cloud
	[ -f "/var/virtualization/cloud/$CLOUD/haproxy" ] || { echo "Unknown cloud $CLOUD"; exit 1; }
	DIR="/var/virtualization/cloud/$CLOUD/$MODULE"
	UNIT="fc-$CLOUD-$MODULE"
	if [ "$MODULE" = "_os_" ]; then
		# The cloud VM: the folder and the unit of the cloud
		DIR="/var/virtualization/cloud/$CLOUD"
		UNIT="fc-$CLOUD"
		TIMEOUT=60
	fi
	IMG=/var/virtualization/img
	MODULES=/var/virtualization/img/modulesdefault.json
	SOCKET="$DIR/firecracker.socket"
else
	[ "$MODULE" = "_os_" ] && { echo "_os_ is the cloud VM of a server run (-u)"; exit 1; }
	DIR="/disk/admin/modules/$MODULE"
	IMG=/disk/fs/img
	MODULES=/usr/local/modules/_core_/web/assets/modulesdefault.json
	SOCKET=/disk/admin/modules/firecracker/firecracker.socket
	UNIT="fc-$MODULE"
fi

# From here ENGINE is the engine of the existing VM (Firecracker for the VMs from before the file engine), NEW_ENGINE the one of a creation
NEW_ENGINE=$ENGINE
if [ -f "$DIR/engine" ]; then
	read -r ENGINE < "$DIR/engine"
elif [ -f "$DIR/vm.json" ]; then
	ENGINE=firecracker
fi
case "$ENGINE" in firecracker|gvisor) ;; *) echo "Bad engine $ENGINE"; exit 1;; esac

if [ $ACTION = "suspend" ] ; then
	# Only a running VM has a state to save: a snapshot of anything else would be restored at the next wake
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
	elif [ ! -f "$DIR/storage.ext4" ]; then
		# Never created (fresh setup): create it, which also starts it. The cloud VM is only created by run.sh -c
		[ "$MODULE" = "_os_" ] && { echo "No cloud VM $CLOUD"; exit 1; }
		ACTION="create"
	else
		motor boot
		status started
		exit
	fi
fi

if [ $ACTION = "resume" ] ; then
	systemctl stop "$UNIT" 2>/dev/null
	# No snapshot (stopped without suspend, reboot of the host): boot from the storage disk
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

# Create: a new storage disk, the data of the app, then boot
# Size of the storage disk, read before anything is deleted: container.storage of the module, 2 GiB for the cloud VM
if [ "$MODULE" = "_os_" ]; then
	STORAGE=2048
else
	containerNum storage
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
truncate -s "${STORAGE}M" "$DIR/storage.ext4"
mkfs.ext4 -q "$DIR/storage.ext4"
motor boot
status finish
