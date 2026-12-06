#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset onyx##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
PRIMARY="${CLOUDNAME}.maxi.cloud"
EMAIL="admin@${PRIMARY}"
PASSWD=$(pwgen -s 16 1)
DBPASS=$(pwgen -s 16 1)
D=/disk/admin/modules/onyx
L=/usr/local/modules/onyx
SERVICES="onyx.service onyxweb.service"

systemctl stop $SERVICES
# CREATEROLE: a migration creates the read-only role of the knowledge graph queries
export PGPASSWORD=$(jq -r ".password // empty" /disk/admin/modules/_config_/postgresql.json 2> /dev/null)
su postgres -c "psql" << EOF
DROP DATABASE IF EXISTS onyxdb;
DROP ROLE IF EXISTS db_readonly_user;
DROP USER IF EXISTS onyxuser;
CREATE USER onyxuser WITH ENCRYPTED PASSWORD '${DBPASS}' CREATEROLE;
CREATE DATABASE onyxdb OWNER onyxuser;
\q
EOF
unset PGPASSWORD

rm -rf $D
mkdir -p $D
# "Onyx Lite" (docker-compose.onyx-lite.yml): PostgreSQL only, no vector database (no connectors nor RAG search)
cat > $D/env << EOF
POSTGRES_HOST=127.0.0.1
POSTGRES_PORT=5432
POSTGRES_USER=onyxuser
POSTGRES_PASSWORD=${DBPASS}
POSTGRES_DB=onyxdb
AUTH_BACKEND=postgres
CACHE_BACKEND=postgres
FILE_STORE_BACKEND=postgres
DISABLE_VECTOR_DB=true
AUTH_TYPE=basic
USER_AUTH_SECRET=$(openssl rand -hex 32)
ENCRYPTION_KEY_SECRET=$(openssl rand -hex 16)
WEB_DOMAIN=https://onyx.${PRIMARY}
VALID_EMAIL_DOMAINS=${PRIMARY}
REQUIRE_EMAIL_VERIFICATION=false
DISABLE_TELEMETRY=true
SMTP_SERVER=127.0.0.1
SMTP_PORT=25
SMTP_STARTTLS=false
EMAIL_FROM=onyx@${PRIMARY}
LOG_LEVEL=warning
EOF
echo "WEB_DOMAIN=https://onyx.${PRIMARY}" > $D/env.web
chmod 600 $D/env $D/env.web
chown -R admin:admin $D

su -s /bin/sh admin -c "set -a; . $D/env; set +a; export PYTHONPATH=$L/backend; cd $L/backend; $L/venv/bin/alembic upgrade head" > $D/migrate.log 2>&1 || echo "onyx: migrations failed, see $D/migrate.log"
systemctl reset-failed $SERVICES 2> /dev/null
systemctl start $SERVICES
systemctl enable $SERVICES

# The admin (sign-up page of a first start): registered, then given the role of a first account (the anonymous user of the
# migrations is the first one)
for I in $(seq 90); do
	curl -sf -o /dev/null http://127.0.0.1:8206/health && break
	sleep 2
done
curl -s -o $D/register.log -w "%{http_code}" -X POST -H "Content-Type: application/json" \
	-d "{\"email\":\"${EMAIL}\",\"password\":\"${PASSWD}\"}" http://127.0.0.1:8206/auth/register | grep -q "^20" || echo "onyx: register failed, see $D/register.log"
export PGPASSWORD=$(jq -r ".password // empty" /disk/admin/modules/_config_/postgresql.json 2> /dev/null)
su postgres -c "psql -q -d onyxdb" << EOF
UPDATE "user" SET role = 'ADMIN' WHERE email = '${EMAIL}';
EOF
unset PGPASSWORD

echo "{\"email\":\"${EMAIL}\", \"password\":\"${PASSWD}\", \"dbname\":\"onyxdb\", \"dbuser\":\"onyxuser\", \"dbpass\":\"${DBPASS}\"}" > /disk/admin/modules/_config_/onyx.json
chown admin:admin /disk/admin/modules/_config_/onyx.json

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
