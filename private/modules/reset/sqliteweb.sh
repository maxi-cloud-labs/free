#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset sqliteweb##################"
systemctl stop sqliteweb.service
rm -rf /disk/admin/modules/sqliteweb
mkdir -p /disk/admin/modules/sqliteweb
sqlite3 /disk/admin/modules/sqliteweb/database.db ""
chown -R admin:admin /disk/admin/modules/sqliteweb
systemctl start sqliteweb.service
systemctl enable sqliteweb.service

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
