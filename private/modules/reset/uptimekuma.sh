#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset uptimekuma##################"
systemctl stop uptimekuma.service
rm -rf /disk/admin/modules/uptimekuma
mkdir -p /disk/admin/modules/uptimekuma
chown -R admin:admin /disk/admin/modules/uptimekuma
systemctl start uptimekuma.service
systemctl enable uptimekuma.service

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
