#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset nocodb##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
EMAIL="admin@${CLOUDNAME}.maxi.cloud"
PASSWD=$(pwgen -s -B -c -y -n -r "\"\!\'\`\$@~#%^&*()+={[}]|:;<>?/" 12 1)
SECRET=$(tr -dc 'a-f0-9' < /dev/urandom | head -c 64)

systemctl stop nocodb.service
rm -rf /disk/admin/modules/nocodb
mkdir -p /disk/admin/modules/nocodb
# The super admin is created at the first start, when the database is empty
cat > /disk/admin/modules/nocodb/env << EOF
PORT=8159
NC_DB=sqlite3:///?database=/disk/admin/modules/nocodb/noco.db
NC_AUTH_JWT_SECRET=${SECRET}
NC_ADMIN_EMAIL=${EMAIL}
NC_ADMIN_PASSWORD=${PASSWD}
NC_PUBLIC_URL=https://nocodb.${CLOUDNAME}.maxi.cloud
NC_DISABLE_TELE=true
NC_INVITE_ONLY_SIGNUP=true
EOF
chmod 600 /disk/admin/modules/nocodb/env
echo "{\"email\":\"${EMAIL}\", \"password\":\"${PASSWD}\"}" > /disk/admin/modules/_config_/nocodb.json
chown admin:admin /disk/admin/modules/_config_/nocodb.json
chown -R admin:admin /disk/admin/modules/nocodb
systemctl start nocodb.service
systemctl enable nocodb.service

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
