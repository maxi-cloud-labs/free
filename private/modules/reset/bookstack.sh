#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset bookstack##################"
DATE=$(date +%s)
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
EMAIL="admin@${CLOUDNAME}.maxi.cloud"
DBPASSM=$(pwgen -s -B -c -y -n -r "\"\!\'\`\$@~#%^&*()+={[}]|:;<>?/" 12 1)
PASSWD=$(pwgen -s -B -c -y -n -r "\"\!\'\`\$@~#%^&*()+={[}]|:;<>?/" 12 1)

mysql --defaults-file=/disk/admin/modules/mysql/conf.txt << EOF
DROP DATABASE IF EXISTS bookstackDB;
CREATE DATABASE bookstackDB;
DROP USER IF EXISTS 'bookstackUser'@'localhost';
CREATE USER 'bookstackUser'@'localhost' IDENTIFIED BY '${DBPASSM}';
GRANT ALL PRIVILEGES ON bookstackDB.* TO 'bookstackUser'@'localhost';
FLUSH PRIVILEGES;
EOF

rm -rf /disk/admin/modules/bookstack
mkdir /disk/admin/modules/bookstack
cp -a /usr/local/modules/bookstack/storage.bak /disk/admin/modules/bookstack/storage
cp -a /usr/local/modules/bookstack/public/uploads.bak /disk/admin/modules/bookstack/uploads
cp -a /usr/local/modules/bookstack/bootstrap/cache.bak /disk/admin/modules/bookstack/bootstrapcache

dbname="bookstackDB"
dbuser="bookstackUser"
cat > /disk/admin/modules/bookstack/env << EOF
APP_KEY=
APP_URL=https://bookstack.${CLOUDNAME}.maxi.cloud
DB_HOST=localhost
DB_DATABASE=${dbname}
DB_USERNAME=${dbuser}
DB_PASSWORD="${DBPASSM}"
MAIL_DRIVER=log
EOF
chown -R www-data:admin /disk/admin/modules/bookstack
chmod 640 /disk/admin/modules/bookstack/env

cd /usr/local/modules/bookstack
KEY=$(sudo -u www-data php artisan key:generate --show)
sed -i -e "s|^APP_KEY=.*|APP_KEY=${KEY}|" /disk/admin/modules/bookstack/env
sudo -u www-data php artisan migrate --force > /tmp/reset-bookstack-${DATE}.log 2>&1
# The migrations create admin@admin.com / password: it becomes our admin
HASH=$(php -r 'echo password_hash($argv[1], PASSWORD_BCRYPT);' "${PASSWD}")
mysql --defaults-file=/disk/admin/modules/mysql/conf.txt -e "UPDATE ${dbname}.users SET email='${EMAIL}', name='${CLOUDNAME}', password='${HASH}' WHERE email='admin@admin.com';"

echo "{\"email\":\"${EMAIL}\", \"username\":\"${CLOUDNAME}\", \"password\":\"${PASSWD}\", \"dbname\":\"${dbname}\", \"dbuser\":\"${dbuser}\", \"dbpass\":\"${DBPASSM}\"}" > /disk/admin/modules/_config_/bookstack.json
chown admin:admin /disk/admin/modules/_config_/bookstack.json

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
