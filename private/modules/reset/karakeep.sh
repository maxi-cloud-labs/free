#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset karakeep##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
SECRET=$(tr -dc 'a-f0-9' < /dev/urandom | head -c 64)
MEILI=$(jq -r .key /disk/admin/modules/_config_/meilisearch.json)

systemctl stop karakeep.service karakeep-workers.service
rm -rf /disk/admin/modules/karakeep
mkdir -p /disk/admin/modules/karakeep/data
# The first account created on the sign up page is the admin
cat > /disk/admin/modules/karakeep/env << EOF
NODE_ENV=production
NEXTAUTH_SECRET=${SECRET}
NEXTAUTH_URL=https://karakeep.${CLOUDNAME}.maxi.cloud
DATA_DIR=/disk/admin/modules/karakeep/data
MEILI_ADDR=http://127.0.0.1:7700
MEILI_MASTER_KEY=${MEILI}
EOF
chmod 600 /disk/admin/modules/karakeep/env
chown -R admin:admin /disk/admin/modules/karakeep
cd /usr/local/modules/karakeep/packages/db
su admin -c "set -a; . /disk/admin/modules/karakeep/env; pnpm migrate" > /tmp/reset-karakeep-$(date +%s).log 2>&1
systemctl start karakeep-workers.service karakeep.service
systemctl enable karakeep-workers.service karakeep.service

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
