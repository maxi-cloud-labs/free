#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset pgadmin4##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
EMAIL="admin@${CLOUDNAME}.maxi.cloud"
PASSWD=$(pwgen -s -B -c -y -n -r "\"\!\'\`\$@~#%^&*()+={[}]|:;<>?/" 12 1)

systemctl stop pgadmin4.service
rm -rf /disk/admin/modules/pgadmin4
mkdir -p /disk/admin/modules/pgadmin4/sessions /disk/admin/modules/pgadmin4/storage
chown -R admin:admin /disk/admin/modules/pgadmin4
cd /usr/local/modules/pgadmin4/app
su admin -c "PGADMIN_SETUP_EMAIL='${EMAIL}' PGADMIN_SETUP_PASSWORD='${PASSWD}' /usr/local/modules/pgadmin4/bin/python setup.py setup-db" > /tmp/reset-pgadmin4-$(date +%s).log 2>&1
echo "{\"email\":\"${EMAIL}\", \"password\":\"${PASSWD}\"}" > /disk/admin/modules/_config_/pgadmin4.json
chown admin:admin /disk/admin/modules/_config_/pgadmin4.json
systemctl start pgadmin4.service
systemctl enable pgadmin4.service

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
