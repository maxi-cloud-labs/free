#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset langfuse##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
PRIMARY="${CLOUDNAME}.maxi.cloud"
EMAIL="admin@${PRIMARY}"
PASSWD=$(pwgen -s 16 1)
DBPASSP=$(pwgen -s 16 1)
DBPASSC=$(pwgen -s 16 1)
S3SECRET=$(pwgen -s 32 1)
CHPASS=$(jq -r ".password" /disk/admin/modules/_config_/clickhouse.json)
D=/disk/admin/modules/langfuse
L=/usr/local/modules/langfuse

systemctl stop langfuse.service langfuseworker.service
# The password of postgres (md5 for local connections once the postgresql module is set up)
export PGPASSWORD=$(jq -r ".password // empty" /disk/admin/modules/_config_/postgresql.json 2> /dev/null)
su postgres -c "psql" << EOF
DROP DATABASE IF EXISTS langfusedb;
DROP USER IF EXISTS langfuseuser;
CREATE USER langfuseuser WITH ENCRYPTED PASSWORD '${DBPASSP}';
CREATE DATABASE langfusedb OWNER langfuseuser;
\q
EOF
# clickhouse may be stopped (hibernated, or not started yet after its own setup)
systemctl start clickhouse.service
for I in $(seq 60); do
	clickhouse-client --port 8195 --password "$CHPASS" -q "SELECT 1" > /dev/null 2>&1 && break
	sleep 1
done
clickhouse-client --port 8195 --password "$CHPASS" -n << EOF
DROP DATABASE IF EXISTS langfusedb;
DROP USER IF EXISTS langfuseuser;
CREATE DATABASE langfusedb;
CREATE USER langfuseuser IDENTIFIED WITH sha256_password BY '${DBPASSC}' HOST IP '127.0.0.1';
GRANT ALL ON langfusedb.* TO langfuseuser;
GRANT CREATE TEMPORARY TABLE ON *.* TO langfuseuser;
EOF

# Events and media in a bucket of the minio module, with a user limited to it
systemctl start minio.service
rm -rf $D
mkdir -p $D/mc
read -r MINIOACCESS MINIOSECRET << EOF
	$(jq -r ".accessKey,.secretKey" /disk/admin/modules/_config_/minio.json | xargs)
EOF
cat > $D/mc/policy.json << EOF
{"Version":"2012-10-17","Statement":[{"Effect":"Allow","Action":["s3:*"],"Resource":["arn:aws:s3:::langfuse","arn:aws:s3:::langfuse/*"]}]}
EOF
MC="mc --config-dir $D/mc --quiet"
for I in $(seq 30); do
	$MC alias set local http://127.0.0.1:9000 "$MINIOACCESS" "$MINIOSECRET" > /dev/null 2>&1 && break
	sleep 1
done
$MC rb --force local/langfuse > /dev/null 2>&1
$MC mb local/langfuse > /dev/null
$MC admin user remove local langfuse > /dev/null 2>&1
$MC admin user add local langfuse "$S3SECRET" > /dev/null
$MC admin policy create local langfuse $D/mc/policy.json > /dev/null
$MC admin policy attach local langfuse --user langfuse > /dev/null
rm -rf $D/mc

