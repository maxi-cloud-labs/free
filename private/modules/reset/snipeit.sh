#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset snipeit##################"
DATE=$(date +%s)
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
EMAIL="admin@${CLOUDNAME}.maxi.cloud"
DBPASSM=$(pwgen -s -B -c -y -n -r "\"\!\'\`\$@~#%^&*()+={[}]|:;<>?/" 12 1)
PASSWD=$(pwgen -s -B -c -y -n -r "\"\!\'\`\$@~#%^&*()+={[}]|:;<>?/" 12 1)

mysql --defaults-file=/disk/admin/modules/mysql/conf.txt << EOF
DROP DATABASE IF EXISTS snipeitDB;
CREATE DATABASE snipeitDB;
DROP USER IF EXISTS 'snipeitUser'@'localhost';
CREATE USER 'snipeitUser'@'localhost' IDENTIFIED BY '${DBPASSM}';
GRANT ALL PRIVILEGES ON snipeitDB.* TO 'snipeitUser'@'localhost';
FLUSH PRIVILEGES;
EOF

rm -rf /disk/admin/modules/snipeit
mkdir /disk/admin/modules/snipeit
cp -a /usr/local/modules/snipeit/storage.bak /disk/admin/modules/snipeit/storage
cp -a /usr/local/modules/snipeit/public/uploads.bak /disk/admin/modules/snipeit/uploads
cp -a /usr/local/modules/snipeit/bootstrap/cache.bak /disk/admin/modules/snipeit/bootstrapcache

dbname="snipeitDB"
dbuser="snipeitUser"
cat > /disk/admin/modules/snipeit/env << EOF
APP_ENV=production
APP_DEBUG=false
APP_KEY=
APP_URL=https://snipeit.${CLOUDNAME}.maxi.cloud
APP_TIMEZONE=UTC
APP_LOCALE=en-US
APP_TRUSTED_PROXIES=127.0.0.1
DB_CONNECTION=mysql
DB_HOST=localhost
DB_PORT=3306
DB_DATABASE=${dbname}
DB_USERNAME=${dbuser}
DB_PASSWORD="${DBPASSM}"
MAIL_MAILER=log
EOF
chown -R www-data:admin /disk/admin/modules/snipeit
chmod 640 /disk/admin/modules/snipeit/env

cd /usr/local/modules/snipeit
KEY=$(sudo -u www-data php artisan key:generate --show)
sed -i -e "s|^APP_KEY=.*|APP_KEY=${KEY}|" /disk/admin/modules/snipeit/env
sudo -u www-data php artisan migrate --force > /tmp/reset-snipeit-${DATE}.log 2>&1
sudo -u www-data php artisan snipeit:create-admin --first_name="${CLOUDNAME}" --last_name=Admin --email="${EMAIL}" --username="${CLOUDNAME}" --password="${PASSWD}" >> /tmp/reset-snipeit-${DATE}.log 2>&1

# The settings of the last step of the setup wizard (SetupController::postSaveFirstAdmin): without them, /setup
mysql --defaults-file=/disk/admin/modules/mysql/conf.txt ${dbname} << EOF
INSERT INTO settings (site_name, alert_email, alerts_enabled, pwd_secure_min, brand, link_light_color, link_dark_color, nav_link_color,
	locale, default_currency, created_by, email_domain, email_format, next_auto_tag_base, auto_increment_assets, zerofill_count,
	full_multiple_companies_support, created_at, updated_at)
	VALUES ('Snipe-IT of ${CLOUDNAME}', '${EMAIL}', 1, 10, 1, '#296282', '#296282', '#FFFFFF', 'en-US', 'USD', 1, '${CLOUDNAME}.maxi.cloud',
	'filastname', 1, 0, 0, 0, NOW(), NOW());
EOF
echo "{\"email\":\"${EMAIL}\", \"username\":\"${CLOUDNAME}\", \"password\":\"${PASSWD}\", \"dbname\":\"${dbname}\", \"dbuser\":\"${dbuser}\", \"dbpass\":\"${DBPASSM}\"}" > /disk/admin/modules/_config_/snipeit.json
chown admin:admin /disk/admin/modules/_config_/snipeit.json

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
