#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset authentik##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
PRIMARY="${CLOUDNAME}.maxi.cloud"
EMAIL="admin@${PRIMARY}"
PASSWD=$(pwgen -s 16 1)
DBPASSP=$(pwgen -s 16 1)
D=/disk/admin/modules/authentik
PORT=8189

systemctl stop authentik.service
# The password of postgres (md5 for local connections once the postgresql module is set up)
export PGPASSWORD=$(jq -r ".password // empty" /disk/admin/modules/_config_/postgresql.json 2> /dev/null)
su postgres -c "psql" << EOF
DROP DATABASE IF EXISTS authentikdb;
DROP USER IF EXISTS authentikuser;
CREATE USER authentikuser WITH ENCRYPTED PASSWORD '${DBPASSP}';
CREATE DATABASE authentikdb OWNER authentikuser;
\q
EOF

rm -rf $D
mkdir -p $D/data/media $D/certs $D/templates
# The bootstrap variables make the akadmin user at the first start, instead of the initial-setup flow
cat > $D/env << EOF
AUTHENTIK_SECRET_KEY=$(pwgen -s 60 1)
AUTHENTIK_POSTGRESQL__HOST=127.0.0.1
AUTHENTIK_POSTGRESQL__NAME=authentikdb
AUTHENTIK_POSTGRESQL__USER=authentikuser
AUTHENTIK_POSTGRESQL__PASSWORD=${DBPASSP}
AUTHENTIK_LISTEN__HTTP=127.0.0.1:${PORT}
AUTHENTIK_LISTEN__HTTPS=127.0.0.1:8190
AUTHENTIK_LISTEN__METRICS=127.0.0.1:8191
AUTHENTIK_LISTEN__DEBUG=127.0.0.1:8192
AUTHENTIK_LISTEN__DEBUG_PY=127.0.0.1:8193
AUTHENTIK_BLUEPRINTS_DIR=/usr/local/modules/authentik/blueprints
AUTHENTIK_CERT_DISCOVERY_DIR=${D}/certs
AUTHENTIK_STORAGE__FILE__PATH=${D}/data
AUTHENTIK_WEB__WORKERS=1
AUTHENTIK_WORKER__PROCESSES=1
AUTHENTIK_ERROR_REPORTING__ENABLED=false
AUTHENTIK_DISABLE_UPDATE_CHECK=true
AUTHENTIK_DISABLE_STARTUP_ANALYTICS=true
AUTHENTIK_EMAIL__HOST=127.0.0.1
AUTHENTIK_EMAIL__PORT=25
AUTHENTIK_EMAIL__FROM=authentik@${PRIMARY}
AUTHENTIK_EMAIL__TEMPLATE_DIR=${D}/templates
AUTHENTIK_BOOTSTRAP_PASSWORD=${PASSWD}
AUTHENTIK_BOOTSTRAP_EMAIL=${EMAIL}
EOF
chmod 600 $D/env
chown -R admin:admin $D
systemctl start authentik.service
systemctl enable authentik.service
# The first start applies all the migrations and the blueprints (several minutes on a Pi), akadmin exists after that
for I in $(seq 300); do
	[ "$(curl -s -m 5 -o /dev/null -w "%{http_code}" http://127.0.0.1:8189/-/health/ready/)" = "200" ] && break
	sleep 3
done

echo "{\"username\":\"akadmin\", \"email\":\"${EMAIL}\", \"password\":\"${PASSWD}\", \"dbname\":\"authentikdb\", \"dbuser\":\"authentikuser\", \"dbpass\":\"${DBPASSP}\"}" > /disk/admin/modules/_config_/authentik.json
chown admin:admin /disk/admin/modules/_config_/authentik.json

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
