#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset joplin##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
PRIMARY="${CLOUDNAME}.maxi.cloud"
EMAIL="admin@${PRIMARY}"
PASSWD=$(pwgen -s 16 1)
D=/disk/admin/modules/joplin
PORT=8176

systemctl stop joplin.service
rm -rf $D
mkdir -p $D/logs $D/temp
cat > $D/env << EOF
NODE_ENV=production
APP_PORT=${PORT}
APP_BASE_URL=https://joplin.${PRIMARY}
DB_CLIENT=sqlite3
SQLITE_DATABASE=$D/db.sqlite
EOF
chmod 600 $D/env
chown -R admin:admin $D
systemctl start joplin.service
systemctl enable joplin.service

# The database starts with admin@localhost / admin: log in with it, then set the email and password of the admin
# (the server answers 404 "Invalid origin" unless the host is the one of APP_BASE_URL)
H="joplin.${PRIMARY}"
for I in $(seq 120); do
	SESSION=$(curl -s -m 5 -H "Host: ${H}" -H "X-Forwarded-Proto: https" -H "Content-Type: application/json" http://127.0.0.1:${PORT}/api/sessions -d '{"email":"admin@localhost","password":"admin"}')
	echo "$SESSION" | jq -e .id > /dev/null 2>&1 && break
	sleep 2
done
SID=$(echo "$SESSION" | jq -r .id)
UID_=$(echo "$SESSION" | jq -r .user_id)
curl -s -X PATCH -H "Host: ${H}" -H "X-Forwarded-Proto: https" -H "Content-Type: application/json" -H "X-API-AUTH: ${SID}" http://127.0.0.1:${PORT}/api/users/${UID_} -d "{\"email\":\"${EMAIL}\",\"password\":\"${PASSWD}\",\"full_name\":\"Admin\"}"
if ! curl -s -H "Host: ${H}" -H "X-Forwarded-Proto: https" -H "Content-Type: application/json" http://127.0.0.1:${PORT}/api/sessions -d "{\"email\":\"${EMAIL}\",\"password\":\"${PASSWD}\"}" | jq -e .id > /dev/null; then
	echo "joplin: the admin credentials couldn't be set"
fi

echo "{\"email\":\"${EMAIL}\", \"password\":\"${PASSWD}\"}" > /disk/admin/modules/_config_/joplin.json
chown admin:admin /disk/admin/modules/_config_/joplin.json

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
