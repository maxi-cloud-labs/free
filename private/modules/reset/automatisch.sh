#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset automatisch##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
PRIMARY="${CLOUDNAME}.maxi.cloud"
EMAIL="admin@${PRIMARY}"
PASSWD=$(pwgen -s 16 1)
DBPASSP=$(pwgen -s 16 1)
D=/disk/admin/modules/automatisch
URL="https://automatisch.${PRIMARY}"

systemctl stop automatischworker.service automatisch.service
# The password of postgres (md5 for local connections once the postgresql module is set up)
export PGPASSWORD=$(jq -r ".password // empty" /disk/admin/modules/_config_/postgresql.json 2> /dev/null)
su postgres -c "psql" << EOF
DROP DATABASE IF EXISTS automatischdb;
DROP USER IF EXISTS automatischuser;
CREATE USER automatischuser WITH ENCRYPTED PASSWORD '${DBPASSP}';
CREATE DATABASE automatischdb OWNER automatischuser;
\q
EOF

rm -rf $D
mkdir -p $D/logs
cat > $D/env << EOF
APP_ENV=production
PORT=8177
HOST=automatisch.${PRIMARY}
PROTOCOL=https
API_URL=${URL}
WEB_APP_URL=${URL}
WEBHOOK_URL=${URL}
POSTGRES_HOST=127.0.0.1
POSTGRES_DATABASE=automatischdb
POSTGRES_USERNAME=automatischuser
POSTGRES_PASSWORD=${DBPASSP}
REDIS_HOST=127.0.0.1
ENCRYPTION_KEY=$(pwgen -s 32 1)
WEBHOOK_SECRET_KEY=$(pwgen -s 32 1)
APP_SECRET_KEY=$(pwgen -s 32 1)
TELEMETRY_ENABLED=false
EOF
chmod 600 $D/env
# createUser of bin/database/seed-user.js, with our credentials instead of user@automatisch.io / sample
cat > $D/seed.mjs << 'EOF'
import { createUser } from '/usr/local/modules/automatisch/packages/backend/bin/database/utils.js';
createUser(process.env.SEED_EMAIL, process.env.SEED_PASSWORD);
EOF
chown -R admin:admin $D

# As docker/entrypoint.sh: migrations, then the first (admin) user
cd /usr/local/modules/automatisch/packages/backend
su -s /bin/sh admin -c "set -a; . $D/env; set +a; export PATH=/usr/local/bin:\$PATH; node --loader ./alias-loader.mjs ./node_modules/.bin/knex migrate:latest && SEED_EMAIL='${EMAIL}' SEED_PASSWORD='${PASSWD}' node --loader ./alias-loader.mjs $D/seed.mjs"
rm -f $D/seed.mjs

systemctl start automatisch.service automatischworker.service
systemctl enable automatisch.service automatischworker.service

echo "{\"email\":\"${EMAIL}\", \"password\":\"${PASSWD}\", \"dbname\":\"automatischdb\", \"dbuser\":\"automatischuser\", \"dbpass\":\"${DBPASSP}\"}" > /disk/admin/modules/_config_/automatisch.json
chown admin:admin /disk/admin/modules/_config_/automatisch.json

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
