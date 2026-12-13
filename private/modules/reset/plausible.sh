#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset plausible##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
PRIMARY="${CLOUDNAME}.maxi.cloud"
EMAIL="admin@${PRIMARY}"
PASSWD=$(pwgen -s 16 1)
DBPASSP=$(pwgen -s 16 1)
DBPASSC=$(pwgen -s 16 1)
CHPASS=$(jq -r ".password" /disk/admin/modules/_config_/clickhouse.json)
D=/disk/admin/modules/plausible
B=/usr/local/modules/plausible/bin/plausible
PORT=8196

systemctl stop plausible.service
# The password of postgres (md5 for local connections once the postgresql module is set up)
export PGPASSWORD=$(jq -r ".password // empty" /disk/admin/modules/_config_/postgresql.json 2> /dev/null)
su postgres -c "psql" << EOF
DROP DATABASE IF EXISTS plausibledb;
DROP USER IF EXISTS plausibleuser;
CREATE USER plausibleuser WITH ENCRYPTED PASSWORD '${DBPASSP}';
CREATE DATABASE plausibledb OWNER plausibleuser;
\q
EOF
# clickhouse may be stopped (hibernated, or not started yet after its own setup)
systemctl start clickhouse.service
for I in $(seq 60); do
	clickhouse-client --port 8195 --password "$CHPASS" -q "SELECT 1" > /dev/null 2>&1 && break
	sleep 1
done
# The events database on clickhouse (the default user of the clickhouse module creates it)
clickhouse-client --port 8195 --password "$CHPASS" -n << EOF
DROP DATABASE IF EXISTS plausibledb;
DROP USER IF EXISTS plausibleuser;
CREATE DATABASE plausibledb;
CREATE USER plausibleuser IDENTIFIED WITH sha256_password BY '${DBPASSC}' HOST IP '127.0.0.1';
GRANT ALL ON plausibledb.* TO plausibleuser;
GRANT CREATE TEMPORARY TABLE, SOURCES ON *.* TO plausibleuser;
-- the migrations read system.replicas (clustered table check) and system.parts, and create a function (global)
GRANT SELECT ON system.replicas TO plausibleuser;
GRANT SELECT ON system.parts TO plausibleuser;
GRANT CREATE FUNCTION, DROP FUNCTION ON *.* TO plausibleuser;
EOF

rm -rf $D
mkdir -p $D/data
cat > $D/env << EOF
BASE_URL=https://plausible.${PRIMARY}
SECRET_KEY_BASE=$(openssl rand -base64 48 | tr -d '\n')
TOTP_VAULT_KEY=$(openssl rand -base64 32)
DATABASE_URL=postgres://plausibleuser:${DBPASSP}@127.0.0.1:5432/plausibledb
CLICKHOUSE_DATABASE_URL=http://plausibleuser:${DBPASSC}@127.0.0.1:8194/plausibledb
LISTEN_IP=127.0.0.1
HTTP_PORT=${PORT}
DATA_DIR=${D}/data
DISABLE_REGISTRATION=invite_only
MAILER_ADAPTER=Bamboo.SMTPAdapter
MAILER_EMAIL=plausible@${PRIMARY}
SMTP_HOST_ADDR=127.0.0.1
SMTP_HOST_PORT=25
SMTP_HOST_SSL_ENABLED=false
SMTP_MX_LOOKUPS_ENABLED=false
EOF
chmod 600 $D/env
chown -R admin:admin $D

# Migrations as the entrypoint of the image, then the first user (instead of the registration page) through rpc into the running node
RUN="set -a; . $D/env; set +a; export RELEASE_TMP=/run/plausible HOME=$D LANG=C.UTF-8;"
mkdir -p /run/plausible
chown admin:admin /run/plausible
su -s /bin/sh admin -c "$RUN $B eval Plausible.Release.interweave_migrate" > $D/migrate.log 2>&1 || echo "plausible: migration failed, see $D/migrate.log"
systemctl start plausible.service
systemctl enable plausible.service
for I in $(seq 90); do
	curl -s -m 5 -o /dev/null http://127.0.0.1:${PORT}/api/health && break
	sleep 2
done
su -s /bin/sh admin -c "$RUN $B rpc 'Plausible.Auth.User.new(%{name: \"Admin\", email: \"${EMAIL}\", password: \"${PASSWD}\", password_confirmation: \"${PASSWD}\"}) |> Ecto.Changeset.put_change(:email_verified, true) |> Plausible.Repo.insert!()'" > /dev/null || echo "plausible: admin creation failed"

echo "{\"email\":\"${EMAIL}\", \"password\":\"${PASSWD}\", \"dbname\":\"plausibledb\", \"dbuser\":\"plausibleuser\", \"dbpass\":\"${DBPASSP}\", \"clickhousepass\":\"${DBPASSC}\"}" > /disk/admin/modules/_config_/plausible.json
chown admin:admin /disk/admin/modules/_config_/plausible.json

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
