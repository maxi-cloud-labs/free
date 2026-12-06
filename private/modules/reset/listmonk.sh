#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset listmonk##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
EMAIL="admin@${CLOUDNAME}.maxi.cloud"
PASSWD=$(pwgen -s -B -c -y -n -r "\"\!\'\`\$@~#%^&*()+={[}]|:;<>?/" 12 1)
DBPASSP=$(pwgen -s -B -c -y -n -r "\"\!\'\`\$@~#%^&*()+={[}]|:;<>?/," 12 1)

systemctl stop listmonk.service
# The password of postgres (md5 for local connections once the postgresql module is set up)
export PGPASSWORD=$(jq -r ".password // empty" /disk/admin/modules/_config_/postgresql.json 2> /dev/null)
su postgres -c "psql" << EOF
DROP DATABASE IF EXISTS listmonkdb;
DROP USER IF EXISTS listmonkuser;
CREATE USER listmonkuser WITH ENCRYPTED PASSWORD '${DBPASSP}';
CREATE DATABASE listmonkdb OWNER listmonkuser;
\q
EOF

rm -rf /disk/admin/modules/listmonk
mkdir -p /disk/admin/modules/listmonk/uploads
cat > /disk/admin/modules/listmonk/config.toml << EOF
[app]
address = "127.0.0.1:8129"

[db]
host = "127.0.0.1"
port = 5432
user = "listmonkuser"
password = "${DBPASSP}"
database = "listmonkdb"
ssl_mode = "disable"
max_open = 10
max_idle = 5
max_lifetime = "300s"
EOF
chmod 600 /disk/admin/modules/listmonk/config.toml
chown -R admin:admin /disk/admin/modules/listmonk
cd /disk/admin/modules/listmonk
su admin -c "LISTMONK_ADMIN_USER='${CLOUDNAME}' LISTMONK_ADMIN_PASSWORD='${PASSWD}' /usr/local/bin/listmonk --config /disk/admin/modules/listmonk/config.toml --install --yes" > /tmp/reset-listmonk-$(date +%s).log 2>&1
echo "{\"email\":\"${EMAIL}\", \"username\":\"${CLOUDNAME}\", \"password\":\"${PASSWD}\", \"dbname\":\"listmonkdb\", \"dbuser\":\"listmonkuser\", \"dbpass\":\"${DBPASSP}\"}" > /disk/admin/modules/_config_/listmonk.json
chown admin:admin /disk/admin/modules/_config_/listmonk.json
systemctl start listmonk.service
systemctl enable listmonk.service

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
