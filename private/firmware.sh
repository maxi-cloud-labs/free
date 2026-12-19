#!/bin/sh

helper() {
echo "*******************************************************"
echo "Usage for firmware [-a -b app -d disk -f -F -h -k -l nb -r -p -z]"
echo "a:	Clean all downloads"
echo "b app:	Clean app image in download"
echo "d disk:	set /dev/disk[1-2] (sda or mmcblk0p)"
echo "f:	Create modules images"
echo "F:	Create full image"
echo "h:	Print this usage and exit"
echo "k:	Use 16k-page kernel"
echo "l nb:	Set loop number"
echo "p:	Do production"
echo "r:	Compress to the maximum"
echo "z:	Force if disk size is not the usual"
exit 0
}

DISK=/dev/sda
LOSETUP=/dev/loop5
FINAL=0
CLEAN=0
FORCE=0
COMPRESSION=3
FULL=0
PRODUCTION=0
KERNELPAGE=4
while getopts ab:d:fFhkl:prz opt; do
	case "$opt" in
		a) CLEAN=1;;
		b) CLEAN=${OPTARG};;
		d) DISK="/dev/${OPTARG}";;
		f) FULL=1;;
		F) FULL=2;;
		h) helper;;
		k) KERNELPAGE=16;;
		l) LOSETUP=/dev/loop${OPTARG};;
		p) PRODUCTION=1;;
		r) COMPRESSION=22;;
		z) FORCE=1;;
	esac
done

if [ "m`id -u`" != "m0" ]; then
	echo "You need to be root"
	exit 0
fi

DATESTART=`date +%s`
cd `dirname $0`
echo "Current directory is now `pwd`"
PP=`pwd`/..
IMG=${PP}/build/img
DOWNLOAD=${IMG}/download
ROOTFS=/tmp/2
ROOTLOOP=/tmp/3

umount ${DISK}* || umount ${DISK}*
sync
if [ ! -b ${DISK}1 ]; then
	echo "No /dev${DISK}1..."
	exit 0
fi

if [ $FORCE = 0 -a "m`blockdev --getsize64 ${DISK}`" != "m1024209543168" ]; then
	echo "Disk doesn't have the usual size. Are you sure? You can force with option -z"
	exit 0
fi

mkdir -p ${IMG}
if [ $FULL = 2 ]; then
	rm -f ${IMG}/maxi-full-arm64.img
else
	rm -f ${IMG}/maxi-arm64.img
fi
mkdir -p ${DOWNLOAD}
if [ "$CLEAN" = "1" ]; then
	rm -rf ${DOWNLOAD}
