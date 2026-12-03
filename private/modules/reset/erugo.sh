#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset erugo##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
PRIMARY="${CLOUDNAME}.maxi.cloud"
EMAIL="admin@${PRIMARY}"
PASSWD=$(pwgen -s 16 1)
D=/disk/admin/modules/erugo
SERVICES="erugo erugoqueue erugoscheduler erugotusd"

for SV in $SERVICES; do
	systemctl stop $SV.service
done
rm -rf $D
mkdir -p $D
# What docker/alpine/start-container does at the first start: storage skeleton, app key, jwt secret, sqlite, migrations and seeds
cp -a /usr/local/modules/erugo/storage_skell $D/storage
mkdir -p $D/storage/app/uploads $D/storage/app/private $D/storage/app/backgrounds/cache/thumbs $D/storage/app/public/images $D/storage/logs $D/storage/framework/cache $D/storage/framework/sessions $D/storage/framework/views
touch $D/storage/app/private/database.sqlite
cat > $D/env << EOF
APP_NAME=Erugo
APP_ENV=production
APP_DEBUG=false
APP_URL=https://erugo.${PRIMARY}
ASSET_URL=/
APP_KEY=base64:$(head -c 32 /dev/urandom | base64)
JWT_SECRET=$(head -c 32 /dev/urandom | base64)
JWT_ALGO=HS256
DB_CONNECTION=sqlite
DB_DATABASE=$D/storage/app/private/database.sqlite
LOG_CHANNEL=single
QUEUE_CONNECTION=database
MAIL_MAILER=smtp
MAIL_HOST=localhost
MAIL_PORT=25
MAIL_FROM_ADDRESS=erugo@${PRIMARY}
EOF
chmod 600 $D/env
chown -R admin:admin $D
cd /usr/local/modules/erugo
su -s /bin/sh admin -c "php artisan migrate --force && php artisan db:seed --force && php artisan config:clear && php artisan view:clear"

for SV in $SERVICES; do
	systemctl start $SV.service
	systemctl enable $SV.service
done

# The first user (api/setup, only while there is no user) is the admin
for I in $(seq 60); do
	curl -s -o /dev/null http://127.0.0.1:8181/api/health && break
	sleep 1
done
curl -s -H "Content-Type: application/json" -H "Accept: application/json" http://127.0.0.1:8181/api/setup -d "{\"name\":\"Admin\",\"email\":\"${EMAIL}\",\"password\":\"${PASSWD}\",\"password_confirmation\":\"${PASSWD}\"}"
echo

echo "{\"email\":\"${EMAIL}\", \"password\":\"${PASSWD}\"}" > /disk/admin/modules/_config_/erugo.json
chown admin:admin /disk/admin/modules/_config_/erugo.json

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
