#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

V=${VERSION#v}
FILE=grafana_${V}_42849527790_linux_arm64.deb
cd /home/ai/build
WGET https://github.com/grafana/grafana/releases/download/v${V}/$FILE
apt-get -y install adduser libfontconfig1 musl
dpkg -i $FILE
# Our services/grafana.service (user admin, config in /disk) replaces grafana-server.service of the package
systemctl disable --now grafana-server.service
