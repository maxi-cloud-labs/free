#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

V=${VERSION#v}
FILE=sharry-restserver_${V}_all.deb
cd /home/ai/build
WGET https://github.com/eikek/sharry/releases/download/v${V}/$FILE
dpkg -i $FILE
# Our services/sharry.service (user admin, config in /disk) replaces the one of the package
systemctl disable --now sharry-restserver.service
