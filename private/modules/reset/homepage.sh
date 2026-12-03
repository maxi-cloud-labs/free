#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset homepage##################"
systemctl stop homepage.service
# The default yaml files are created by Homepage at its first start
rm -rf /disk/admin/modules/homepage
mkdir -p /disk/admin/modules/homepage
chown -R admin:admin /disk/admin/modules/homepage
systemctl start homepage.service
systemctl enable homepage.service

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
