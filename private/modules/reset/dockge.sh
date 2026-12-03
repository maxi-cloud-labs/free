#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset dockge##################"
systemctl stop dockge.service
# The admin account is created on the first visit
rm -rf /disk/admin/modules/dockge
mkdir -p /disk/admin/modules/dockge/data /disk/admin/modules/dockge/stacks
chown -R admin:admin /disk/admin/modules/dockge
systemctl start dockge.service
systemctl enable dockge.service

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
