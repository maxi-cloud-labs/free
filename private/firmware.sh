#!/bin/sh

helper() {
echo "*******************************************************"
echo "Usage for firmware [-a -b app -c -C -d disk -f -F -h -l NB -r -z]"
echo "a:	Clean _os*_.img and all downloads"
echo "b app:	Clean app image in download"
echo "c:	Clean _os_.img"
echo "C:	Clean _osfull_.img"
echo "d disk:	set /dev/disk[1-2] (sda or mmcblk0p)"
echo "f:	Create modules images"
echo "F:	Create modules images and full image"
echo "h:	Print this usage and exit"
echo "l:	Set loop number"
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
while getopts ab:cCd:fFhl:rz opt; do
	case "$opt" in
		a) CLEAN=3;;
		b) CLEAN=${OPTARG};;
		c) CLEAN=1;;
		C) CLEAN=2;;
		d) DISK="/dev/${OPTARG}";;
		f) FULL=1;;
		F) FULL=2;;
		h) helper;;
		l) LOSETUP=/dev/loop${OPTARG};;
		r) COMPRESSION=22;;
		z) FORCE=1;;
	esac
done

if [ "m`id -u`" != "m0" ]; then
	echo "You need to be root"
	exit 0
fi
cd `dirname $0`
echo "Current directory is now `pwd`"
PP=`pwd`/..
TMP_IMG=${PP}/build/tmp
IMG=${PP}/build/img
DOWNLOAD=${IMG}/download

umount ${DISK}*
umount ${DISK}*
sync
if [ ! -b ${DISK}1 ]; then
	echo "No /dev${DISK}1..."
	exit 0
fi

if [ $FORCE = 0 -a "m`blockdev --getsize64 ${DISK}`" != "m1024209543168" ]; then
	echo "Disk doesn't have the usual size. Are you sure? You can force with option -z"
	exit 0
fi

DATESTART=`date +%s`

umount ${DISK}*
umount ${DISK}*
rm -f ${IMG}/partition1.zip
mount ${DISK}1 /tmp/1
mount ${DISK}2 /tmp/2
cd /tmp/1
zip -q -r ${IMG}/partition1.zip ./bcm2712-rpi-5-b.dtb ./bcm2712-rpi-cm5-cm5io.dtb ./cmdline.txt ./config.txt ./kernel_2712.img ./overlays/overlay_map.dtb ./overlays/bcm2712d0.dtbo ./overlays/dwc2.dtbo ./overlays/dongle.dtbo ./overlays/st7735s.dtbo ./overlays/buttons.dtbo ./overlays/leds.dtbo ./overlays/uart0-pi5.dtbo ./overlays/uart2-pi5.dtbo ./Image ./mydonglecd.dtb
cd ${PP}
ROOTFS=/tmp/2
if [ "$CLEAN" = "1" ]; then
	rm -f ${TMP_IMG}/_os_.img
elif [ "$CLEAN" = "2" ]; then
	rm -f ${TMP_IMG}/_osfull_.img
elif [ "$CLEAN" = "3" ]; then
	rm -f ${TMP_IMG}/_os*_.img
	rm -rf ${DOWNLOAD}/
