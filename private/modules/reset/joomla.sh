#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset joomla##################"
DATE=$(date +%s)
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
EMAIL="admin@${CLOUDNAME}.maxi.cloud"
DBPASSM=$(pwgen -s -B -c -y -n -r "\"\!\'\`\$@~#%^&*()+={[}]|:;<>?/" 12 1)
PASSWD=$(pwgen -s -B -c -y -n -r "\"\!\'\`\$@~#%^&*()+={[}]|:;<>?/" 16 1)

mysql --defaults-file=/disk/admin/modules/mysql/conf.txt << EOF
DROP DATABASE IF EXISTS joomlaDB;
CREATE DATABASE joomlaDB;
DROP USER IF EXISTS 'joomlaUser'@'localhost';
CREATE USER 'joomlaUser'@'localhost' IDENTIFIED BY '${DBPASSM}';
GRANT ALL PRIVILEGES ON joomlaDB.* TO 'joomlaUser'@'localhost';
FLUSH PRIVILEGES;
EOF

rm -rf /disk/admin/modules/joomla
mkdir -p /disk/admin/modules/joomla
cp -a /usr/local/modules/joomla/images.bak /disk/admin/modules/joomla/images
for D in tmp cache admincache adminlogs; do
	mkdir /disk/admin/modules/joomla/$D
done

dbname="joomlaDB"
dbuser="joomlaUser"
# The installer deletes installation/ when it's done
cd /usr/local/modules/joomla
rm -rf installation
cp -a installation.bak installation
php installation/joomla.php install -n --site-name="Joomla of ${CLOUDNAME}" --admin-user="${CLOUDNAME}" --admin-username="${CLOUDNAME}" --admin-password="${PASSWD}" --admin-email="${EMAIL}" --db-type=mysqli --db-host=localhost --db-user="${dbuser}" --db-pass="${DBPASSM}" --db-name="${dbname}" --db-prefix=jos_ --db-encryption=0 > /tmp/reset-joomla-${DATE}.log 2>&1
rm -rf installation

echo "{\"email\":\"${EMAIL}\", \"username\":\"${CLOUDNAME}\", \"password\":\"${PASSWD}\", \"dbname\":\"${dbname}\", \"dbuser\":\"${dbuser}\", \"dbpass\":\"${DBPASSM}\"}" > /disk/admin/modules/_config_/joomla.json
chown admin:admin /disk/admin/modules/_config_/joomla.json

chown -R www-data:admin /disk/admin/modules/joomla
chmod 640 /disk/admin/modules/joomla/configuration.php

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
