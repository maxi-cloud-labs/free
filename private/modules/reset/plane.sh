#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset plane##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
PRIMARY="${CLOUDNAME}.maxi.cloud"
URL="https://plane.${PRIMARY}"
EMAIL="admin@${PRIMARY}"
PASSWD=$(pwgen -s 16 1)
DBPASS=$(pwgen -s 16 1)
S3SECRET=$(pwgen -s 32 1)
LIVEKEY=$(pwgen -s 32 1)
# The bucket is proxied by Apache at /<bucket>/ (uploads presigned for the host of the request, USE_MINIO=1)
BUCKET=plane-uploads
D=/disk/admin/modules/plane
L=/usr/local/modules/plane
SERVICES="planeapi.service planeworker.service planebeat.service planespace.service planelive.service"

systemctl stop $SERVICES
export PGPASSWORD=$(jq -r ".password // empty" /disk/admin/modules/_config_/postgresql.json 2> /dev/null)
su postgres -c "psql" << EOF
DROP DATABASE IF EXISTS planedb;
DROP USER IF EXISTS planeuser;
CREATE USER planeuser WITH ENCRYPTED PASSWORD '${DBPASS}';
CREATE DATABASE planedb OWNER planeuser;
\q
EOF
unset PGPASSWORD
# Cache (6) and celery broker (7, instead of RabbitMQ)
redis-cli -n 6 flushdb > /dev/null
redis-cli -n 7 flushdb > /dev/null

# Uploads in a bucket of the minio module, with a user limited to it
systemctl start minio.service
rm -rf $D
mkdir -p $D/mc $D/logs
read -r MINIOACCESS MINIOSECRET << EOF
	$(jq -r ".accessKey,.secretKey" /disk/admin/modules/_config_/minio.json | xargs)
EOF
cat > $D/mc/policy.json << EOF
{"Version":"2012-10-17","Statement":[{"Effect":"Allow","Action":["s3:*"],"Resource":["arn:aws:s3:::${BUCKET}","arn:aws:s3:::${BUCKET}/*"]}]}
EOF
MC="mc --config-dir $D/mc --quiet"
for I in $(seq 30); do
	$MC alias set local http://127.0.0.1:9000 "$MINIOACCESS" "$MINIOSECRET" > /dev/null 2>&1 && break
	sleep 1
done
$MC rb --force local/$BUCKET > /dev/null 2>&1
$MC mb local/$BUCKET > /dev/null
$MC admin user remove local plane > /dev/null 2>&1
$MC admin user add local plane "$S3SECRET" > /dev/null
$MC admin policy create local plane $D/mc/policy.json > /dev/null
$MC admin policy attach local plane --user plane > /dev/null
rm -rf $D/mc

# One origin for the app, the spaces, god-mode and live (paths of apps/proxy/Caddyfile.ce)
cat > $D/env << EOF
DJANGO_SETTINGS_MODULE=plane.settings.production
DEBUG=0
SECRET_KEY=$(openssl rand -hex 32)
DATABASE_URL=postgresql://planeuser:${DBPASS}@127.0.0.1:5432/planedb
REDIS_URL=redis://127.0.0.1:6379/6
AMQP_URL=redis://127.0.0.1:6379/7
USE_MINIO=1
AWS_REGION=us-east-1
AWS_ACCESS_KEY_ID=plane
AWS_SECRET_ACCESS_KEY=${S3SECRET}
AWS_S3_ENDPOINT_URL=http://127.0.0.1:9000
AWS_S3_BUCKET_NAME=${BUCKET}
MINIO_ENDPOINT_SSL=0
FILE_SIZE_LIMIT=5242880
WEB_URL=${URL}
CORS_ALLOWED_ORIGINS=${URL}
APP_BASE_URL=${URL}
ADMIN_BASE_URL=${URL}
ADMIN_BASE_PATH=/god-mode
SPACE_BASE_URL=${URL}
SPACE_BASE_PATH=/spaces
LIVE_BASE_URL=${URL}
LIVE_BASE_PATH=/live
LIVE_SERVER_SECRET_KEY=${LIVEKEY}
EMAIL_HOST=127.0.0.1
EMAIL_PORT=25
EMAIL_USE_TLS=0
EMAIL_USE_SSL=0
EMAIL_FROM=plane@${PRIMARY}
ENABLE_SIGNUP=0
GUNICORN_WORKERS=1
EOF
cat > $D/env.live << EOF
API_BASE_URL=http://127.0.0.1:8209
CORS_ALLOWED_ORIGINS=${URL}
LIVE_BASE_PATH=/live
LIVE_SERVER_SECRET_KEY=${LIVEKEY}
REDIS_URL=redis://127.0.0.1:6379/6
EOF
chmod 600 $D/env $D/env.live
chown -R admin:admin $D

# As bin/docker-entrypoint-migrator.sh and docker-entrypoint-api.sh, then the instance admin of the god-mode sign-up
RUN="set -a; . $D/env; set +a; cd $L/api; venv/bin/python manage.py"
{
	su -s /bin/sh admin -c "$RUN migrate --noinput" &&
	su -s /bin/sh admin -c "$RUN register_instance $(cat /etc/machine-id)" &&
	su -s /bin/sh admin -c "$RUN configure_instance" &&
	su -s /bin/sh admin -c "$RUN shell" << EOF
import uuid
from django.contrib.auth.hashers import make_password
from django.utils import timezone
from plane.db.models import User, Profile
from plane.license.models import Instance, InstanceAdmin
instance = Instance.objects.first()
user = User.objects.create(first_name="Admin", last_name="", email="${EMAIL}", username=uuid.uuid4().hex, password=make_password("${PASSWD}"), is_password_autoset=False, is_active=True, last_active=timezone.now(), token_updated_at=timezone.now())
Profile.objects.create(user=user, company_name="${CLOUDNAME}")
InstanceAdmin.objects.create(user=user, instance=instance)
instance.is_setup_done = True
instance.is_signup_screen_visited = True
instance.instance_name = "${CLOUDNAME}"
instance.is_telemetry_enabled = False
instance.save()
EOF
} > $D/migrate.log 2>&1 || echo "plane: setup failed, see $D/migrate.log"

systemctl reset-failed $SERVICES 2> /dev/null
systemctl start $SERVICES
systemctl enable $SERVICES

echo "{\"email\":\"${EMAIL}\", \"password\":\"${PASSWD}\", \"dbname\":\"planedb\", \"dbuser\":\"planeuser\", \"dbpass\":\"${DBPASS}\", \"s3user\":\"plane\", \"s3secret\":\"${S3SECRET}\"}" > /disk/admin/modules/_config_/plane.json
chown admin:admin /disk/admin/modules/_config_/plane.json

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
