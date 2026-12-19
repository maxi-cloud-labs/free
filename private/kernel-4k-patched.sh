#!/bin/sh
# 4K-page kernel with 48-bit virtual addresses for the Pi5 (gVisor needs 4K pages, MongoDB's tcmalloc needs more
# than the 39 bits of the stock rpi-v8 kernel). Same source as the stock kernel (orig + Raspberry Pi Debian patches,
# rpi.patch included: without it no Wi-Fi WPA3/SAE, no RP1 Ethernet), stock rpi-v8 config with ARM64_VA_BITS_48.
# It is a config change of the core (page table levels), not a module: the whole Image and all modules are rebuilt.
# The 16K kernel (kernel_2712.img, initramfs_2712, config.txt) stays as is, the 4K one is added next to it:
#   kernel8va48.img, initramfs8va48 and /lib/modules/<release>, tryboot.txt + config.txt.4k (4K), config.txt.16k (16K)
# Test once with "reboot '0 tryboot'": a power cycle comes back on the 16K kernel.

helper() {
echo "*******************************************************"
echo "Usage for kernel-4k-patched [-j jobs] [-h]"
echo "j:	parallel jobs of make (default 3: the Pi5 browns out under a sustained 4-core load)"
echo "h:	Print this usage and exit"
exit 0
}

JOBS=3
while getopts j:h opt; do
	case "$opt" in
		j) JOBS=$OPTARG;;
		h) helper;;
	esac
done

if [ "m$(id -u)" != "m0" ]; then
	echo "You need to be root"
	exit 1
fi

VER=6.18.65
DEB=1+rpt1
K="$VER+rpt-rpi-v8va48"
POOL=https://archive.raspberrypi.com/debian/pool/main/l/linux
BUILD=/home/ai/build/kernel-4k
SRC="$BUILD/linux-$VER"
BOOTMNT=/tmp/kernel-4k-boot

fail() {
	echo "Error: $1"
	exit 1
}

apt-get -y install build-essential bc bison flex libssl-dev libelf-dev kmod cpio xz-utils zstd wget patch initramfs-tools-core

# Source: the same as the stock package linux-image-$VER+rpt-rpi-v8
mkdir -p "$BUILD"
cd "$BUILD" || fail "$BUILD"
for F in "linux_$VER.orig.tar.xz" "linux_$VER-$DEB.debian.tar.xz" "linux-image-$VER+rpt-rpi-v8_$VER-${DEB}_arm64.deb"; do
	[ -f "$F" ] || wget -q "$POOL/$F" || fail "download $F"
done
if [ ! -f "$SRC/.patched" ]; then
	rm -rf "$SRC" debian
	tar xJf "linux_$VER.orig.tar.xz" || fail "orig"
	tar xJf "linux_$VER-$DEB.debian.tar.xz" debian/patches || fail "debian"
	for P in $(grep -v "^#" debian/patches/series); do
		patch -d "$SRC" -p1 -s < "debian/patches/$P" || fail "patch $P"
	done
	touch "$SRC/.patched"
fi

# Config of the stock rpi-v8 kernel (from its package, nothing installed), 48-bit virtual addresses
dpkg-deb --fsys-tarfile "linux-image-$VER+rpt-rpi-v8_$VER-${DEB}_arm64.deb" | tar x -O "./boot/config-$VER+rpt-rpi-v8" > "$SRC/.config" || fail "config"
cd "$SRC" || fail "$SRC"
scripts/config --set-str LOCALVERSION "+rpt-rpi-v8va48" --disable LOCALVERSION_AUTO --disable ARM64_VA_BITS_39 --enable ARM64_VA_BITS_48
make -s olddefconfig
grep -q "^CONFIG_ARM64_VA_BITS=48" .config || fail "VA_BITS"
grep -q "^CONFIG_ARM64_4K_PAGES=y" .config || fail "4K pages"
[ "$(make -s kernelrelease)" = "$K" ] || fail "release $(make -s kernelrelease)"

