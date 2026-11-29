#!/bin/sh

if [ "m`id -u`" != "m0" ]; then
	echo "You need to be root"
	exit 0
fi

helper() {
echo "*******************************************************"
echo "Usage for container [-c -h -i -l -p -r -s -S seconds -w] [-u cloudname] module"
echo "c:	Create"
echo "h:	Print this usage and exit"
echo "i:	Init"
echo "l:	List the VMs and their state (running, suspended, stopped)"
echo "p:	Power off properly: stop the app, sync the disk"
echo "r:	Resume"
echo "s:	Suspend"
echo "S n:	Suspend every running VM idle for more than seconds"
echo "u c:	Use with cloudname"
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
	if [ -n "$CLOUD" ]; then
		echo "#status $1"
	else
		echo "{ \"a\":\"status\", \"module\":\"$MODULE\", \"state\":\"$1\" }" | websocat -1 ws://localhost:8094
	fi
}

# Addresses of a cloud: 10.<cloud ID / 256>.<cloud ID % 256>.x, .1 the cloud itself
# .<containerID> (2 to 254) the VMs of its modules. The cloud ID comes from server.maxi.cloud (setup-create-cloud.json)
cloudNet() {
	if [ -n "$CLOUD" ]; then
		read -r CLOUD_ID REST < "/var/virtualization/cloud/$CLOUD/haproxy"
	else
		CLOUD_ID=$(jq -r ".info.cloudID" /disk/admin/modules/_config_/_cloud_.json 2>/dev/null)
	fi
	case "$CLOUD_ID" in ""|*[!0-9]*) echo "No cloud ID"; exit 1;; esac
	NET="10.$((CLOUD_ID / 256)).$((CLOUD_ID % 256))"
}

# Tap of the container, also needed after a reboot before resume or wake
# Gateway of every VM: 169.254.0.1 on its tap
tapUp() {
	cloudNet
	CONTAINER_ID=$(jq -r --arg m "$MODULE" '.[$m].containerID' "$MODULES")
	case "$CONTAINER_ID" in ""|*[!0-9]*) echo "No containerID for $MODULE"; exit 1;; esac
	[ "$CONTAINER_ID" -ge 2 ] && [ "$CONTAINER_ID" -le 254 ] || { echo "containerID of $MODULE not in 2-254"; exit 1; }
	TAP_DEV="fc${CLOUD_ID}-${CONTAINER_ID}"
	VM_IP="$NET.$CONTAINER_ID"
	ip link del "$TAP_DEV" 2>/dev/null || true
	ip tuntap add dev "$TAP_DEV" mode tap
	ip addr add 169.254.0.1/32 dev "$TAP_DEV"
	ip link set dev "$TAP_DEV" up
	ip route replace "${VM_IP}/32" dev "$TAP_DEV"
	# Cloud VM: the tap may only talk within its cloud (rules of the table inet maxi of run.sh -i)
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

vmState() {
	if systemctl -q is-active "$1"; then
		echo running
	elif [ -f "$2/firecracker.snapshot" ]; then
		echo suspended
	else
		echo stopped
	fi
}

