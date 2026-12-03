#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset pingvinshare##################"
systemctl stop pingvinshare.service pingvinshare-backend.service
# The admin account is the first one created on the web page
rm -rf /disk/admin/modules/pingvinshare
mkdir -p /disk/admin/modules/pingvinshare/uploads
chown -R admin:admin /disk/admin/modules/pingvinshare
systemctl start pingvinshare-backend.service pingvinshare.service
systemctl enable pingvinshare-backend.service pingvinshare.service

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
