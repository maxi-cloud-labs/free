#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset tooljet##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
PRIMARY="${CLOUDNAME}.maxi.cloud"
EMAIL="admin@${PRIMARY}"
PASSWD=$(pwgen -s 16 1)
DBPASSP=$(pwgen -s 16 1)
D=/disk/admin/modules/tooljet
PORT=8199

systemctl stop tooljet.service tooljetpostgrest.service
# The application database and the "ToolJet database" (PostgREST); the user makes a role per workspace in the latter
# The password of postgres (md5 for local connections once the postgresql module is set up)
export PGPASSWORD=$(jq -r ".password // empty" /disk/admin/modules/_config_/postgresql.json 2> /dev/null)
su postgres -c "psql" << EOF
DROP DATABASE IF EXISTS tooljetdb;
DROP DATABASE IF EXISTS tooljetuserdb;
DROP USER IF EXISTS tooljetuser;
CREATE USER tooljetuser WITH ENCRYPTED PASSWORD '${DBPASSP}' CREATEROLE;
CREATE DATABASE tooljetdb OWNER tooljetuser;
CREATE DATABASE tooljetuserdb OWNER tooljetuser;
\c tooljetdb
CREATE EXTENSION IF NOT EXISTS pgcrypto;
\q
EOF

rm -rf $D
mkdir -p $D
cat > $D/env << EOF
TOOLJET_HOST=https://tooljet.${PRIMARY}
LOCKBOX_MASTER_KEY=$(openssl rand -hex 32)
SECRET_KEY_BASE=$(openssl rand -hex 64)
MFA_MASTER_SECRET=$(openssl rand -hex 32)
PG_HOST=127.0.0.1
PG_PORT=5432
PG_DB=tooljetdb
PG_USER=tooljetuser
PG_PASS=${DBPASSP}
# The databases (and pgcrypto) are made above: tooljetuser has no CREATEDB (create-database.js fails on it otherwise)
PG_DB_OWNER=false
TOOLJET_DB=tooljetuserdb
TOOLJET_DB_HOST=127.0.0.1
TOOLJET_DB_PORT=5432
TOOLJET_DB_USER=tooljetuser
TOOLJET_DB_PASS=${DBPASSP}
TOOLJET_DB_RECONFIG=true
PGRST_HOST=http://127.0.0.1:8200
PGRST_DB_URI=postgres://tooljetuser:${DBPASSP}@127.0.0.1:5432/tooljetuserdb
PGRST_JWT_SECRET=$(openssl rand -hex 32)
PGRST_DB_PRE_CONFIG=postgrest.pre_config
REDIS_HOST=127.0.0.1
REDIS_PORT=6379
REDIS_DB=4
SERVE_CLIENT=true
CHECK_FOR_UPDATES=false
DISABLE_TOOLJET_TELEMETRY=true
DISABLE_SIGNUPS=true
DEFAULT_FROM_EMAIL=tooljet@${PRIMARY}
SMTP_DOMAIN=127.0.0.1
SMTP_PORT=25
EOF
chmod 600 $D/env
chown -R admin:admin $D

# As server/scripts/boot.sh: databases and migrations, then the first admin through the setup-super-admin API (the /setup page)
cd /usr/local/modules/tooljet/server
su -s /bin/sh admin -c "set -a; . $D/env; set +a; export NODE_ENV=production; node dist/scripts/create-database.js && node ./node_modules/typeorm/cli.js migration:run --dataSource dist/src/migration-helpers/db-migrations-datasource.js && node ./node_modules/typeorm/cli.js migration:run --dataSource dist/src/migration-helpers/data-migrations-datasource.js" > $D/migrate.log 2>&1 || echo "tooljet: migrations failed, see $D/migrate.log"
systemctl start tooljetpostgrest.service tooljet.service
systemctl enable tooljetpostgrest.service tooljet.service
for I in $(seq 120); do
	curl -s -m 5 -o /dev/null http://127.0.0.1:${PORT}/api/health && break
	sleep 2
done
jq -n --arg e "$EMAIL" --arg p "$PASSWD" --arg w "$CLOUDNAME" '{email:$e, name:"Admin", password:$p, workspaceName:$w}' | \
	curl -s -o /dev/null -w "setup-super-admin %{http_code}\n" -H "Content-Type: application/json" -d @- http://127.0.0.1:${PORT}/api/onboarding/setup-super-admin

echo "{\"email\":\"${EMAIL}\", \"password\":\"${PASSWD}\", \"dbname\":\"tooljetdb\", \"dbuser\":\"tooljetuser\", \"dbpass\":\"${DBPASSP}\"}" > /disk/admin/modules/_config_/tooljet.json
chown admin:admin /disk/admin/modules/_config_/tooljet.json

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
