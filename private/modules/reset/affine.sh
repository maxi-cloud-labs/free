#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset affine##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
PRIMARY="${CLOUDNAME}.maxi.cloud"
EMAIL="admin@${PRIMARY}"
PASSWD=$(pwgen -s 16 1)
DBPASSP=$(pwgen -s 16 1)
D=/disk/admin/modules/affine
PORT=8201

systemctl stop affine.service
# The password of postgres (md5 for local connections once the postgresql module is set up)
export PGPASSWORD=$(jq -r ".password // empty" /disk/admin/modules/_config_/postgresql.json 2> /dev/null)
su postgres -c "psql" << EOF
DROP DATABASE IF EXISTS affinedb;
DROP USER IF EXISTS affineuser;
CREATE USER affineuser WITH ENCRYPTED PASSWORD '${DBPASSP}';
CREATE DATABASE affinedb OWNER affineuser;
\c affinedb
CREATE EXTENSION IF NOT EXISTS vector;
\q
EOF

rm -rf $D
mkdir -p $D/.affine/storage $D/.affine/config $D/src
cat > $D/env << EOF
DATABASE_URL=postgresql://affineuser:${DBPASSP}@127.0.0.1:5432/affinedb
REDIS_SERVER_HOST=127.0.0.1
REDIS_SERVER_PORT=6379
REDIS_SERVER_DATABASE=5
AFFINE_SERVER_EXTERNAL_URL=https://affine.${PRIMARY}
AFFINE_SERVER_HTTPS=true
AFFINE_SERVER_HOST=affine.${PRIMARY}
AFFINE_INDEXER_ENABLED=false
MAILER_HOST=127.0.0.1
MAILER_PORT=25
MAILER_SENDER=affine@${PRIMARY}
MAILER_IGNORE_TLS=true
EOF
chmod 600 $D/env
chown -R admin:admin $D

# As scripts/self-host-predeploy.js of the migration job, without yarn: the private key (sec1 pem), prisma migrations,
# data migrations (yarn cli run), then the first admin as the /admin/setup page does
openssl ecparam -name prime256v1 -genkey -noout -out $D/.affine/config/private.key
chown -R admin:admin $D
cd /usr/local/modules/affine
su -s /bin/sh admin -c "set -a; . $D/env; set +a; export HOME=$D NODE_ENV=production; node node_modules/prisma/build/index.js migrate deploy && SERVER_FLAVOR=script node ./dist/main.js run" > $D/migrate.log 2>&1 || echo "affine: migrations failed, see $D/migrate.log"
systemctl start affine.service
systemctl enable affine.service
for I in $(seq 120); do
	curl -s -m 5 -o /dev/null http://127.0.0.1:${PORT}/info && break
	sleep 2
done
jq -n --arg e "$EMAIL" --arg p "$PASSWD" '{name:"Admin", email:$e, password:$p}' | \
	curl -s -o /dev/null -w "create-admin-user %{http_code}\n" -H "Content-Type: application/json" -d @- http://127.0.0.1:${PORT}/api/setup/create-admin-user

echo "{\"email\":\"${EMAIL}\", \"password\":\"${PASSWD}\", \"dbname\":\"affinedb\", \"dbuser\":\"affineuser\", \"dbpass\":\"${DBPASSP}\"}" > /disk/admin/modules/_config_/affine.json
chown admin:admin /disk/admin/modules/_config_/affine.json

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
