#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset flarum##################"
DATE=$(date +%s)
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
EMAIL="admin@${CLOUDNAME}.maxi.cloud"
DBPASSM=$(pwgen -s -B -c -y -n -r "\"\!\'\`\$@~#%^&*()+={[}]|:;<>?/" 12 1)
PASSWD=$(pwgen -s -B -c -y -n -r "\"\!\'\`\$@~#%^&*()+={[}]|:;<>?/" 12 1)

mysql --defaults-file=/disk/admin/modules/mysql/conf.txt << EOF
DROP DATABASE IF EXISTS flarumDB;
CREATE DATABASE flarumDB;
DROP USER IF EXISTS 'flarumUser'@'localhost';
CREATE USER 'flarumUser'@'localhost' IDENTIFIED BY '${DBPASSM}';
GRANT ALL PRIVILEGES ON flarumDB.* TO 'flarumUser'@'localhost';
FLUSH PRIVILEGES;
EOF

rm -rf /disk/admin/modules/flarum
mkdir -p /disk/admin/modules/flarum
cp -a /usr/local/modules/flarum/storage.bak /disk/admin/modules/flarum/storage
cp -a /usr/local/modules/flarum/public/assets.bak /disk/admin/modules/flarum/assets

dbname="flarumDB"
dbuser="flarumUser"
CONF=$(mktemp)
cat > "$CONF" << EOF
debug: false
baseUrl: "http://localhost"
databaseConfiguration:
  driver: mysql
  host: localhost
  port: 3306
  database: ${dbname}
  username: ${dbuser}
  password: "${DBPASSM}"
  prefix: ""
adminUser:
  username: ${CLOUDNAME}
  password: "${PASSWD}"
  email: ${EMAIL}
settings:
  forum_title: "Forum of ${CLOUDNAME}"
EOF
cd /usr/local/modules/flarum
php flarum install --file="$CONF" > /tmp/reset-flarum-${DATE}.log 2>&1
rm -f "$CONF"
# Serve the forum on any host (local port, subdomain, alias): build the url from the request
sed -i -e "s@'url' => '[^']*'@'url' => (isset(\$_SERVER['HTTP_HOST']) ? ((isset(\$_SERVER['HTTP_X_FORWARDED_PROTO']) ? \$_SERVER['HTTP_X_FORWARDED_PROTO'] : (empty(\$_SERVER['HTTPS']) ? 'http' : 'https')) . '://' . \$_SERVER['HTTP_HOST']) : 'http://localhost')@" /disk/admin/modules/flarum/config.php

echo "{\"email\":\"${EMAIL}\", \"username\":\"${CLOUDNAME}\", \"password\":\"${PASSWD}\", \"dbname\":\"${dbname}\", \"dbuser\":\"${dbuser}\", \"dbpass\":\"${DBPASSM}\"}" > /disk/admin/modules/_config_/flarum.json
chown admin:admin /disk/admin/modules/_config_/flarum.json

chown -R www-data:admin /disk/admin/modules/flarum
chmod 640 /disk/admin/modules/flarum/config.php

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
