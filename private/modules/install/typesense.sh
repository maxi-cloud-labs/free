#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

cd /home/ai/build
wget -nv https://dl.typesense.org/releases/30.2/typesense-server-30.2-arm64-lg-page16.deb
dpkg -i typesense-server*.deb
systemctl disable typesense-server
rm -f /etc/typesense/typesense-server.ini
ln -sf /disk/admin/modules/typesense/typesense-server.ini /etc/typesense
