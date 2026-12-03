#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset shafi##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
PRIMARY="${CLOUDNAME}.maxi.cloud"
DBPASSM=$(pwgen -s -B -c -y -n -r "\"\!\'\`\$@~#%^&*()+={[}]|:;<>?/" 12 1)
PASSWD=$(pwgen -s -B -c -y -n -r "\"\!\'\`\$@~#%^&*()+={[}]|:;<>?/" 12 1)
SECRET=$(pwgen -s 32 1)

mysql --defaults-file=/disk/admin/modules/mysql/conf.txt << EOF
DROP DATABASE IF EXISTS shafiDB;
CREATE DATABASE shafiDB;
DROP USER IF EXISTS 'shafiUser'@'localhost';
CREATE USER 'shafiUser'@'localhost' IDENTIFIED BY '${DBPASSM}';
GRANT ALL PRIVILEGES ON shafiDB.* TO 'shafiUser'@'localhost';
FLUSH PRIVILEGES;
EOF

rm -rf /disk/admin/modules/shafi
mkdir -p /disk/admin/modules/shafi/uploads
# What install/install.php writes, plus a storage secret (defaultconfig.php has a fixed one)
cat > /disk/admin/modules/shafi/config.php << EOF
<?php
\$db_servername='localhost';
\$db_database='shafiDB';
\$db_username='shafiUser';
\$db_password='${DBPASSM}';
define('__STORAGE_BASE_FOLDER', '/disk/admin/modules/shafi/uploads');
define('__STORAGE_FILESYSTEM_SECRET', '${SECRET}');
define('__SERVER_NAME', 'https://shafi.${PRIMARY}');
define('__ROOT_URL', '/');
define('__ANONYMOUS_UPLOAD', false);
EOF
chown -R admin:admin /disk/admin/modules/shafi

# The tables and the first (admin) user, as bin/startindocker of the project
cd /usr/local/modules/shafi
SHAFI_PASS="$PASSWD" su -s /bin/sh admin -c "php" << 'EOF'
<?php
define('__SHAFI_FOLDER', '/usr/local/modules/shafi/');
define('__SHAFI_INC', __SHAFI_FOLDER . 'inc/');
define('__SHAFI_CONF_FOLDER', __SHAFI_FOLDER . 'config/');
require_once(__SHAFI_INC . 'i18n.php');
require_once(__SHAFI_FOLDER . 'defaultconfig.php');
require_once(__SHAFI_INC . 'dbcreation.php');
if (!create_db() || !create_first_user('admin', getenv('SHAFI_PASS')))
	echo "shafi: database creation failed\n";
EOF

echo "{\"username\":\"admin\", \"password\":\"${PASSWD}\", \"dbname\":\"shafiDB\", \"dbuser\":\"shafiUser\", \"dbpass\":\"${DBPASSM}\"}" > /disk/admin/modules/_config_/shafi.json
chown admin:admin /disk/admin/modules/_config_/shafi.json

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
