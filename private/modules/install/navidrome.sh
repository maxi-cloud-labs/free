#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

V=${VERSION#v}
FILE=navidrome_${V}_linux_arm64.deb
cd /home/ai/build
WGET https://github.com/navidrome/navidrome/releases/download/v${V}/$FILE
dpkg -i $FILE
# Our services/navidrome.service (user admin, config in /disk) replaces the one of the package
systemctl disable --now navidrome.service
