#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset timeful##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
PRIMARY="${CLOUDNAME}.maxi.cloud"
DBPASSMO=$(pwgen -s 16 1)
D=/disk/admin/modules/timeful

systemctl stop timeful.service
# The database name is fixed in server/db/init.go
MONGODB_PASSWORD=$(jq -r ".password" /disk/admin/modules/_config_/mongodb.json)
mongosh --quiet --host 127.0.0.1 -u admin --authenticationDatabase admin -p "$MONGODB_PASSWORD" << EOF
use schej-it
db.dropDatabase()
try { db.dropUser("timefulUser") } catch (e) {}
db.createUser({ user: "timefulUser", pwd: "${DBPASSMO}", roles: [ { role: "readWrite", db: "schej-it" } ] })
EOF

rm -rf $D
mkdir -p $D
# server/.env (godotenv, read from the working directory). Without Google/Microsoft client ids, events are made without signing in
cat > $D/.env << EOF
MONGODB_URI=mongodb://timefulUser:${DBPASSMO}@127.0.0.1:27017/schej-it
ENCRYPTION_KEY=$(head -c 32 /dev/urandom | base64)
SESSION_SECRET=$(head -c 32 /dev/urandom | base64)
CORS_ORIGINS=https://timeful.${PRIMARY}
TRUSTED_PROXIES=127.0.0.1
EOF
chmod 600 $D/.env
chown -R admin:admin $D
systemctl start timeful.service
systemctl enable timeful.service

echo "{\"dbname\":\"schej-it\", \"dbuser\":\"timefulUser\", \"dbpass\":\"${DBPASSMO}\"}" > /disk/admin/modules/_config_/timeful.json
chown admin:admin /disk/admin/modules/_config_/timeful.json

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