elif [ "$CLEAN" != "0" ]; then
	rm -f ${DOWNLOAD}/*${CLEAN}*
fi
NEED=0
if [ ! -f ${TMP_IMG}/_os_.img ]; then
	NEED=1
fi
if [ $FULL = 1 -a ! -d ${DOWNLOAD} ]; then
	NEED=1
fi
if [ $FULL = 2 -a ! -f ${TMP_IMG}/_osfull_.img ]; then
	NEED=1
fi
mkdir -p ${TMP_IMG}
mkdir -p ${IMG}
mkdir -p ${DOWNLOAD}
if [ $NEED = 0 ]; then
	echo "No rebuild"
else
	if [ ! -f ${PP}/client/src/assets/modulesmeta.json -o $(find ${PP}/private/modules -type f -printf '%T@ %p\n' | sort -n | tail -1 | cut -d " " -f2-) -nt ${PP}/client/src/assets/modulesmeta.json ]; then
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
	cp /etc/resolv.conf /tmp/2/etc/resolv.conf
	if [ ! -d ${ROOTFS}/usr/local/modules/betterauth -o $(find ${PP}/auth/src/ -type f -printf '%T@ %p\n' | sort -n | tail -1 | cut -d " " -f2-) -nt ${ROOTFS}/usr/local/modules/betterauth ]; then
		echo "Updating auth"
		rm -rf ${ROOTFS}/home/ai/auth
		cp -a ${PP}/auth ${ROOTFS}/home/ai/
		chroot ${ROOTFS} sh -c 'cd /home/ai/auth && ./prepare.sh -i'
	else
		echo "Nothing to update for auth"
	fi
	echo "Updating web"
	rm -rf ${PP}/client/web
	cd ${PP}/client
	echo "export const VERSION = '`cat ../rootfs/usr/local/modules/_core_/version.txt`';" > src/app/version.ts
	ionic --prod build
	rm -rf ${ROOTFS}/usr/local/modules/_core_/web
	cp -a ${PP}/client/web ${ROOTFS}/usr/local/modules/_core_
	rm -rf ${PP}/client/web
	if [ ! -f ${ROOTFS}/usr/local/modules/apache2/mod_app.so -o $(find ${PP}/moduleApache2 -type f -printf '%T@ %p\n' | sort -n | tail -1 | cut -d " " -f2-) -nt ${ROOTFS}/usr/local/modules/apache2/mod_app.so -o $(find ${PP}/private/modules -name "*.json" -printf '%T@ %p\n' | sort -n | tail -1 | cut -d " " -f2-) -nt ${ROOTFS}/usr/local/modules/apache2/mod_app.so ]; then
		rm -rf ${ROOTFS}/home/ai/moduleApache2
		cp -a ${PP}/moduleApache2 ${ROOTFS}/home/ai/
		chroot ${ROOTFS} sh -c 'cd /home/ai/moduleApache2 && make clean && make'
	else
		echo "Nothing to update for moduleApache2"
	fi
	echo "Updating login"
	rm -rf ${PP}/login/web
	cd ${PP}/login
	ionic --prod build
	rm -rf ${ROOTFS}/usr/local/modules/apache2/web
	cp -a ${PP}/login/web ${ROOTFS}/usr/local/modules/apache2
	rm -rf ${PP}/login/web
	rm -rf ${ROOTFS}/home/admin.default
	cp -a ${ROOTFS}/disk/admin ${ROOTFS}/home/admin.default

create() {
	grep -v -e '^#' -e '^$' ${PP}/private/squashfs-exclude.txt > /tmp/squashfs-exclude.txt
	LIST=""
	if [ "$1" != "full" ]; then
		for MODULEJSON in `ls ${PP}/private/modules | grep .json`; do
			if jq -e '.default.separateSquashfs' "${PP}/private/modules/${MODULEJSON}" 2>&1 > /dev/null; then
				LIST="$LIST ${MODULEJSON%.json}"
			fi
		done
	fi
	if [ ! -f ${TMP_IMG}/_os${1}_.img ]; then
		for MODULE in ${LIST}; do
			echo usr/local/modules/${MODULE} >> /tmp/squashfs-exclude.txt
		done
		sed -i -e 's|#LABEL=rootfs  /disk|LABEL=rootfs  /disk|' ${ROOTFS}/etc/fstab
		echo "######## WARNING ########"
		echo "${ROOTFS}/etc/fstab has been modified. It will be reverted once squashfs is finished"
		cd ${ROOTFS}
		DATESTARTS=`date +%s`
		mksquashfs . ${TMP_IMG}/_os${1}_.img -comp zstd -Xcompression-level $COMPRESSION -b 256K -noappend -wildcards -ef /tmp/squashfs-exclude.txt
		sed -i -e 's|LABEL=rootfs  /disk|#LABEL=rootfs  /disk|' ${ROOTFS}/etc/fstab
		rm -f /tmp/squashfs-exclude.txt
		DATEFINISHS=`date +%s`
		DELTAS=$((DATEFINISHS - DATESTARTS))
		echo "Squashfs done in $((DELTAS / 60))m $((DELTAS % 60))s"
	fi
	if [ "$2" = "download" ]; then
		# <module>-<version>.img (version file-name safe in modulesdefault.json) and its sha256: both go to
		# https://maxi.cloud/download/ for the devices without the image (img.sh -d)
		for MODULE in ${LIST}; do
			NAME=${MODULE}-$(jq -r --arg m ${MODULE} '.[$m].version' ${ROOTFS}/usr/local/modules/_core_/web/assets/modulesdefault.json)
			for F in ${DOWNLOAD}/${MODULE}-*.img; do
				[ -f "$F" ] && [ "$F" != ${DOWNLOAD}/${NAME}.img ] && rm -f "$F"
			done
			if [ ! -f ${DOWNLOAD}/${NAME}.img ] || [ ${ROOTFS}/usr/local/modules/${MODULE} -nt ${DOWNLOAD}/${NAME}.img ]; then
				mkdir -p /tmp/_stage/usr/local/modules/${MODULE}
				mount --bind ${ROOTFS}/usr/local/modules/${MODULE} /tmp/_stage/usr/local/modules/${MODULE}
				mksquashfs /tmp/_stage ${DOWNLOAD}/${NAME}.img -comp zstd -Xcompression-level $COMPRESSION -b 256K -noappend
				umount /tmp/_stage/usr/local/modules/${MODULE}
				rmdir /tmp/_stage/usr/local/modules/${MODULE}
			fi
			[ ${DOWNLOAD}/${NAME}.img.sha256 -nt ${DOWNLOAD}/${NAME}.img ] || (cd ${DOWNLOAD} && sha256sum ${NAME}.img) > ${DOWNLOAD}/${NAME}.img.sha256
		done
	fi
	cd ${PP}
}

	if [ $FULL = 2 ]; then
		create "full"
	else
		create "" "$([ $FULL -gt 0 ] && echo 'download')"
	fi
fi
sync
umount ${DISK}*
umount ${DISK}*

image() {
	SIZEOS=$(du -b ${TMP_IMG}/_os${1}_.img | cut -f1)
	echo "Squashfs Size: $((SIZEOS / 1024 / 1024)) MiB = $((SIZEOS / 1024 / 1024 / 1024)) GiB"
	SIZE=$(((SIZEOS + (1024 + 128 + 4) * 1024 * 1024) / 1024 / 1024 / 4))
	echo "Img Size: $((SIZE * 4)) MiB = $((SIZE * 4 / 1024)) GiB"
	IMGF=${IMG}/maxi${1:+"-$1"}-arm64.img
	rm -f ${IMGF}
	fallocate -l $((SIZE * 4 * 1024 * 1024)) ${IMGF}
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
	sync
	losetup --partscan --show --direct-io=on ${LOSETUP} ${IMGF}
	if [ $? != 0 ]; then
		echo "ERROR losetup"
		exit 1
	fi
	mkfs.fat -F 32 ${LOSETUP}p1
	fatlabel ${LOSETUP}p1 bootfs
	mkfs.ext4 -E lazy_itable_init=0,lazy_journal_init=0 ${LOSETUP}p2
	e2label ${LOSETUP}p2 rootfs
	sync
	umount ${LOSETUP}*
	umount ${LOSETUP}*
	mount ${LOSETUP}p1 /tmp/1
	unzip -q -d /tmp/1/ ${IMG}/partition1.zip
	cp ${IMG}/initramfs_2712 /tmp/1
	mount ${LOSETUP}p2 /tmp/2
	rm -rf /tmp/2/lost+found/
	mkdir -p /tmp/2/fs/upper/ /tmp/2/fs/lower/ /tmp/2/fs/overlay/ /tmp/2/fs/work/ /tmp/2/fs/img/
	DATESTARTS=`date +%s`
	dd if=${TMP_IMG}/_os${1}_.img of=/tmp/2/fs/img/_os${1}_.img bs=16M oflag=direct status=progress
	sync
	sync
	DATEFINISHS=`date +%s`
	DELTAS=$((DATEFINISHS - DATESTARTS))
	echo "Copy done in $((DELTAS / 60))m $((DELTAS % 60))s"
	umount ${LOSETUP}*
	umount ${LOSETUP}*
	e2fsck -f -p ${LOSETUP}p2
	mount ${LOSETUP}p2 /tmp/2
	rm -rf /tmp/2/lost+found
	umount ${LOSETUP}*
	umount ${LOSETUP}*
	e2fsck -f -p ${LOSETUP}p2
	sync
	losetup -d ${LOSETUP}
}

image "$([ $FULL = 2 ] && echo 'full')"
rm -rf ${TMP_IMG}/
#To access _os*_.img:
#mount -o loop,offset=138412032 build/img/maxi-full-arm64.img /tmp/2
#cp /tmp/2/fs/img/_os*_.img ...
#umount /tmp/2

DATEFINISH=`date +%s`
DELTA=$((DATEFINISH - DATESTART))
echo "Done in $((DELTA / 60))m $((DELTA % 60))s"
