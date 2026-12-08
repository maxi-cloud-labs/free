#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset monica##################"
DATE=$(date +%s)
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
EMAIL="admin@${CLOUDNAME}.maxi.cloud"
PASSWD=$(pwgen -s -B -c -y -n -r "\"\!\'\`\$@~#%^&*()+={[}]|:;<>?/" 12 1)
SALT=$(tr -dc 'a-f0-9' < /dev/urandom | head -c 32)
DBPASSM=$(pwgen -s 24 1)

# MySQL: the migrations of Monica 4 fail on SQLite (several dropColumn in one table change)
mysql --defaults-file=/disk/admin/modules/mysql/conf.txt << EOF
DROP DATABASE IF EXISTS monicaDB;
CREATE DATABASE monicaDB CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
DROP USER IF EXISTS 'monicaUser'@'localhost';
CREATE USER 'monicaUser'@'localhost' IDENTIFIED BY '${DBPASSM}';
GRANT ALL PRIVILEGES ON monicaDB.* TO 'monicaUser'@'localhost';
FLUSH PRIVILEGES;
EOF

rm -rf /disk/admin/modules/monica
mkdir /disk/admin/modules/monica
cp -a /usr/local/modules/monica/storage.bak /disk/admin/modules/monica/storage
cp -a /usr/local/modules/monica/bootstrap/cache.bak /disk/admin/modules/monica/bootstrapcache
cat > /disk/admin/modules/monica/env << EOF
APP_ENV=production
APP_DEBUG=false
APP_KEY=
HASH_SALT=${SALT}
HASH_LENGTH=18
APP_URL=https://monica.${CLOUDNAME}.maxi.cloud
APP_TRUSTED_PROXIES=127.0.0.1
DB_CONNECTION=mysql
DB_HOST=localhost
DB_DATABASE=monicaDB
DB_USERNAME=monicaUser
DB_PASSWORD=${DBPASSM}
MAIL_MAILER=log
CACHE_DRIVER=file
SESSION_DRIVER=file
QUEUE_CONNECTION=sync
APP_DISABLE_SIGNUP=true
EOF
chown -R www-data:admin /disk/admin/modules/monica
chmod 640 /disk/admin/modules/monica/env

cd /usr/local/modules/monica
KEY=$(sudo -u www-data php artisan key:generate --show)
sed -i -e "s|^APP_KEY=.*|APP_KEY=${KEY}|" /disk/admin/modules/monica/env
sudo -u www-data php artisan setup:production --force --email="${EMAIL}" --password="${PASSWD}" > /tmp/reset-monica-${DATE}.log 2>&1

echo "{\"email\":\"${EMAIL}\", \"password\":\"${PASSWD}\", \"dbname\":\"monicaDB\", \"dbuser\":\"monicaUser\", \"dbpass\":\"${DBPASSM}\"}" > /disk/admin/modules/_config_/monica.json
chown admin:admin /disk/admin/modules/_config_/monica.json

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
