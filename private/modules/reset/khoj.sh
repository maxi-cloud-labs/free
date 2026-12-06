#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset khoj##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
EMAIL="admin@${CLOUDNAME}.maxi.cloud"
PASSWD=$(pwgen -s -B -c -y -n -r "\"\!\'\`\$@~#%^&*()+={[}]|:;<>?/" 12 1)
DBPASSP=$(pwgen -s -B -c -y -n -r "\"\!\'\`\$@~#%^&*()+={[}]|:;<>?/," 12 1)
SECRET=$(tr -dc 'a-f0-9' < /dev/urandom | head -c 64)

systemctl stop khoj.service
# The password of postgres (md5 for local connections once the postgresql module is set up)
export PGPASSWORD=$(jq -r ".password // empty" /disk/admin/modules/_config_/postgresql.json 2> /dev/null)
su postgres -c "psql" << EOF
DROP DATABASE IF EXISTS khojdb;
DROP USER IF EXISTS khojuser;
CREATE USER khojuser WITH ENCRYPTED PASSWORD '${DBPASSP}';
CREATE DATABASE khojdb OWNER khojuser;
\c khojdb
CREATE EXTENSION vector;
\q
EOF

rm -rf /disk/admin/modules/khoj
mkdir -p /disk/admin/modules/khoj/static
# The admin user is created at the first start
cat > /disk/admin/modules/khoj/env << EOF
POSTGRES_HOST=localhost
POSTGRES_PORT=5432
POSTGRES_DB=khojdb
POSTGRES_USER=khojuser
POSTGRES_PASSWORD=${DBPASSP}
KHOJ_DJANGO_SECRET_KEY=${SECRET}
KHOJ_ADMIN_EMAIL=${EMAIL}
KHOJ_ADMIN_PASSWORD=${PASSWD}
KHOJ_DOMAIN=khoj.${CLOUDNAME}.maxi.cloud
KHOJ_TELEMETRY_DISABLE=True
EOF
chmod 600 /disk/admin/modules/khoj/env
echo "{\"email\":\"${EMAIL}\", \"password\":\"${PASSWD}\", \"dbname\":\"khojdb\", \"dbuser\":\"khojuser\", \"dbpass\":\"${DBPASSP}\"}" > /disk/admin/modules/_config_/khoj.json
chown admin:admin /disk/admin/modules/_config_/khoj.json
chown -R admin:admin /disk/admin/modules/khoj
systemctl start khoj.service
systemctl enable khoj.service

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
