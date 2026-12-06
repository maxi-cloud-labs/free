#!/bin/sh

if [ "m`id -u`" != "m0" ]; then
	echo "You need to be root"
	exit 0
fi

MODULES=/usr/local/modules/_core_/web/assets/modulesdefault.json
IMG=/disk/fs/img
OVERLAY=/disk/fs/overlay
URL=https://maxi.cloud/download
# Download state read by starting.php: <name>.size (total bytes), <name>.error; the bytes so far are the size of $IMG/<name>.img.part
STATE=/run/img

helper() {
echo "*******************************************************"
echo "Usage for img [-h -d module -m [module]]"
echo "Images of the separateSquashfs modules: /disk/fs/img/<module>-<version>.img"
echo "d:	Download the image of the module if missing, then mount it"
echo "h:	Print this usage and exit"
echo "m:	Mount the image of the module, of every separateSquashfs module without module"
exit 0
}

# name module: <module>-<version>, the image name (version of modulesdefault.json, made file-name safe by modules-update.php)
name() {
	echo "$1-$(jq -r --arg m "$1" '.[$m].version // empty' $MODULES)"
}

# mountOne module: the image holds usr/local/modules/<module> (the layout the containers stack over _os_.img). That folder is the
# lower layer of an overlay on /usr/local/modules/<module>, writable like the rest of the OS; upper and work in
# /disk/fs/overlay/<name> (one per version, emptied by reset.overlay in the initramfs)
mountOne() {
	N=$(name "$1")
	[ -f "$IMG/$N.img" ] || return 1
	O=$OVERLAY/$N
	mkdir -p "$O/lower" "$O/upper" "$O/work" "/usr/local/modules/$1"
	mountpoint -q "$O/lower" || mount -t squashfs -o loop,ro "$IMG/$N.img" "$O/lower" || return 1
	mountpoint -q "/usr/local/modules/$1" || mount -t overlay -o "lowerdir=$O/lower/usr/local/modules/$1,upperdir=$O/upper,workdir=$O/work" none "/usr/local/modules/$1"
}

# fail name message: for starting.php
fail() {
	echo "$2"
	echo "$2" > "$STATE/$1.error"
	exit 1
}

ACTION="nothing"
while getopts hdm opt; do
	case "$opt" in
		h) helper;;
		d) ACTION="download";;
		m) ACTION="mount";;
	esac
done
shift $((OPTIND -1))
MODULE=$1
case "$MODULE" in *[!a-z0-9_]*) echo "Bad module"; exit 1;; esac
# Without _os_.img the initramfs booted _osfull_.img, which holds every module: nothing to mount or download
if [ $ACTION != "nothing" ] && [ ! -f "$IMG/_os_.img" ]; then
	echo "Full OS: every module is in _osfull_.img"
	exit 0
fi

if [ $ACTION = "mount" ]; then
	if [ -n "$MODULE" ]; then
		mountOne "$MODULE"
		exit
	fi
	for M in $(jq -r 'to_entries[] | select(.value.separateSquashfs == true) | .key' $MODULES); do
		mountOne "$M" || echo "No image for $M"
	done
	exit 0
fi

if [ $ACTION = "download" ]; then
	[ -n "$MODULE" ] || helper
	[ "$(jq -r --arg m "$MODULE" '.[$m].separateSquashfs == true' $MODULES)" = "true" ] || { echo "$MODULE has no image"; exit 1; }
	N=$(name "$MODULE")
	mkdir -p "$STATE"
	chmod 755 "$STATE"
	# One download per module (starting.php wakes the module every 3 s)
	exec 9> "$STATE/$MODULE.lock"
	flock -n 9 || exit 0
	if [ ! -f "$IMG/$N.img" ]; then
		rm -f "$STATE/$N.error"
		SUM=$(curl -fsSL -m 30 "$URL/$N.img.sha256" | cut -d " " -f 1)
		SIZE=$(curl -fsSIL -m 30 "$URL/$N.img" | tr -d "\r" | awk 'tolower($1) == "content-length:" { s = $2 } END { print s }')
		[ -n "$SUM" ] && [ -n "$SIZE" ] || fail "$N" "Cannot reach $URL/$N.img"
		PART=$(stat -c %s "$IMG/$N.img.part" 2> /dev/null || echo 0)
		[ $(($(df -B1 --output=avail "$IMG" | tail -n 1) + PART)) -gt "$SIZE" ] || fail "$N" "Not enough space on the disk"
		echo "$SIZE" > "$STATE/$N.size"
		# -C -: resumes a download interrupted (reboot, network)
		curl -fsSL -C - -o "$IMG/$N.img.part" "$URL/$N.img" || fail "$N" "Download interrupted"
		if [ "$(sha256sum "$IMG/$N.img.part" | cut -d " " -f 1)" != "$SUM" ]; then
			rm -f "$IMG/$N.img.part"
			fail "$N" "Corrupted download"
		fi
		mv "$IMG/$N.img.part" "$IMG/$N.img"
		rm -f "$STATE/$N.size"
	fi
	# The images and overlays of the other versions of the module (never mounted: init.sh mounts the version of the json)
	for F in "$IMG/$MODULE"-*.img "$IMG/$MODULE"-*.img.part; do
		[ -f "$F" ] && [ "$F" != "$IMG/$N.img" ] && rm -f "$F"
	done
	for F in "$OVERLAY/$MODULE"-*; do
		[ -d "$F" ] && [ "$F" != "$OVERLAY/$N" ] && ! mountpoint -q "$F/lower" && rm -rf "$F"
	done
	mountOne "$MODULE" || fail "$N" "Cannot mount $IMG/$N.img"
	# Their start at boot failed without the image: clear the start limit before the wake starts them
	for SV in $(jq -r --arg m "$MODULE" '.[$m].services // [] | .[]' $MODULES); do
		systemctl reset-failed "$SV.service" 2> /dev/null
	done
	exit 0
fi

helper
