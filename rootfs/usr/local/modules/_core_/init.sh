#!/bin/sh

helper() {
echo "*******************************************************"
echo "Usage for init [-h]"
echo "h:		Print this usage and exit"
exit 0
}

if [ "m`id -u`" != "m0" ]; then
	echo "You need to be root"
	exit 0
fi

while getopts h opt
do
	case "$opt" in
		h) helper;;
	esac
done

if [ "`cat /dev/dongle_platform/model`" = "Dongle Std" ]; then
	modprobe -r dhd
	modprobe dhd nvram_path=/etc/wifi/nvram.txt firmware_path=/etc/wifi/fw.bin
	/usr/local/modules/_core_/init-std-bluetooth.sh &
fi

# Modules in their own squashfs (separateSquashfs): /disk/fs/img/$MODULE.img holds usr/local/modules/$MODULE (the layout the
# containers stack over _os_.img). That folder is the lower layer of an overlay on /usr/local/modules/$MODULE, writable like the
# rest of the OS; upper and work in /disk/fs/overlay/$MODULE (emptied by reset.overlay in the initramfs)
for IMG in /disk/fs/img/*.img; do
	MODULE=$(basename "$IMG" .img)
	case "$MODULE" in
		_os_*) continue;;
	esac
	O=/disk/fs/overlay/$MODULE
	mkdir -p $O/lower $O/upper $O/work /usr/local/modules/$MODULE
	mountpoint -q $O/lower || mount -t squashfs -o loop,ro "$IMG" $O/lower || continue
	mountpoint -q /usr/local/modules/$MODULE || mount -t overlay -o lowerdir=$O/lower/usr/local/modules/$MODULE,upperdir=$O/upper,workdir=$O/work none /usr/local/modules/$MODULE
done

`dirname $0`/container.sh -i

echo "Init done"
