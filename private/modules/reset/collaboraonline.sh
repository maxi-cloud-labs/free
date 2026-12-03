#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset collaboraonline##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
PASSWD=$(pwgen -s -B -c -y -n -r "\"\!\'\`\$@~#%^&*()+={[}]|:;<>?/" 12 1)

systemctl stop coolwsd.service
# The admin console (/browser/dist/admin/admin.html) and the hosts allowed to use it (WOPI)
coolconfig set-admin-password --user="${CLOUDNAME}" --password="${PASSWD}"
coolconfig set storage.wopi.host "[a-z0-9]+\.${CLOUDNAME}\.maxi\.cloud"
coolconfig set server_name "collaboraonline.${CLOUDNAME}.maxi.cloud"
echo "{\"username\":\"${CLOUDNAME}\", \"password\":\"${PASSWD}\"}" > /disk/admin/modules/_config_/collaboraonline.json
chown admin:admin /disk/admin/modules/_config_/collaboraonline.json
systemctl start coolwsd.service
systemctl enable coolwsd.service

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
