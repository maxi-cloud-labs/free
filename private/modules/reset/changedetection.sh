#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset changedetection##################"
systemctl stop changedetection.service
rm -rf /disk/admin/modules/changedetection
mkdir -p /disk/admin/modules/changedetection
chown -R admin:admin /disk/admin/modules/changedetection
systemctl start changedetection.service
systemctl enable changedetection.service

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