elif [ "$CLEAN" != "0" ]; then
	rm -f ${DOWNLOAD}/*${CLEAN}*
fi
mkdir -p ${DOWNLOAD}

rm -f ${IMG}/partition1.zip
mount ${DISK}1 /tmp/1
cd /tmp/1
zip -q -r ${IMG}/partition1.zip ./bcm2712-rpi-5-b.dtb ./bcm2712-rpi-cm5-cm5io.dtb ./cmdline.txt ./config.txt ./kernel_2712.img ./kernel8va48.img ./overlays/overlay_map.dtb ./overlays/bcm2712d0.dtbo ./overlays/dwc2.dtbo ./overlays/dongle.dtbo ./overlays/st7735s.dtbo ./overlays/buttons.dtbo ./overlays/leds.dtbo ./overlays/uart0-pi5.dtbo ./overlays/uart2-pi5.dtbo ./Image ./mydonglecd.dtb
cd ${PP}
umount /tmp/1

build() {
	if [ ! -f ${PP}/client/src/assets/modulesmeta.json -o $(find ${PP}/private/modules -type f -printf '%T@ %p\n' | sort -n | tail -1 | cut -d " " -f2-) -nt ${PP}/client/src/assets/modulesmeta.json -o ${PP}/private/modules-update.php -nt ${PP}/client/src/assets/modulesmeta.json ]; then
		php ${PP}/private/modules-update.php
	else
		echo "Nothing to update for modules"
	fi
	tar -xjpf /work/ai.inout/private/img/modules-artik.tbz2 -C ${ROOTFS}/lib/modules/
	${PP}/auth/prepare.sh -c
	rm -rf ${PP}/rootfs/usr/local/modules/_core_/reset
	cp -a ${PP}/private/modules/reset/ ${PP}/rootfs/usr/local/modules/_core_/
	rm -rf ${ROOTFS}/usr/local/modules/_core_/reset
	cp -a ${PP}/rootfs/usr/local/modules/_core_/reset ${ROOTFS}/usr/local/modules/_core_/
	cp ${PP}/private/modules/services/* ${ROOTFS}/etc/systemd/system/
	if [ ! -f ${ROOTFS}/usr/local/modules/_core_/app -o $(find ${PP}/app -type f -printf '%T@ %p\n' | sort -n | tail -1 | cut -d " " -f2-) -nt ${ROOTFS}/usr/local/modules/_core_/app ]; then
		rm -rf ${ROOTFS}/home/ai/app
		cp -a ${PP}/app ${ROOTFS}/home/ai/
		chroot ${ROOTFS} sh -c 'cd /home/ai/app && make clean && make'
	else
		echo "Nothing to update for app"
	fi
	if [ ! -f ${ROOTFS}/usr/local/modules/apache2/mod_app_ip.so -o $(find ${PP}/moduleIpApache2 -type f -printf '%T@ %p\n' | sort -n | tail -1 | cut -d " " -f2-) -nt ${ROOTFS}/usr/local/modules/apache2/mod_app_ip.so ]; then
		rm -rf ${ROOTFS}/home/ai/moduleIpApache2
		cp -a ${PP}/moduleIpApache2 ${ROOTFS}/home/ai/
		chroot ${ROOTFS} sh -c 'cd /home/ai/moduleIpApache2 && make clean && make'
	else
		echo "Nothing to update for moduleIpApache2"
	fi
	if [ ! -f ${ROOTFS}/usr/local/modules/pam/pam_app.so -o $(find ${PP}/pam -type f -printf '%T@ %p\n' | sort -n | tail -1 | cut -d " " -f2-) -nt ${ROOTFS}/usr/local/modules/pam/pam_app.so ]; then
		rm -rf ${ROOTFS}/home/ai/pam
		cp -a ${PP}/pam ${ROOTFS}/home/ai/
		chroot ${ROOTFS} sh -c 'cd /home/ai/pam && make clean && make'
	else
		echo "Nothing to update for pam"
	fi
	cp /etc/resolv.conf ${ROOTFS}/etc/resolv.conf
	if [ ! -d ${ROOTFS}/usr/local/modules/betterauth -o $(find ${PP}/auth/src/ -type f -printf '%T@ %p\n' | sort -n | tail -1 | cut -d " " -f2-) -nt ${ROOTFS}/usr/local/modules/betterauth ]; then
		echo "Updating auth"
		rm -rf ${ROOTFS}/home/ai/auth
		cp -a ${PP}/auth ${ROOTFS}/home/ai/
		chroot ${ROOTFS} sh -c 'cd /home/ai/auth && ./prepare.sh -i'
	else
		echo "Nothing to update for auth"
	fi
	if [ ! -d ${ROOTFS}/usr/local/modules/_core_/web -o $(find ${PP}/client/src/ -type f -printf '%T@ %p\n' | sort -n | tail -1 | cut -d " " -f2-) -nt ${ROOTFS}/usr/local/modules/_core_/web ]; then
		echo "Updating web"
		rm -rf ${PP}/client/web
		cd ${PP}/client
		echo "export const VERSION = '`cat ../rootfs/usr/local/modules/_core_/version.txt`';" > src/app/version.ts
		ionic --prod build
		rm -rf ${ROOTFS}/usr/local/modules/_core_/web
		cp -a ${PP}/client/web ${ROOTFS}/usr/local/modules/_core_
		rm -rf ${PP}/client/web
	else
		echo "Nothing to update for client"
	fi
	if [ ! -f ${ROOTFS}/usr/local/modules/apache2/mod_app.so -o $(find ${PP}/moduleApache2 -type f -printf '%T@ %p\n' | sort -n | tail -1 | cut -d " " -f2-) -nt ${ROOTFS}/usr/local/modules/apache2/mod_app.so -o $(find ${PP}/private/modules -name "*.json" -printf '%T@ %p\n' | sort -n | tail -1 | cut -d " " -f2-) -nt ${ROOTFS}/usr/local/modules/apache2/mod_app.so ]; then
		rm -rf ${ROOTFS}/home/ai/moduleApache2
		cp -a ${PP}/moduleApache2 ${ROOTFS}/home/ai/
		chroot ${ROOTFS} sh -c 'cd /home/ai/moduleApache2 && make clean && make'
	else
		echo "Nothing to update for moduleApache2"
	fi
	if [ ! -d ${ROOTFS}/usr/local/modules/apache2/web -o $(find ${PP}/login/src/ -type f -printf '%T@ %p\n' | sort -n | tail -1 | cut -d " " -f2-) -nt ${ROOTFS}/usr/local/modules/apache2/web ]; then
		echo "Updating login"
		rm -rf ${PP}/login/web
		cd ${PP}/login
		ionic --prod build
		rm -rf ${ROOTFS}/usr/local/modules/apache2/web
		cp -a ${PP}/login/web ${ROOTFS}/usr/local/modules/apache2
		rm -rf ${PP}/login/web
	else
		echo "Nothing to update for login"
	fi
	rm -rf ${ROOTFS}/home/admin.default
	cp -a ${ROOTFS}/disk/admin ${ROOTFS}/home/admin.default
}

create() {
	grep -v -e '^#' -e '^$' ${PP}/private/squashfs-exclude.txt > /tmp/squashfs-exclude.txt
	if [ $PRODUCTION = 1 ]; then
		sed -i -e '/home\/ai/d' /tmp/squashfs-exclude.txt
		echo "/home/ai" >> /tmp/squashfs-exclude.txt
#		sed -i -e 's|ai:[^:]*:|ai:*:|' ${ROOTFS}/etc/shadow
#		sed -i -e 's|ai:[^:]*:|ai:*:|' ${ROOTFS}/etc/shadow-
	else
		sed -i -e '/etc\/netplan\//d' /tmp/squashfs-exclude.txt
	fi
	LIST=""
	if [ $FULL != 2 ]; then
		for MODULEJSON in `ls ${PP}/private/modules | grep .json`; do
			if jq -e '.default.separateSquashfs' "${PP}/private/modules/${MODULEJSON}" 2>&1 > /dev/null; then
				LIST="$LIST ${MODULEJSON%.json}"
			fi
		done
	fi
	for MODULE in ${LIST}; do
		echo usr/local/modules/${MODULE} >> /tmp/squashfs-exclude.txt
	done
	sed -i -e 's|#LABEL=rootfs  /disk|LABEL=rootfs  /disk|' ${ROOTFS}/etc/fstab
	echo "######## WARNING ########"
	echo "${ROOTFS}/etc/fstab has been modified. It will be reverted once squashfs is finished"
	cd ${ROOTFS}
	DATESTARTS=`date +%s`
	mksquashfs . ${ROOTLOOP}/fs/img/_os$([ $FULL = 2 ] && echo 'full')_.img -comp zstd -Xcompression-level $COMPRESSION -b 256K -small-readers 32 -block-readers 16 -noappend -wildcards -ef /tmp/squashfs-exclude.txt
	sed -i -e 's|LABEL=rootfs  /disk|#LABEL=rootfs  /disk|' ${ROOTFS}/etc/fstab
	rm -f /tmp/squashfs-exclude.txt
	DATEFINISHS=`date +%s`
	DELTAS=$((DATEFINISHS - DATESTARTS))
	echo "Squashfs done in $((DELTAS / 60))m $((DELTAS % 60))s"
	if [ $FULL = 1 ]; then
		# <module>-<version>.img (version of modulesmeta.json, file-name safe: checked by modules-update.php) and its sha256: both go to
		# https://maxi.cloud/download/ for the devices without the image (img.sh -d)
		for MODULE in ${LIST}; do
			NAME=${MODULE}-$(jq -r --arg m ${MODULE} '.[$m].version' ${ROOTFS}/usr/local/modules/_core_/web/assets/modulesmeta.json)
			for F in ${DOWNLOAD}/${MODULE}-*.img; do
				[ -f "$F" ] && [ "$F" != ${DOWNLOAD}/${NAME}.img ] && rm -f "$F"
			done
			if [ ! -f ${DOWNLOAD}/${NAME}.img ] || [ ${ROOTFS}/usr/local/modules/${MODULE} -nt ${DOWNLOAD}/${NAME}.img ]; then
				mkdir -p /tmp/_stage/usr/local/modules/${MODULE}
				mount --bind ${ROOTFS}/usr/local/modules/${MODULE} /tmp/_stage/usr/local/modules/${MODULE}
				mksquashfs /tmp/_stage ${DOWNLOAD}/${NAME}.img -comp zstd -Xcompression-level $COMPRESSION -b 256K -small-readers 32 -block-readers 16 -noappend
				umount /tmp/_stage/usr/local/modules/${MODULE}
				rmdir /tmp/_stage/usr/local/modules/${MODULE}
			fi
			[ ${DOWNLOAD}/${NAME}.img.sha256 -nt ${DOWNLOAD}/${NAME}.img ] || (cd ${DOWNLOAD} && sha256sum ${NAME}.img) > ${DOWNLOAD}/${NAME}.img.sha256
		done
	fi
	cd ${PP}
}

image() {
	if [ $FULL = 2 ]; then
		SIZE=40000000000
	else
		SIZE=20000000000
	fi
	IMGF=${IMG}/maxi$([ $FULL = 2 ] && echo '-full')-arm64.img
	echo "Max img size: $((SIZE * 4)) MiB = $((SIZE * 4 / 1024)) GiB"
	truncate -s $((SIZE * 4 * 1024 * 1024)) ${IMGF}
	dd if=${IMG}/sdcard-bootdelay1-m-s of=${IMGF} bs=$((1024 * 1024)) conv=notrunc
	losetup --show ${LOSETUP} ${IMGF}
	sfdisk -f ${LOSETUP} << EOF
8192,262144,c
270336,
EOF
	echo -n '\061' | dd of=${IMGF} bs=1 seek=25599 conv=notrunc
	sync
	partprobe ${LOSETUP}
	sync
	losetup -d ${LOSETUP}
	sync
	losetup --partscan --show --direct-io=on ${LOSETUP} ${IMGF}
	if [ $? != 0 ]; then
		echo "ERROR losetup"
		exit 1
	fi
	mkfs.fat -F 32 ${LOSETUP}p1
	fatlabel ${LOSETUP}p1 bootfs
	mkfs.ext4 -m 0.5 -E lazy_itable_init=0,lazy_journal_init=0 ${LOSETUP}p2
	e2label ${LOSETUP}p2 rootfs
	sync
	umount ${LOSETUP}*
	umount ${LOSETUP}*
	mount ${LOSETUP}p1 /tmp/1
	unzip -q -d /tmp/1/ ${IMG}/partition1.zip
	cp ${IMG}/initramfs_2712 /tmp/1
	cp ${IMG}/initramfs8va48 /tmp/1
	if [ $KERNELPAGE = 16 ]; then
		sed -i -e "s/^kernel=/#kernel=/" /tmp/1/config.txt
		sed -i -e "s/^initramfs /#initramfs/" /tmp/1/config.txt
	fi
	mount ${LOSETUP}p2 ${ROOTLOOP}
	rm -rf ${ROOTLOOP}/lost+found/
	mkdir -p ${ROOTLOOP}/fs/upper/ ${ROOTLOOP}/fs/lower/ ${ROOTLOOP}/fs/overlay/ ${ROOTLOOP}/fs/work/ ${ROOTLOOP}/fs/img/
	create
	sync
	umount ${LOSETUP}* || umount ${LOSETUP}*
	e2fsck -f -p ${LOSETUP}p2
	mount ${LOSETUP}p2 ${ROOTLOOP}
	rm -rf ${ROOTLOOP}/lost+found
	umount ${LOSETUP}* || umount ${LOSETUP}*
	e2fsck -f -p ${LOSETUP}p2
	# Shrink rootfs to its real minimum (-M, not the -P estimate), grow it to fill 4 MiB alignment, then partition 2,
	# then the image file. No margin: nothing writes to it before the initramfs grows it at first boot
	if ! resize2fs -M ${LOSETUP}p2; then
		echo "resize2fs -M failed"
		exit 1
	fi
	BS=$(dumpe2fs -h ${LOSETUP}p2 2>/dev/null | awk -F: '/^Block size/ {print $2 + 0}')
	BC=$(dumpe2fs -h ${LOSETUP}p2 2>/dev/null | awk -F: '/^Block count/ {print $2 + 0}')
	FSMB=$(((BC * BS + 4194303) / 4194304 * 4))
	resize2fs ${LOSETUP}p2 ${FSMB}M
	echo ",$((FSMB * 2048))" | sfdisk -f -N 2 ${LOSETUP}
	sync
	losetup -d ${LOSETUP}
	truncate -s $(((270336 + FSMB * 2048) * 512)) ${IMGF}
	echo "################################"
	echo "Final img ${IMGF}: `du -sh ${IMGF} | cut -f 1` (`du -sm ${IMGF} | cut -f 1` MiB)"
	echo "################################"
}

mount ${DISK}2 ${ROOTFS}
build
image
umount ${DISK}* || umount ${DISK}*
sync

#To access _osfull_.img:
#mount -o loop,offset=138412032 build/img/maxi-full-arm64.img /tmp/2
#cp /tmp/2/fs/img/_osfull_.img destination
#umount /tmp/2
#or
#debugfs -R "dump /fs/img/_osfull_.img destination" 'build/img/maxi-full-arm64.img?offset=138412032'

DATEFINISH=`date +%s`
DELTA=$((DATEFINISH - DATESTART))
echo "Done in $((DELTA / 60))m $((DELTA % 60))s"
