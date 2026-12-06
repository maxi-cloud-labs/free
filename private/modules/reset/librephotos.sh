#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset librephotos##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
PRIMARY="${CLOUDNAME}.maxi.cloud"
EMAIL="admin@${PRIMARY}"
PASSWD=$(pwgen -s 16 1)
D=/disk/admin/modules/librephotos
L=/usr/local/modules/librephotos

systemctl stop librephotos.service librephotosworkers.service
rm -rf $D
# data: SQLite database, thumbnails, ML models (downloaded when chosen in the settings), secret key; photos: the library
mkdir -p $D/data $D/logs $D/photos
# As deploy/docker/backend/entrypoint.sh for the unified image (SERVE_FRONTEND: django serves the frontend, SQLite by default)
cat > $D/env << EOF
DJANGO_SETTINGS_MODULE=librephotos.settings.production_noproxy
SERVE_FRONTEND=1
BASE_DATA=${D}/data
BASE_LOGS=${D}/logs
PHOTOS=${D}/photos
CSRF_TRUSTED_ORIGINS=https://librephotos.${PRIMARY}
NUM_PROXIES=1
WEB_CONCURRENCY=1
EOF
chmod 600 $D/env
chown -R admin:admin $D

RUN="set -a; . $D/env; set +a; cd $L/app; $L/venv/bin/python manage.py"
{
	su -s /bin/sh admin -c "$RUN migrate --noinput" &&
	su -s /bin/sh admin -c "export ADMIN_PASSWORD='${PASSWD}'; $RUN createadmin admin '${EMAIL}'" &&
	su -s /bin/sh admin -c "$RUN shell -c \"from api.models import User; User.objects.filter(username='admin').update(scan_directory='${D}/photos')\""
} > $D/logs/reset.log 2>&1 || echo "librephotos: setup failed, see $D/logs/reset.log"

systemctl reset-failed librephotos.service librephotosworkers.service 2> /dev/null
systemctl start librephotos.service librephotosworkers.service
systemctl enable librephotos.service librephotosworkers.service

echo "{\"username\":\"admin\", \"password\":\"${PASSWD}\", \"photos\":\"${D}/photos\"}" > /disk/admin/modules/_config_/librephotos.json
chown admin:admin /disk/admin/modules/_config_/librephotos.json

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
