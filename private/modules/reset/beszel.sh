#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset beszel##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
EMAIL="admin@${CLOUDNAME}.maxi.cloud"
PASSWD=$(pwgen -s -B -c -y -n -r "\"\!\'\`\$@~#%^&*()+={[}]|:;<>?/" 12 1)

systemctl stop beszel.service
rm -rf /disk/admin/modules/beszel
mkdir -p /disk/admin/modules/beszel
# The first user of the app and the superuser of PocketBase (/_/), made by the first start (initial-settings migration)
printf 'USER_EMAIL=%s\nUSER_PASSWORD=%s\n' "${EMAIL}" "${PASSWD}" > /disk/admin/modules/beszel/env
chmod 600 /disk/admin/modules/beszel/env
chown -R admin:admin /disk/admin/modules/beszel
echo "{\"email\":\"${EMAIL}\", \"password\":\"${PASSWD}\"}" > /disk/admin/modules/_config_/beszel.json
chown admin:admin /disk/admin/modules/_config_/beszel.json
systemctl start beszel.service
systemctl enable beszel.service

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
