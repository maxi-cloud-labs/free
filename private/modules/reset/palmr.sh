#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset palmr##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
PRIMARY="${CLOUDNAME}.maxi.cloud"
EMAIL="admin@${PRIMARY}"
PASSWD=$(pwgen -s 16 1)
D=/disk/admin/modules/palmr

systemctl stop palmrweb.service palmr.service
rm -rf $D
# The server keeps uploads/ and temp-uploads/ in its working directory (outside a container)
mkdir -p $D/prisma $D/uploads $D/temp-uploads
cp /usr/local/modules/palmr/infra/* $D/prisma/
cat > $D/env << EOF
PORT=8174
NODE_ENV=production
DATABASE_URL=file:$D/prisma/palmr.db
DISABLE_FILESYSTEM_ENCRYPTION=true
SECURE_SITE=true
EOF
chown -R admin:admin $D

# As infra/server-start.sh at the first run: schema then seed
cd /usr/local/modules/palmr/server
su -s /bin/sh admin -c "export PATH=/usr/local/bin:\$PATH DATABASE_URL=file:$D/prisma/palmr.db; ./node_modules/.bin/prisma db push --schema=./prisma/schema.prisma --skip-generate && node ./prisma/seed.js"

systemctl start palmr.service palmrweb.service
systemctl enable palmr.service palmrweb.service

# The first registered user is the admin (register needs no token while there are no users)
for I in $(seq 60); do
	curl -s -o /dev/null http://127.0.0.1:8174/health && break
	sleep 1
done
curl -s -X POST -H "Content-Type: application/json" http://127.0.0.1:8174/auth/register -d "{\"firstName\":\"Admin\",\"lastName\":\"${CLOUDNAME}\",\"username\":\"admin\",\"email\":\"${EMAIL}\",\"password\":\"${PASSWD}\"}"
echo
# The web app shows its first-user form while firstUserAccess is true (cleared by that form only)
su admin -c "sqlite3 /disk/admin/modules/palmr/prisma/palmr.db \"UPDATE app_configs SET value='false' WHERE key='firstUserAccess'\""

echo "{\"email\":\"${EMAIL}\", \"username\":\"admin\", \"password\":\"${PASSWD}\"}" > /disk/admin/modules/_config_/palmr.json
chown admin:admin /disk/admin/modules/_config_/palmr.json

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
