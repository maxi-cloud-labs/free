#!/bin/sh

if [ "$(id -u)" = "0" ]; then
	echo "You should not be root"
	exit 0
fi

echo "#Reset phplist##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
PRIMARY="${CLOUDNAME}.maxi.cloud"
EMAIL="admin@${PRIMARY}"
PASSWD=$(pwgen -s 14 1)
DBPASS=$(pwgen -s 16 1)
D=/disk/admin/modules/phplist
L=/usr/local/modules/phplist/public_html/lists

mysql --defaults-file=/disk/admin/modules/mysql/conf.txt << EOF
DROP DATABASE IF EXISTS phplistdb;
CREATE DATABASE phplistdb CHARACTER SET utf8mb4;
DROP USER IF EXISTS 'phplistuser'@'localhost';
CREATE USER 'phplistuser'@'localhost' IDENTIFIED BY '${DBPASS}';
GRANT ALL PRIVILEGES ON phplistdb.* TO 'phplistuser'@'localhost';
FLUSH PRIVILEGES;
EOF

# The config of the image is read-only: a copy on /disk, given to phpList by Apache (SetEnv ConfigFile of the json)
# and by the command line (-c). Mails by the local postfix; the queue is processed from the browser (no cron)
rm -rf $D
mkdir -p $D
sed -e "s|^\$database_name = .*|\$database_name = 'phplistdb';|" \
	-e "s|^\$database_user = .*|\$database_user = 'phplistuser';|" \
	-e "s|^\$database_password = .*|\$database_password = '${DBPASS}';|" \
	-e "s|^define('PHPMAILERHOST'.*|define('PHPMAILERHOST', '127.0.0.1');|" \
	-e "s|^define('PHPMAILERPORT'.*|define('PHPMAILERPORT', 25);|" \
	-e "s|^define('MANUALLY_PROCESS_QUEUE'.*|define('MANUALLY_PROCESS_QUEUE', 1);|" \
	$L/config/config.php > $D/config.php
cat >> $D/config.php << 'EOF'
// The reset (user admin) initialises the database on the command line
$commandline_users = ['admin'];
EOF
chgrp www-data $D/config.php
chmod 640 $D/config.php

# Tables, admin and settings: the initialise page of the installer, on the command line (environment of its Docker image).
# Its email check has a short list of domains without .cloud (the full list is loaded by the first admin page): no check for it
cp $D/config.php $D/config-init.php
echo "define('EMAIL_ADDRESS_VALIDATION_LEVEL', 0);" >> $D/config-init.php
cd $L/admin
USER=admin ADMIN_NAME=admin ADMIN_EMAIL="$EMAIL" ADMIN_PASSWORD="$PASSWD" ORGANISATION_NAME="$CLOUDNAME" \
	php index.php -c $D/config-init.php -p initialise > $D/initialise.log 2>&1
rm -f $D/config-init.php
mysql --defaults-file=/disk/admin/modules/mysql/conf.txt -N -e "SELECT COUNT(*) FROM phplistdb.phplist_admin WHERE loginname='admin'" | grep -q "^1$" \
	|| echo "phplist: initialise failed, see $D/initialise.log"

echo "{\"username\":\"admin\", \"email\":\"${EMAIL}\", \"password\":\"${PASSWD}\", \"dbname\":\"phplistdb\", \"dbuser\":\"phplistuser\", \"dbpass\":\"${DBPASS}\"}" > /disk/admin/modules/_config_/phplist.json

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
