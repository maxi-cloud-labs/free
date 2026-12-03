#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset paperlessngx##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
EMAIL="admin@${CLOUDNAME}.maxi.cloud"
PASSWD=$(pwgen -s -B -c -y -n -r "\"\!\'\`\$@~#%^&*()+={[}]|:;<>?/" 12 1)
SECRET=$(tr -dc 'a-f0-9' < /dev/urandom | head -c 64)

systemctl stop paperlessngx.service paperlessngx-consumer.service paperlessngx-worker.service
rm -rf /disk/admin/modules/paperlessngx
mkdir -p /disk/admin/modules/paperlessngx/data /disk/admin/modules/paperlessngx/media /disk/admin/modules/paperlessngx/consume
# No PAPERLESS_DBHOST: SQLite in the data dir
cat > /disk/admin/modules/paperlessngx/paperless.conf << EOF
PAPERLESS_REDIS=redis://localhost:6379
PAPERLESS_REDIS_PREFIX=paperlessngx
PAPERLESS_DATA_DIR=/disk/admin/modules/paperlessngx/data
PAPERLESS_MEDIA_ROOT=/disk/admin/modules/paperlessngx/media
PAPERLESS_CONSUMPTION_DIR=/disk/admin/modules/paperlessngx/consume
PAPERLESS_SECRET_KEY=${SECRET}
PAPERLESS_URL=https://paperlessngx.${CLOUDNAME}.maxi.cloud
PAPERLESS_OCR_LANGUAGE=eng
PAPERLESS_TASK_WORKERS=1
PAPERLESS_THREADS_PER_WORKER=1
EOF
chmod 600 /disk/admin/modules/paperlessngx/paperless.conf
chown -R admin:admin /disk/admin/modules/paperlessngx
cd /usr/local/modules/paperlessngx/src
P="PAPERLESS_CONFIGURATION_PATH=/disk/admin/modules/paperlessngx/paperless.conf /usr/local/modules/paperlessngx/venv/bin/python3 manage.py"
su admin -c "$P migrate --no-input" > /tmp/reset-paperlessngx-$(date +%s).log 2>&1
su admin -c "DJANGO_SUPERUSER_PASSWORD='${PASSWD}' $P createsuperuser --no-input --username '${CLOUDNAME}' --email '${EMAIL}'" >> /tmp/reset-paperlessngx-$(date +%s).log 2>&1
echo "{\"email\":\"${EMAIL}\", \"username\":\"${CLOUDNAME}\", \"password\":\"${PASSWD}\"}" > /disk/admin/modules/_config_/paperlessngx.json
chown admin:admin /disk/admin/modules/_config_/paperlessngx.json
systemctl start paperlessngx.service paperlessngx-consumer.service paperlessngx-worker.service
systemctl enable paperlessngx.service paperlessngx-consumer.service paperlessngx-worker.service

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
