#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset grav##################"
rm -rf /disk/admin/modules/grav
mkdir -p /disk/admin/modules/grav
cp -a /usr/local/modules/grav/user.bak /disk/admin/modules/grav/user
for D in assets backup cache images logs tmp; do
	mkdir /disk/admin/modules/grav/$D
done
chown -R www-data:admin /disk/admin/modules/grav

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
