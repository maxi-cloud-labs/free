#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset nocobase##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
PRIMARY="${CLOUDNAME}.maxi.cloud"
EMAIL="admin@${PRIMARY}"
DBPASSP=$(pwgen -s 16 1)
PASSWD=$(pwgen -s 16 1)
APPKEY=$(pwgen -s 40 1)
D=/disk/admin/modules/nocobase

systemctl stop nocobase.service
# PostgreSQL: mysql2 3.26 refuses caching_sha2_password over TCP without TLS (no RSA key retrieval)
# The password of postgres (md5 for local connections once the postgresql module is set up)
export PGPASSWORD=$(jq -r ".password // empty" /disk/admin/modules/_config_/postgresql.json 2> /dev/null)
su postgres -c "psql" << EOF
DROP DATABASE IF EXISTS nocobasedb;
DROP USER IF EXISTS nocobaseuser;
CREATE USER nocobaseuser WITH ENCRYPTED PASSWORD '${DBPASSP}';
CREATE DATABASE nocobasedb OWNER nocobaseuser;
\q
EOF

rm -rf $D
mkdir -p $D
cp -a /usr/local/modules/nocobase/storage.bak $D/storage
# The .env of create-nocobase-app, with the root user of `nocobase install`
cat > $D/env << EOF
APP_ENV=production
APP_KEY=${APPKEY}
APP_PORT=8175
API_BASE_PATH=/api/
API_BASE_URL=
DB_LOGGING=off
DB_DIALECT=postgres
DB_HOST=127.0.0.1
DB_PORT=5432
DB_DATABASE=nocobasedb
DB_USER=nocobaseuser
DB_PASSWORD=${DBPASSP}
INIT_ROOT_EMAIL=${EMAIL}
INIT_ROOT_PASSWORD=${PASSWD}
INIT_ROOT_NICKNAME=Admin
INIT_ROOT_USERNAME=admin
EOF
chmod 600 $D/env
chown -R admin:admin $D

cd /usr/local/modules/nocobase
su -s /bin/sh admin -c "HOME=$D ./node_modules/.bin/nocobase install --lang=en-US"

systemctl start nocobase.service
systemctl enable nocobase.service

echo "{\"email\":\"${EMAIL}\", \"username\":\"admin\", \"password\":\"${PASSWD}\", \"dbname\":\"nocobasedb\", \"dbuser\":\"nocobaseuser\", \"dbpass\":\"${DBPASSP}\"}" > /disk/admin/modules/_config_/nocobase.json
chown admin:admin /disk/admin/modules/_config_/nocobase.json

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
