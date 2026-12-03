#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

V=${VERSION#v}
FILE=authelia_${V}-1_arm64.deb
cd /home/ai/build
WGET https://github.com/authelia/authelia/releases/download/v${V}/$FILE
dpkg -i $FILE
# Our services/authelia.service (user admin, config in /disk) replaces the one of the package
systemctl disable --now authelia.service
