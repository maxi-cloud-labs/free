#!/bin/sh

if [ "$(id -u)" = "0" ]; then
	echo "You should not be root"
	exit 0
fi

echo "#Reset twofauth##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
EMAIL="admin@${CLOUDNAME}.maxi.cloud"
PRIMARY="$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json).maxi.cloud"
PASSWD=$(pwgen -s -B -c -y -n -r "\"\!\'\`\$@~#%^&*()+={[}]|:;<>?/" 12 1)
KEY=$(head -c 32 /dev/urandom | base64 | tr -d '\n')
rm -rf /disk/admin/modules/twofauth
mkdir -p /disk/admin/modules/twofauth
sqlite3 /disk/admin/modules/twofauth/database.sqlite ""
cp /usr/local/modules/twofauth/env /disk/admin/modules/twofauth/env
sed -i -e "s/^SITE_OWNER=.*/SITE_OWNER=${EMAIL}/" /disk/admin/modules/twofauth/env
sed -i -e "s@^APP_URL=.*@APP_URL=https://2fa.${PRIMARY}@" /disk/admin/modules/twofauth/env
sed -i -e "s@^APP_KEY=.*@APP_KEY=base64:${KEY}@" /disk/admin/modules/twofauth/env
sed -i -e 's@^DB_DATABASE=.*@DB_DATABASE=/disk/admin/modules/twofauth/database.sqlite@' /disk/admin/modules/twofauth/env
cd /usr/local/modules/twofauth
php artisan 2fauth:install --no-interaction
# Keys of this device (the ones of the image are shared by every device)
php artisan passport:keys --force --no-interaction
echo "\App\Models\User::create(['name' => '${CLOUDNAME}', 'email' => '${EMAIL}', 'password' => Hash::make('${PASSWD}')]);" | php artisan tinker
chown -R admin:www-data /disk/admin/modules/twofauth
chmod 775 /disk/admin/modules/twofauth
chmod 664 /disk/admin/modules/twofauth/database.sqlite
chmod -R 775 /usr/local/modules/twofauth/storage
# Passport refuses keys readable beyond owner and group ("OAuth key permissions are invalid"): 660, www-data by the group
chmod 660 /usr/local/modules/twofauth/storage/oauth-private.key /usr/local/modules/twofauth/storage/oauth-public.key
rm -rf /usr/local/modules/twofauth/storage/framework/cache/data/*
echo "{\"email\":\"${EMAIL}\", \"password\":\"${PASSWD}\"}" > /disk/admin/modules/_config_/twofauth.json

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
