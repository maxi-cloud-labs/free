#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

apt-get -y purge linux-headers*rpi-v8 linux-image*rpi-v8
rm -f /boot/cmdline.txt /boot/issue.txt /boot/config.txt
rm -f /boot/firmware/LICENCE.broadcom /boot/firmware/issue.txt

cd /home/ai/kernel
make
mkdir -p /boot/firmware/overlays
make install

echo -n " modules-load=dwc2,libcomposite,configs,dongle" >> /boot/firmware/cmdline.txt
sed -i -e 's/console=serial0,115200 console=tty1/console=tty1 console=serial0,115200/' /boot/firmware/cmdline.txt
sed -i -e 's/ root=[^ ]* / root=LABEL=rootfs /' /boot/firmware/cmdline.txt
sed -i -e 's/cfg80211.ieee80211_regdom=US/cfg80211.ieee80211_regdom=00/' /boot/firmware/cmdline.txt
cat > /boot/firmware/config.txt <<EOF
auto_initramfs=1
arm_64bit=1
arm_boost=1

[all]
dtoverlay=dwc2
dtoverlay=dongle
dtoverlay=st7735s
dtoverlay=buttons
dtoverlay=leds
dtoverlay=uart2
dtparam=uart0=on
dtparam=spi=on
dtparam=pciex1=1
dtparam=nvme
EOF

$(dirname "$0")/../../kernel-4k-patched.sh