# One line "name state" per module VM found in folder $1, units named $2<module>
listModules() {
	for D in "$1"/*/; do
		[ -f "$D/vm.json" ] || continue
		M=$(basename "$D")
		echo "$3$M $(vmState "$2$M" "$D")"
	done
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
	"$0" -l | while read -r M STATE; do
		[ "$STATE" = "running" ] || continue
		LOG="/var/log/apache2/module-$M.log"
		[ -f "$LOG" ] && [ $(($(date +%s) - $(stat -c %Y "$LOG"))) -lt "$IDLE" ] && continue
		ID=$(jq -r --arg m "$M" '.[$m].containerID' /usr/local/modules/_core_/web/assets/modulesdefault.json)
		[ -n "$(ss -Htn state established dst "$NET.$ID")" ] && continue
		echo "Suspending idle $M"
		"$0" -s "$M"
	done
	exit
fi

# In server run: exit to the host over vsock, run.sh -a answers there
if [ -z "$CLOUD" ] && grep -qw "server_run" /proc/cmdline; then
	echo "$ACTION $MODULE" | socat -t 900 - VSOCK-CONNECT:2:5000 | while read -r LINE; do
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

if [ -n "$CLOUD" ]; then
	# In server run: one folder, socket and unit per module of each cloud
	[ -f "/var/virtualization/cloud/$CLOUD/haproxy" ] || { echo "Unknown cloud $CLOUD"; exit 1; }
	DIR="/var/virtualization/cloud/$CLOUD/$MODULE"
	IMG=/var/virtualization/img
	MODULES=/var/virtualization/img/modulesdefault.json
	SOCKET="$DIR/firecracker.socket"
	UNIT="fc-$CLOUD-$MODULE"
else
	DIR="/disk/admin/modules/$MODULE"
	IMG=/disk/fs/img
	MODULES=/usr/local/modules/_core_/web/assets/modulesdefault.json
	SOCKET=/disk/admin/modules/firecracker/firecracker.socket
	UNIT="fc-$MODULE"
fi

if [ $ACTION = "suspend" ] ; then
	curl --unix-socket "$SOCKET" -X PATCH "http://localhost/vm" -H "Content-Type: application/json" -d "{ \"state\":\"Paused\" }"
	curl --unix-socket "$SOCKET" -X PUT "http://localhost/snapshot/create" -H "Content-Type: application/json" -d "{  \"snapshot_type\": \"Full\", \"snapshot_path\":\"$DIR/firecracker.snapshot\", \"mem_file_path\":\"$DIR/firecracker.ram\" }"
	chmod 600 "$DIR/firecracker.ram"
	systemctl stop "$UNIT"
	rm -f "$SOCKET"
	status finish
	exit
fi

if [ $ACTION = "poweroff" ] ; then
	systemctl -q is-active "$UNIT" || exit
	# Ask the PID 1 of the VM (vsock port 1) to stop the app and sync the disk: the VM then exits by itself
	[ -S "$DIR/vsock" ] && printf 'CONNECT 1\n' | socat -t 2 - UNIX-CONNECT:"$DIR/vsock" >/dev/null 2>&1
	i=0
	while systemctl -q is-active "$UNIT"; do
		i=$((i + 1))
		if [ $i -gt 300 ]; then
			echo "No proper shutdown of $MODULE after 30 s, stopping it"
			systemctl stop "$UNIT"
			break
		fi
		sleep 0.1
	done
	status finish
	exit
fi

if [ $ACTION = "wake" ] ; then
	systemctl -q is-active "$UNIT" && exit
	if [ -f "$DIR/firecracker.snapshot" ]; then
		ACTION="resume"
	elif [ ! -f "$DIR/vm.json" ]; then
		# Never created (fresh setup): create it, which also starts it
		ACTION="create"
	else
		tapUp
		socketFree
		systemd-run --collect --unit="$UNIT" /usr/local/modules/firecracker/firecracker --api-sock "$SOCKET" --config-file "$DIR/vm.json"
		status started
		exit
	fi
fi

if [ $ACTION = "resume" ] ; then
	systemctl stop "$UNIT" 2>/dev/null
	tapUp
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
	status started
	exit
fi

if [ $ACTION != "create" ] ; then
	echo "Nothing done"
	exit
fi

systemctl stop "$UNIT" 2>/dev/null
tapUp

CONTAINER_RUN=$(jq -r --arg m "$MODULE" '.[$m].containerRun' "$MODULES")
CONTAINER_RUN_B64="-- $(printf '%s' "$CONTAINER_RUN" | base64 -w0)"
echo "#Container creation for $MODULE ##################"
rm -rf "$DIR"
mkdir -p "$DIR"
truncate -s 2G "$DIR/storage.ext4"
mkfs.ext4 -q "$DIR/storage.ext4"
cat << EOF > "$DIR/vm.json"
{
	"boot-source": {
		"kernel_image_path": "/usr/local/modules/firecracker/Image",
		"boot_args": "console=ttyS0 reboot=k panic=1 pci=off ip=$VM_IP::169.254.0.1:255.255.255.255::eth0:off:1.1.1.1 $CONTAINER_RUN_B64",
		"initrd_path": "/usr/local/modules/firecracker/initramfs.cpio.gz"
	},
	"drives": [ {
		"drive_id": "rw_storage",
		"path_on_host": "$DIR/storage.ext4",
		"is_root_device": false,
		"is_read_only": false
	}, {
		"drive_id": "rootfs",
		"path_on_host": "$IMG/_os_.img",
		"is_root_device": false,
		"is_read_only": true
	}, {
		"drive_id": "module",
		"path_on_host": "$IMG/$MODULE.img",
		"is_root_device": false,
		"is_read_only": true
	} ],
	"network-interfaces": [ {
		"iface_id": "net0",
		"host_dev_name": "$TAP_DEV"
	} ],
	"vsock": {
		"guest_cid": 3,
		"uds_path": "$DIR/vsock"
	},
	"machine-config": {
		"vcpu_count": 1,
		"mem_size_mib": 1024
	}
}
EOF

socketFree
systemd-run --collect --unit="$UNIT" /usr/local/modules/firecracker/firecracker --api-sock "$SOCKET" --config-file "$DIR/vm.json"

status finish
