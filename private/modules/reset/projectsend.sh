#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset projectsend##################"
DATE=$(date +%s)
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
PRIMARY="${CLOUDNAME}.maxi.cloud"
EMAIL="admin@${CLOUDNAME}.maxi.cloud"
DBPASSM=$(pwgen -s -B -c -y -n -r "\"\!\'\`\$@~#%^&*()+={[}]|:;<>?/" 12 1)
PASSWD=$(pwgen -s -B -c -y -n -r "\"\!\'\`\$@~#%^&*()+={[}]|:;<>?/" 12 1)

mysql --defaults-file=/disk/admin/modules/mysql/conf.txt << EOF
DROP DATABASE IF EXISTS projectsendDB;
CREATE DATABASE projectsendDB;
DROP USER IF EXISTS 'projectsendUser'@'localhost';
CREATE USER 'projectsendUser'@'localhost' IDENTIFIED BY '${DBPASSM}';
GRANT ALL PRIVILEGES ON projectsendDB.* TO 'projectsendUser'@'localhost';
FLUSH PRIVILEGES;
EOF

rm -rf /disk/admin/modules/projectsend
mkdir /disk/admin/modules/projectsend
cp -a /usr/local/modules/projectsend/storage.bak /disk/admin/modules/projectsend/storage
cp -a /usr/local/modules/projectsend/bootstrap/cache.bak /disk/admin/modules/projectsend/bootstrapcache

dbname="projectsendDB"
dbuser="projectsendUser"
# Queue is sync so that no worker service is needed
cat > /disk/admin/modules/projectsend/env << EOF
APP_NAME="ProjectSend"
APP_ENV=production
APP_KEY=
APP_DEBUG=false
APP_URL=https://projectsend.${PRIMARY}
APP_TIMEZONE=UTC
PROJECTSEND_EDITION=community
PROJECTSEND_FILE_DELIVERY=php
DB_CONNECTION=mysql
DB_HOST=localhost
DB_PORT=3306
DB_DATABASE=${dbname}
DB_USERNAME=${dbuser}
DB_PASSWORD="${DBPASSM}"
SESSION_DRIVER=database
CACHE_STORE=database
QUEUE_CONNECTION=sync
FILESYSTEM_DISK=local
LOG_CHANNEL=single
EOF
chown -R www-data:admin /disk/admin/modules/projectsend
chmod 640 /disk/admin/modules/projectsend/env

cd /usr/local/modules/projectsend
KEY=$(sudo -u www-data php artisan key:generate --show)
sed -i -e "s|^APP_KEY=.*|APP_KEY=${KEY}|" /disk/admin/modules/projectsend/env
sudo -u www-data php artisan migrate --force > /tmp/reset-projectsend-${DATE}.log 2>&1
sudo -u www-data php artisan projectsend:admin --name="${CLOUDNAME}" --email="${EMAIL}" --password="${PASSWD}" >> /tmp/reset-projectsend-${DATE}.log 2>&1

echo "{\"email\":\"${EMAIL}\", \"username\":\"${CLOUDNAME}\", \"password\":\"${PASSWD}\", \"dbname\":\"${dbname}\", \"dbuser\":\"${dbuser}\", \"dbpass\":\"${DBPASSM}\"}" > /disk/admin/modules/_config_/projectsend.json
chown admin:admin /disk/admin/modules/_config_/projectsend.json

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
