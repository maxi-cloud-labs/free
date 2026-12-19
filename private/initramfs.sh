#!/bin/sh

helper() {
echo "*******************************************************"
echo "Usage for initramfs [-h]"
echo "f:	get original initramfs (a stock one since 6.18 has no resize2fs: keep the current .orig)"
echo "h:	Print this usage and exit"
exit 0
}

DISK=/dev/sda
FULL=0
while getopts fh opt; do
	case "$opt" in
		f) FULL=1;;
		h) helper;;
	esac
done

if [ "m`id -u`" != "m0" ]; then
	echo "You need to be root"
	exit 0
fi
cd `dirname $0`
echo "Current directory is now `pwd`"
PP=`pwd`

umount ${DISK}*
umount ${DISK}*
sync
if [ ! -b ${DISK}1 ]; then
	echo "No /dev${DISK}1..."
	exit 0
fi

# Both kernels: 16K (initramfs_2712, kernel_2712.img) and 4K 48-bit VA (initramfs8va48, kernel8va48.img of
# kernel-4k-patched.sh). Same userspace for both: initramfs_2712.orig (the current stock one has no resize2fs, needed
# by the first boot of initramfs.patch), patched with the overlay root, + squashfs/overlay of the kernel
patchInitramfs() {
	NAME=$1
	KERNEL=`ls /tmp/2/lib/modules/ | grep -- "-rpi-$2$"`
	if [ -z "$KERNEL" ]; then
		echo "Skipping $NAME: no kernel *-rpi-$2 on ${DISK}2"
		return
	fi
	echo "$NAME: kernel version $KERNEL"
	rm -f ../build/img/$NAME /tmp/initramfs_
	rm -rf /tmp/initramfs
	# unmkinitramfs: a stock initramfs is several cpio archives in a row (modules uncompressed, then init... in zstd)
	unmkinitramfs ../build/img/initramfs_2712.orig /tmp/initramfs
	if [ ! -f /tmp/initramfs/init ]; then
		echo "Error: no init in initramfs_2712.orig"
		rm -rf /tmp/initramfs
		return
	fi
	cd /tmp/initramfs
	mkdir -p /tmp/initramfs/usr/lib/modules/$KERNEL/kernel/fs/squashfs
	mkdir -p /tmp/initramfs/usr/lib/modules/$KERNEL/kernel/fs/overlayfs
	xzcat /tmp/2/lib/modules/$KERNEL/kernel/fs/squashfs/squashfs.ko.xz > /tmp/initramfs/usr/lib/modules/$KERNEL/kernel/fs/squashfs/squashfs.ko
	xzcat /tmp/2/lib/modules/$KERNEL/kernel/fs/overlayfs/overlay.ko.xz > /tmp/initramfs/usr/lib/modules/$KERNEL/kernel/fs/overlayfs/overlay.ko
	patch -p1 < ${PP}/initramfs.patch
	find . | cpio -o -H newc > /tmp/initramfs_
	cd ${PP}
	rm -rf /tmp/initramfs
	zstd -q /tmp/initramfs_ -o ../build/img/$NAME
	chmod 755 ../build/img/$NAME
	rm -f /tmp/initramfs_
}

umount ${DISK}*
umount ${DISK}*
if [ $FULL = 1 ]; then
	mount ${DISK}1 /tmp/1
	cp /tmp/1/initramfs_2712 ../build/img/initramfs_2712.orig
	umount ${DISK}1
fi
mount ${DISK}2 /tmp/2
patchInitramfs initramfs_2712 2712
patchInitramfs initramfs8va48 v8va48
umount ${DISK}*
umount ${DISK}*