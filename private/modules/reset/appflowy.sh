#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset appflowy##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
PRIMARY="${CLOUDNAME}.maxi.cloud"
URL="https://appflowy.${PRIMARY}"
EMAIL="admin@${PRIMARY}"
PASSWD=$(pwgen -s 16 1)
DBPASS=$(pwgen -s 16 1)
S3SECRET=$(pwgen -s 32 1)
JWTSECRET=$(openssl rand -hex 32)
BUCKET=appflowy
D=/disk/admin/modules/appflowy
L=/usr/local/modules/appflowy
SERVICES="appflowygotrue.service appflowy.service appflowyworker.service appflowyadmin.service"

systemctl stop $SERVICES
# gotrue keeps its tables in the schema auth; the migrations of gotrue and appflowy create roles and extensions (vector)
export PGPASSWORD=$(jq -r ".password // empty" /disk/admin/modules/_config_/postgresql.json 2> /dev/null)
su postgres -c "psql" << EOF
DROP DATABASE IF EXISTS appflowydb;
DROP USER IF EXISTS appflowyuser;
CREATE USER appflowyuser WITH ENCRYPTED PASSWORD '${DBPASS}' CREATEROLE;
CREATE DATABASE appflowydb OWNER appflowyuser;
\c appflowydb
CREATE EXTENSION IF NOT EXISTS vector;
CREATE SCHEMA IF NOT EXISTS auth AUTHORIZATION appflowyuser;
\q
EOF
unset PGPASSWORD
redis-cli -n 13 flushdb > /dev/null

# Files in a bucket of the minio module, with a user limited to it
systemctl start minio.service
rm -rf $D
mkdir -p $D/mc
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
$MC admin user remove local appflowy > /dev/null 2>&1
$MC admin user add local appflowy "$S3SECRET" > /dev/null
$MC admin policy create local appflowy $D/mc/policy.json > /dev/null
$MC admin policy attach local appflowy --user appflowy > /dev/null
rm -rf $D/mc

DB="postgres://appflowyuser:${DBPASS}@127.0.0.1:5432/appflowydb"
# appflowy_cloud, appflowy_worker and admin_frontend (deploy.env of the project)
cat > $D/env << EOF
APPFLOWY_ENVIRONMENT=production
APPFLOWY_DATABASE_URL=${DB}
APPFLOWY_REDIS_URI=redis://127.0.0.1:6379/13
APPFLOWY_GOTRUE_BASE_URL=http://127.0.0.1:8225
APPFLOWY_GOTRUE_JWT_SECRET=${JWTSECRET}
APPFLOWY_GOTRUE_JWT_EXP=7200
APPFLOWY_BASE_URL=${URL}
APPFLOWY_WEB_URL=${URL}
APPFLOWY_ACCESS_CONTROL=true
APPFLOWY_S3_CREATE_BUCKET=false
APPFLOWY_S3_USE_MINIO=true
APPFLOWY_S3_MINIO_URL=http://127.0.0.1:9000
APPFLOWY_S3_ACCESS_KEY=appflowy
APPFLOWY_S3_SECRET_KEY=${S3SECRET}
APPFLOWY_S3_BUCKET=${BUCKET}
APPFLOWY_S3_REGION=us-east-1
APPFLOWY_MAILER_SMTP_HOST=127.0.0.1
APPFLOWY_MAILER_SMTP_PORT=25
APPFLOWY_MAILER_SMTP_USERNAME=
APPFLOWY_MAILER_SMTP_PASSWORD=
APPFLOWY_MAILER_SMTP_EMAIL=appflowy@${PRIMARY}
APPFLOWY_MAILER_SMTP_TLS_KIND=none
APPFLOWY_WORKER_ENVIRONMENT=production
APPFLOWY_WORKER_DATABASE_URL=${DB}
APPFLOWY_WORKER_DATABASE_NAME=appflowydb
APPFLOWY_WORKER_REDIS_URL=redis://127.0.0.1:6379/13
ADMIN_FRONTEND_HOST=127.0.0.1
ADMIN_FRONTEND_REDIS_URL=redis://127.0.0.1:6379/13
ADMIN_FRONTEND_GOTRUE_URL=http://127.0.0.1:8225
ADMIN_FRONTEND_APPFLOWY_CLOUD_URL=http://127.0.0.1:8224
ADMIN_FRONTEND_PATH_PREFIX=/console
EOF
# gotrue (AppFlowy fork of supabase auth): no sign-up, the admin creates the accounts in the console
cat > $D/env.gotrue << EOF
GOTRUE_DB_DRIVER=postgres
GOTRUE_DATABASE_URL=${DB}?search_path=auth
DATABASE_URL=${DB}?search_path=auth
GOTRUE_JWT_SECRET=${JWTSECRET}
GOTRUE_JWT_EXP=7200
GOTRUE_JWT_ADMIN_GROUP_NAME=supabase_admin
API_EXTERNAL_URL=${URL}/gotrue
GOTRUE_SITE_URL=appflowy-flutter://
GOTRUE_URI_ALLOW_LIST=**
GOTRUE_DISABLE_SIGNUP=true
GOTRUE_MAILER_AUTOCONFIRM=true
GOTRUE_SMTP_HOST=127.0.0.1
GOTRUE_SMTP_PORT=25
GOTRUE_SMTP_ADMIN_EMAIL=appflowy@${PRIMARY}
GOTRUE_RATE_LIMIT_EMAIL_SENT=100
EOF
chmod 600 $D/env $D/env.gotrue
# Web: the configuration that docker/entrypoint.sh of AppFlowy-Web writes into index.html (served from here by Apache)
sed "s|</head>|<script>window.__APP_CONFIG__={APPFLOWY_BASE_URL:'${URL}',APPFLOWY_GOTRUE_BASE_URL:'${URL}/gotrue',APPFLOWY_WS_BASE_URL:'wss://appflowy.${PRIMARY}/ws/v2',APPFLOWY_MCP_BASE_URL:''};</script></head>|" \
	$L/web/index.html > $D/index.html
chown -R admin:admin $D

# gotrue: migrations and the admin (docker/gotrue/start.sh), then appflowy (its migrations at the start)
RUN="set -a; . $D/env.gotrue; set +a; cd $L/gotrue;"
{
	su -s /bin/sh admin -c "$RUN $L/bin/gotrue migrate" &&
	su -s /bin/sh admin -c "$RUN $L/bin/gotrue admin createuser --admin --confirm '${EMAIL}' '${PASSWD}'"
} > $D/migrate.log 2>&1 || echo "appflowy: gotrue setup failed, see $D/migrate.log"
systemctl reset-failed $SERVICES 2> /dev/null
systemctl start $SERVICES
systemctl enable $SERVICES

echo "{\"email\":\"${EMAIL}\", \"password\":\"${PASSWD}\", \"dbname\":\"appflowydb\", \"dbuser\":\"appflowyuser\", \"dbpass\":\"${DBPASS}\", \"s3user\":\"appflowy\", \"s3secret\":\"${S3SECRET}\"}" > /disk/admin/modules/_config_/appflowy.json
chown admin:admin /disk/admin/modules/_config_/appflowy.json

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