# The LANGFUSE_INIT_* variables make the organization, project and admin at the first start (instead of the sign-up page)
cat > $D/env << EOF
DATABASE_URL=postgresql://langfuseuser:${DBPASSP}@127.0.0.1:5432/langfusedb
# the schema reads it (web/entrypoint.sh: DATABASE_URL by default)
DIRECT_URL=postgresql://langfuseuser:${DBPASSP}@127.0.0.1:5432/langfusedb
NEXTAUTH_URL=https://langfuse.${PRIMARY}
NEXTAUTH_SECRET=$(openssl rand -base64 32)
SALT=$(openssl rand -base64 32)
ENCRYPTION_KEY=$(openssl rand -hex 32)
TELEMETRY_ENABLED=false
LANGFUSE_ENABLE_EXPERIMENTAL_FEATURES=false
CLICKHOUSE_URL=http://127.0.0.1:8194
CLICKHOUSE_MIGRATION_URL=clickhouse://127.0.0.1:8195
CLICKHOUSE_USER=langfuseuser
CLICKHOUSE_PASSWORD=${DBPASSC}
CLICKHOUSE_DB=langfusedb
CLICKHOUSE_CLUSTER_ENABLED=false
REDIS_CONNECTION_STRING=redis://127.0.0.1:6379/3
LANGFUSE_S3_EVENT_UPLOAD_BUCKET=langfuse
LANGFUSE_S3_EVENT_UPLOAD_REGION=auto
LANGFUSE_S3_EVENT_UPLOAD_ACCESS_KEY_ID=langfuse
LANGFUSE_S3_EVENT_UPLOAD_SECRET_ACCESS_KEY=${S3SECRET}
LANGFUSE_S3_EVENT_UPLOAD_ENDPOINT=http://127.0.0.1:9000
LANGFUSE_S3_EVENT_UPLOAD_FORCE_PATH_STYLE=true
LANGFUSE_S3_EVENT_UPLOAD_PREFIX=events/
LANGFUSE_S3_MEDIA_UPLOAD_BUCKET=langfuse
LANGFUSE_S3_MEDIA_UPLOAD_REGION=auto
LANGFUSE_S3_MEDIA_UPLOAD_ACCESS_KEY_ID=langfuse
LANGFUSE_S3_MEDIA_UPLOAD_SECRET_ACCESS_KEY=${S3SECRET}
LANGFUSE_S3_MEDIA_UPLOAD_ENDPOINT=http://127.0.0.1:9000
LANGFUSE_S3_MEDIA_UPLOAD_FORCE_PATH_STYLE=true
LANGFUSE_S3_MEDIA_UPLOAD_PREFIX=media/
AUTH_DISABLE_SIGNUP=true
SMTP_CONNECTION_URL=smtp://127.0.0.1:25/?ignoreTLS=true
EMAIL_FROM_ADDRESS=langfuse@${PRIMARY}
LANGFUSE_INIT_ORG_ID=maxi
LANGFUSE_INIT_ORG_NAME=${CLOUDNAME}
LANGFUSE_INIT_PROJECT_ID=default
LANGFUSE_INIT_PROJECT_NAME=Default
LANGFUSE_INIT_USER_EMAIL=${EMAIL}
LANGFUSE_INIT_USER_NAME=Admin
LANGFUSE_INIT_USER_PASSWORD=${PASSWD}
EOF
chmod 600 $D/env
chown -R admin:admin $D

# Migrations as web/entrypoint.sh: prisma (postgres), then golang-migrate (clickhouse)
RUN="set -a; . $D/env; set +a; export PATH=$L/prisma-cli/bin:$L/bin:/usr/local/bin:/usr/bin:/bin; cd $L;"
su -s /bin/sh admin -c "$RUN prisma db execute --url \"\$DATABASE_URL\" --file ./packages/shared/scripts/cleanup.sql && prisma migrate deploy --schema=./packages/shared/prisma/schema.prisma && cd packages/shared && sh ./clickhouse/scripts/up.sh" > $D/migrate.log 2>&1 || echo "langfuse: migrations failed, see $D/migrate.log"
systemctl start langfuse.service langfuseworker.service
systemctl enable langfuse.service langfuseworker.service

echo "{\"email\":\"${EMAIL}\", \"password\":\"${PASSWD}\", \"dbname\":\"langfusedb\", \"dbuser\":\"langfuseuser\", \"dbpass\":\"${DBPASSP}\", \"clickhousepass\":\"${DBPASSC}\", \"s3user\":\"langfuse\", \"s3secret\":\"${S3SECRET}\"}" > /disk/admin/modules/_config_/langfuse.json
chown admin:admin /disk/admin/modules/_config_/langfuse.json

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
