#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset fireflyiii##################"
DATE=$(date +%s)
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
EMAIL="admin@${CLOUDNAME}.maxi.cloud"
KEY=$(tr -dc 'a-zA-Z0-9' < /dev/urandom | head -c 32)

rm -rf /disk/admin/modules/fireflyiii
mkdir /disk/admin/modules/fireflyiii
cp -a /usr/local/modules/fireflyiii/storage.bak /disk/admin/modules/fireflyiii/storage
cp -a /usr/local/modules/fireflyiii/bootstrap/cache.bak /disk/admin/modules/fireflyiii/bootstrapcache
mkdir -p /disk/admin/modules/fireflyiii/storage/database
touch /disk/admin/modules/fireflyiii/storage/database/database.sqlite
# The first user who registers is the owner (registration is then closed by Firefly III)
cat > /disk/admin/modules/fireflyiii/env << EOF
APP_ENV=production
APP_DEBUG=false
SITE_OWNER=${EMAIL}
APP_KEY=${KEY}
DEFAULT_LANGUAGE=en_US
TZ=UTC
TRUSTED_PROXIES=**
LOG_CHANNEL=daily
APP_LOG_LEVEL=notice
DB_CONNECTION=sqlite
DB_DATABASE=/disk/admin/modules/fireflyiii/storage/database/database.sqlite
CACHE_DRIVER=file
SESSION_DRIVER=file
MAIL_MAILER=log
APP_URL=https://fireflyiii.${CLOUDNAME}.maxi.cloud
EOF
chown -R www-data:admin /disk/admin/modules/fireflyiii
chmod 640 /disk/admin/modules/fireflyiii/env

cd /usr/local/modules/fireflyiii
sudo -u www-data php artisan migrate --seed --force > /tmp/reset-fireflyiii-${DATE}.log 2>&1
sudo -u www-data php artisan firefly-iii:upgrade-database >> /tmp/reset-fireflyiii-${DATE}.log 2>&1
sudo -u www-data php artisan firefly-iii:laravel-passport-keys >> /tmp/reset-fireflyiii-${DATE}.log 2>&1

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
