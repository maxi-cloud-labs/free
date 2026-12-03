#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset hoodik##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
SECRET=$(tr -dc 'a-f0-9' < /dev/urandom | head -c 64)

systemctl stop hoodik.service
rm -rf /disk/admin/modules/hoodik
mkdir -p /disk/admin/modules/hoodik
# The keys of a user are created in the browser (end-to-end encryption): the first user who registers is the admin
cat > /disk/admin/modules/hoodik/env << EOF
DATA_DIR=/disk/admin/modules/hoodik
HTTP_ADDRESS=127.0.0.1
HTTP_PORT=8132
SSL_DISABLED=true
JWT_SECRET=${SECRET}
APP_URL=https://hoodik.${CLOUDNAME}.maxi.cloud
APP_CLIENT_URL=https://hoodik.${CLOUDNAME}.maxi.cloud
COOKIE_SECURE=false
MAILER_TYPE=none
EOF
chmod 600 /disk/admin/modules/hoodik/env
chown -R admin:admin /disk/admin/modules/hoodik
systemctl start hoodik.service
systemctl enable hoodik.service

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
