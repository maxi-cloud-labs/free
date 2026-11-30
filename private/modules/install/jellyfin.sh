#!/bin/sh

MODULE=$(basename "$0" .sh)
VERSION=$(jq -r .version "$(dirname "$0")/../$MODULE.json")
echo "Installing $MODULE $VERSION"
DIR=/usr/local/modules/$MODULE

cd /home/ai/build
 wget -nv --show-progress --progress=bar:force:noscroll -O jellyfin.sh https://repo.jellyfin.org/install-debuntu.sh
SKIP_CONFIRM=1 bash jellyfin.sh
systemctl disable jellyfin
mv /etc/jellyfin /etc/jellyfin.bak
ln -sf /disk/admin/modules/jellyfin/config /etc/jellyfin
mv /var/lib/jellyfin /var/lib/jellyfin.bak
ln -sf /disk/admin/modules/jellyfin/data /var/lib/jellyfin
