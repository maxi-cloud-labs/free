#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset croodle##################"
rm -rf /disk/admin/modules/croodle
mkdir -p /disk/admin/modules/croodle
chown -R www-data:admin /disk/admin/modules/croodle

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
