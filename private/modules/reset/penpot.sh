#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset penpot##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
PRIMARY="${CLOUDNAME}.maxi.cloud"
EMAIL="admin@${PRIMARY}"
PASSWD=$(pwgen -s 16 1)
DBPASS=$(pwgen -s 16 1)
S3SECRET=$(pwgen -s 32 1)
# Assets in a bucket of the minio module: the backend answers 307 to a URL presigned for http://localhost:9000, Apache proxies
# /penpot-assets/ to minio (Host kept as localhost:9000, the signed host) and rewrites the Location. The fs backend needs the
# X-Accel-Redirect of nginx.
BUCKET=penpot-assets
D=/disk/admin/modules/penpot
L=/usr/local/modules/penpot
FLAGS="enable-login-with-password disable-registration disable-email-verification enable-smtp disable-onboarding"

systemctl stop penpot.service
export PGPASSWORD=$(jq -r ".password // empty" /disk/admin/modules/_config_/postgresql.json 2> /dev/null)
su postgres -c "psql" << EOF
DROP DATABASE IF EXISTS penpotdb;
DROP USER IF EXISTS penpotuser;
CREATE USER penpotuser WITH ENCRYPTED PASSWORD '${DBPASS}';
CREATE DATABASE penpotdb OWNER penpotuser;
\q
EOF
unset PGPASSWORD
redis-cli -n 8 flushdb > /dev/null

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
$MC admin user remove local penpot > /dev/null 2>&1
$MC admin user add local penpot "$S3SECRET" > /dev/null
$MC admin policy create local penpot $D/mc/policy.json > /dev/null
$MC admin policy attach local penpot --user penpot > /dev/null
rm -rf $D/mc

cat > $D/env << EOF
PENPOT_PUBLIC_URI=https://penpot.${PRIMARY}
PENPOT_SECRET_KEY=$(openssl rand -hex 32)
PENPOT_DATABASE_URI=postgresql://127.0.0.1/penpotdb
PENPOT_DATABASE_USERNAME=penpotuser
PENPOT_DATABASE_PASSWORD=${DBPASS}
PENPOT_REDIS_URI=redis://127.0.0.1/8
PENPOT_HTTP_SERVER_HOST=127.0.0.1
PENPOT_HTTP_SERVER_PORT=8213
PENPOT_TELEMETRY_ENABLED=false
PENPOT_OBJECTS_STORAGE_BACKEND=s3
PENPOT_OBJECTS_STORAGE_S3_ENDPOINT=http://localhost:9000
PENPOT_OBJECTS_STORAGE_S3_BUCKET=${BUCKET}
PENPOT_OBJECTS_STORAGE_S3_REGION=us-east-1
AWS_ACCESS_KEY_ID=penpot
AWS_SECRET_ACCESS_KEY=${S3SECRET}
PENPOT_SMTP_HOST=127.0.0.1
PENPOT_SMTP_PORT=25
PENPOT_SMTP_TLS=false
PENPOT_SMTP_SSL=false
PENPOT_SMTP_DEFAULT_FROM=penpot@${PRIMARY}
PENPOT_SMTP_DEFAULT_REPLY_TO=admin@${PRIMARY}
JVM_OPTS=-Xms128m -Xmx768m
PENPOT_FLAGS=${FLAGS} enable-prepl-server
EOF
chmod 600 $D/env
chown -R admin:admin $D

# Migrations at the start of the backend; the admin by the PREPL (localhost:6063) of manage.py, then the backend without it
systemctl reset-failed penpot.service 2> /dev/null
systemctl start penpot.service
for I in $(seq 120); do
	curl -sf -o /dev/null http://127.0.0.1:8213/readyz && break
	sleep 2
done
for I in $(seq 30); do
	nc -z 127.0.0.1 6063 2> /dev/null && break
	sleep 1
done
su -s /bin/sh admin -c "cd $L/backend; python3 manage.py create-profile --skip-tutorial --skip-walkthrough -n Admin -e '${EMAIL}' -p '${PASSWD}'" > $D/reset.log 2>&1 || echo "penpot: create-profile failed, see $D/reset.log"
sed -i "s|^PENPOT_FLAGS=.*|PENPOT_FLAGS=${FLAGS}|" $D/env
systemctl restart penpot.service
systemctl enable penpot.service

echo "{\"email\":\"${EMAIL}\", \"password\":\"${PASSWD}\", \"dbname\":\"penpotdb\", \"dbuser\":\"penpotuser\", \"dbpass\":\"${DBPASS}\", \"s3user\":\"penpot\", \"s3secret\":\"${S3SECRET}\"}" > /disk/admin/modules/_config_/penpot.json
chown admin:admin /disk/admin/modules/_config_/penpot.json

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
