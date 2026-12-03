#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

V=${VERSION#v}
FILE=headscale_${V}_linux_arm64.deb
cd /home/ai/build
WGET https://github.com/juanfont/headscale/releases/download/v${V}/$FILE
dpkg -i $FILE
systemctl disable --now headscale.service