echo "Building $K with $JOBS jobs (log $BUILD/build.log)"
make -j"$JOBS" Image modules > "$BUILD/build.log" 2>&1 || fail "build, see $BUILD/build.log"
make -s modules_install || fail "modules_install"

# Out-of-tree modules of the project (st7735s, dongle) for this kernel too: modules-load= of cmdline.txt loads dongle
if [ -d /home/ai/kernel ]; then
	make -C "$SRC" M=/home/ai/kernel modules > "$BUILD/extra.log" 2>&1 || fail "extra modules, see $BUILD/extra.log"
	mkdir -p "/lib/modules/$K/extra"
	cp /home/ai/kernel/*.ko "/lib/modules/$K/extra/"
	make -C "$SRC" M=/home/ai/kernel clean > /dev/null 2>&1
fi
depmod "$K"

# Boot partition: the one labelled bootfs, a single one (two disks plugged = ambiguous)
[ "$(blkid -t LABEL=bootfs -o device | wc -l)" = 1 ] || fail "not exactly one bootfs partition"
BOOT=$(blkid -t LABEL=bootfs -o device)
mkdir -p "$BOOTMNT"
mountpoint -q "$BOOTMNT" || mount "$BOOT" "$BOOTMNT" || fail "mount $BOOT"
[ -f "$BOOTMNT/initramfs_2712" ] || fail "no initramfs_2712 on $BOOT"

# initramfs: the one of the 16K kernel (patched by initramfs.sh), its modules replaced by the same ones of this kernel
IRD="$BUILD/initramfs"
rm -rf "$IRD"
mkdir -p "$IRD"
cd "$IRD" || fail "$IRD"
# unmkinitramfs: the stock one is several cpio archives in a row (modules uncompressed, then init... in zstd)
unmkinitramfs "$BOOTMNT/initramfs_2712" "$IRD" || fail "initramfs_2712"
[ -f init ] || fail "initramfs_2712 without init (early/main split?)"
OLD=$(ls usr/lib/modules)
[ "$(echo "$OLD" | wc -l)" = 1 ] || fail "initramfs modules: $OLD"
for F in $(cd "usr/lib/modules/$OLD" && find . -name "*.ko*"); do
	X=${F%.xz}
	mkdir -p "usr/lib/modules/$K/$(dirname "$X")"
	if [ -f "/lib/modules/$K/$X.xz" ]; then
		xzcat "/lib/modules/$K/$X.xz" > "usr/lib/modules/$K/$X"
	elif [ -f "/lib/modules/$K/$X" ]; then
		cp "/lib/modules/$K/$X" "usr/lib/modules/$K/$X"
	else
		fail "module $X missing in $K"
	fi
done
cp "/lib/modules/$K/modules.order" "/lib/modules/$K/modules.builtin" "/lib/modules/$K/modules.builtin.modinfo" "usr/lib/modules/$K/"
rm -rf "usr/lib/modules/$OLD"
depmod -b "$IRD" "$K"
find . | cpio -H newc -o --quiet | zstd -q -19 > "$BUILD/initramfs8va48" || fail "initramfs"
cd "$BUILD" || fail "$BUILD"
rm -rf "$IRD"

cp "$SRC/arch/arm64/boot/Image" "$BOOTMNT/kernel8va48.img"
cp "$BUILD/initramfs8va48" "$BOOTMNT/initramfs8va48"
# Boot the 4K kernel by default (firmware.sh -k comments these two lines out for 16K)
grep -q "^kernel=kernel8va48.img" "$BOOTMNT/config.txt" || sed -i -e "s/^\[all\]$/[all]\nkernel=kernel8va48.img\ninitramfs initramfs8va48 followkernel/" "$BOOTMNT/config.txt"
sync
ls -l "$BOOTMNT"
umount "$BOOTMNT"
