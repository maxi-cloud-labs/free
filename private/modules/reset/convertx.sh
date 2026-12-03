#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset convertx##################"
SECRET=$(tr -dc 'a-f0-9' < /dev/urandom | head -c 64)

systemctl stop convertx.service
rm -rf /disk/admin/modules/convertx
mkdir -p /disk/admin/modules/convertx/uploads /disk/admin/modules/convertx/output
# The first account is created on the first visit (registration is only open while there is no user)
echo "JWT_SECRET=${SECRET}" > /disk/admin/modules/convertx/env
chmod 600 /disk/admin/modules/convertx/env
chown -R admin:admin /disk/admin/modules/convertx
systemctl start convertx.service
systemctl enable convertx.service

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
