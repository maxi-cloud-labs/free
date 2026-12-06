#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset umami##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
PASSWD=$(pwgen -s -B -c -y -n -r "\"\!\'\`\$@~#%^&*()+={[}]|:;<>?/" 12 1)
DBPASSP=$(pwgen -s -B -c -y -n -r "\"\!\'\`\$@~#%^&*()+={[}]|:;<>?/," 12 1)
SECRET=$(tr -dc 'a-f0-9' < /dev/urandom | head -c 64)

systemctl stop umami.service
# The password of postgres (md5 for local connections once the postgresql module is set up)
export PGPASSWORD=$(jq -r ".password // empty" /disk/admin/modules/_config_/postgresql.json 2> /dev/null)
su postgres -c "psql" << EOF
DROP DATABASE IF EXISTS umamidb;
DROP USER IF EXISTS umamiuser;
CREATE USER umamiuser WITH ENCRYPTED PASSWORD '${DBPASSP}';
CREATE DATABASE umamidb OWNER umamiuser;
\q
EOF

rm -rf /disk/admin/modules/umami
mkdir -p /disk/admin/modules/umami
cat > /disk/admin/modules/umami/env << EOF
DATABASE_URL=postgresql://umamiuser:${DBPASSP}@localhost:5432/umamidb
APP_SECRET=${SECRET}
DISABLE_TELEMETRY=1
EOF
chmod 600 /disk/admin/modules/umami/env
chown -R admin:admin /disk/admin/modules/umami
systemctl start umami.service
systemctl enable umami.service
# The migrations create admin / umami: wait for them, then change the name and the password
for I in $(seq 60); do
	sleep 3
	su postgres -c "psql -tA umamidb -c \"SELECT 1 FROM \\\"user\\\" WHERE username='admin'\"" 2>/dev/null | grep -q 1 && break
done
HASH=$(php -r 'echo password_hash($argv[1], PASSWORD_BCRYPT);' "${PASSWD}")
su postgres -c "psql umamidb" << EOF
UPDATE "user" SET username='${CLOUDNAME}', password='${HASH}' WHERE username='admin';
EOF
echo "{\"username\":\"${CLOUDNAME}\", \"password\":\"${PASSWD}\", \"dbname\":\"umamidb\", \"dbuser\":\"umamiuser\", \"dbpass\":\"${DBPASSP}\"}" > /disk/admin/modules/_config_/umami.json
chown admin:admin /disk/admin/modules/_config_/umami.json

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
