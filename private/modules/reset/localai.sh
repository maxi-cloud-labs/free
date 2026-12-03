#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset localai##################"
systemctl stop localai.service
rm -rf /disk/admin/modules/localai
mkdir -p /disk/admin/modules/localai/models /disk/admin/modules/localai/backends /disk/admin/modules/localai/data
chown -R admin:admin /disk/admin/modules/localai
systemctl start localai.service
systemctl enable localai.service

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
