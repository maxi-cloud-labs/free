#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset metabase##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
DBPASSM=$(pwgen -s -B -c -y -n -r "\"\!\'\`\$@~#%^&*()+={[}]|:;<>?/" 12 1)

systemctl stop metabase.service
mysql --defaults-file=/disk/admin/modules/mysql/conf.txt << EOF
DROP DATABASE IF EXISTS metabaseDB;
CREATE DATABASE metabaseDB CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
DROP USER IF EXISTS 'metabaseUser'@'localhost';
CREATE USER 'metabaseUser'@'localhost' IDENTIFIED BY '${DBPASSM}';
GRANT ALL PRIVILEGES ON metabaseDB.* TO 'metabaseUser'@'localhost';
FLUSH PRIVILEGES;
EOF

rm -rf /disk/admin/modules/metabase
mkdir -p /disk/admin/modules/metabase/plugins
cat > /disk/admin/modules/metabase/env << EOF
MB_JETTY_HOST=127.0.0.1
MB_JETTY_PORT=8151
MB_DB_TYPE=mysql
MB_DB_CONNECTION_URI=mysql://localhost:3306/metabaseDB?user=metabaseUser&password=${DBPASSM}&allowPublicKeyRetrieval=true
MB_PLUGINS_DIR=/disk/admin/modules/metabase/plugins
MB_SITE_URL=https://metabase.${CLOUDNAME}.maxi.cloud
MB_ANON_TRACKING_ENABLED=false
MB_CHECK_FOR_UPDATES=false
EOF
chmod 600 /disk/admin/modules/metabase/env
chown -R admin:admin /disk/admin/modules/metabase
systemctl start metabase.service
systemctl enable metabase.service

# The setup wizard: the setup token of the session properties, then the admin and the site name
EMAIL="admin@${CLOUDNAME}.maxi.cloud"
PASSWD="$(pwgen -s 16 1)"
# The initialization takes about 10 minutes on the Pi 5: the health first (up to 15 minutes), then the token (the setup
# answers 503 before the end of the initialization, even with the token), the setup retried
for I in $(seq 180); do
	curl -s -m 5 http://127.0.0.1:8151/api/health | grep -q '"ok"' && break
	sleep 5
done
TOKEN=""
for I in $(seq 30); do
	TOKEN=$(curl -s -m 5 http://127.0.0.1:8151/api/session/properties | jq -r '."setup-token" // empty' 2>/dev/null)
	[ -n "$TOKEN" ] && break
	sleep 2
done
for I in $(seq 30); do
	C=$(jq -n --arg t "$TOKEN" --arg e "$EMAIL" --arg p "$PASSWD" --arg n "$CLOUDNAME" \
		'{token:$t, user:{email:$e, password:$p, password_confirm:$p, first_name:"Admin", last_name:$n, site_name:$n}, prefs:{site_name:$n, site_locale:"en", allow_tracking:false}}' | \
		curl -s -o /tmp/reset-metabase-setup.json -w "%{http_code}" -H "Content-Type: application/json" -d @- http://127.0.0.1:8151/api/setup)
	[ "$C" = 200 ] && break
	sleep 5
done
[ "$C" = 200 ] || echo "metabase: setup failed ($C): $(head -c 300 /tmp/reset-metabase-setup.json)"
rm -f /tmp/reset-metabase-setup.json

echo "{\"email\":\"${EMAIL}\", \"password\":\"${PASSWD}\", \"dbname\":\"metabaseDB\", \"dbuser\":\"metabaseUser\", \"dbpass\":\"${DBPASSM}\"}" > /disk/admin/modules/_config_/metabase.json
chown admin:admin /disk/admin/modules/_config_/metabase.json

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
