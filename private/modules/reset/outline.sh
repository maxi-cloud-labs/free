#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset outline##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
PRIMARY="${CLOUDNAME}.maxi.cloud"
EMAIL="admin@${PRIMARY}"
DBPASSP=$(pwgen -s 16 1)
D=/disk/admin/modules/outline
PORT=8187

systemctl stop outline.service
# The password of postgres (md5 for local connections once the postgresql module is set up)
export PGPASSWORD=$(jq -r ".password // empty" /disk/admin/modules/_config_/postgresql.json 2> /dev/null)
su postgres -c "psql" << EOF
DROP DATABASE IF EXISTS outlinedb;
DROP USER IF EXISTS outlineuser;
CREATE USER outlineuser WITH ENCRYPTED PASSWORD '${DBPASSP}';
CREATE DATABASE outlinedb OWNER outlineuser;
\c outlinedb
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS pg_trgm;
\q
EOF

rm -rf $D
mkdir -p $D/data
# Local file storage, sign-in links by mail through the local postfix (the email plugin: outline has no passwords)
cat > $D/env << EOF
URL=https://outline.${PRIMARY}
PORT=${PORT}
SECRET_KEY=$(openssl rand -hex 32)
UTILS_SECRET=$(openssl rand -hex 32)
DATABASE_URL=postgres://outlineuser:${DBPASSP}@127.0.0.1:5432/outlinedb
PGSSLMODE=disable
REDIS_URL=redis://127.0.0.1:6379/2
FILE_STORAGE=local
FILE_STORAGE_LOCAL_ROOT_DIR=${D}/data
FORCE_HTTPS=false
WEB_CONCURRENCY=1
DEFAULT_LANGUAGE=en_US
SMTP_HOST=127.0.0.1
SMTP_PORT=25
SMTP_SECURE=false
SMTP_FROM_EMAIL=outline@${PRIMARY}
RATE_LIMITER_ENABLED=false
EOF
chmod 600 $D/env
chown -R admin:admin $D
systemctl start outline.service
systemctl enable outline.service

# The first workspace and its admin (installation.create works once, while no team exists); the migrations run at the first start
for I in $(seq 180); do
	[ "$(curl -s -m 5 http://127.0.0.1:${PORT}/_health)" = "OK" ] && break
	sleep 2
done
jq -n --arg t "$CLOUDNAME" --arg e "$EMAIL" '{teamName:$t, userName:"Admin", userEmail:$e}' | \
	curl -s -o /dev/null -w "installation %{http_code}\n" -H "Content-Type: application/json" -d @- http://127.0.0.1:${PORT}/api/installation.create

echo "{\"email\":\"${EMAIL}\", \"dbname\":\"outlinedb\", \"dbuser\":\"outlineuser\", \"dbpass\":\"${DBPASSP}\"}" > /disk/admin/modules/_config_/outline.json
chown admin:admin /disk/admin/modules/_config_/outline.json

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
