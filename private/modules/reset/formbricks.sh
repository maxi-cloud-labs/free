#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset formbricks##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
PRIMARY="${CLOUDNAME}.maxi.cloud"
EMAIL="admin@${PRIMARY}"
PASSWD=$(pwgen -s 16 1)
DBPASS=$(pwgen -s 16 1)
D=/disk/admin/modules/formbricks
L=/usr/local/modules/formbricks

systemctl stop formbricks.service
# The password of postgres (md5 for local connections once the postgresql module is set up)
export PGPASSWORD=$(jq -r ".password // empty" /disk/admin/modules/_config_/postgresql.json 2> /dev/null)
su postgres -c "psql" << EOF2
DROP DATABASE IF EXISTS formbricksdb;
DROP DATABASE IF EXISTS formbrickssaml;
DROP USER IF EXISTS formbricksuser;
CREATE USER formbricksuser WITH ENCRYPTED PASSWORD '${DBPASS}';
CREATE DATABASE formbricksdb OWNER formbricksuser;
CREATE DATABASE formbrickssaml OWNER formbricksuser;
\c formbricksdb
CREATE EXTENSION IF NOT EXISTS vector;
\q
EOF2
redis-cli -n 5 flushdb > /dev/null

rm -rf $D
mkdir -p $D/uploads $D/saml-connection $D/migrations
cat > $D/env << EOF2
WEBAPP_URL=https://formbricks.${PRIMARY}
NEXTAUTH_URL=https://formbricks.${PRIMARY}
NEXTAUTH_SECRET=$(openssl rand -hex 32)
ENCRYPTION_KEY=$(openssl rand -hex 32)
CRON_SECRET=$(openssl rand -hex 32)
DATABASE_URL=postgresql://formbricksuser:${DBPASS}@127.0.0.1:5432/formbricksdb?schema=public
SAML_DATABASE_URL=postgresql://formbricksuser:${DBPASS}@127.0.0.1:5432/formbrickssaml
REDIS_URL=redis://127.0.0.1:6379/5
MAIL_FROM=formbricks@${PRIMARY}
MAIL_FROM_NAME=Formbricks
SMTP_HOST=127.0.0.1
SMTP_PORT=25
SMTP_SECURE_ENABLED=0
SMTP_AUTHENTICATED=0
EMAIL_VERIFICATION_DISABLED=1
PASSWORD_RESET_DISABLED=1
LOG_LEVEL=warn
EOF2
chmod 600 $D/env
chown -R admin:admin $D

# Migrations as apps/web/scripts/docker/next-start.sh (prisma CLI of the install)
RUN="set -a; . $D/env; set +a; export PATH=$L/prisma-cli/bin:/usr/local/bin:/usr/bin:/bin; cd $L;"
su -s /bin/sh admin -c "$RUN node packages/database/dist/scripts/apply-migrations.js && node packages/database/dist/scripts/create-saml-database.js" > $D/migrate.log 2>&1 || echo "formbricks: migrations failed, see $D/migrate.log"

# The first user, owner of an organization (the sign-up and organization pages of a first start); projects are made in the UI
UID_=c$(pwgen -A -0 24 1)
ORG=c$(pwgen -A -0 24 1)
HASH=$(htpasswd -nbBC 12 x "$PASSWD" | cut -d : -f 2 | sed 's/^\$2y\$/$2b$/')
su postgres -c "psql -q -d formbricksdb" << EOF2
INSERT INTO "User" (id, created_at, updated_at, name, email, email_verified, password, "identityProvider", locale)
	VALUES ('${UID_}', now(), now(), 'Admin', '${EMAIL}', now(), '${HASH}', 'email', 'en-US');
INSERT INTO "Organization" (id, created_at, updated_at, name, billing)
	VALUES ('${ORG}', now(), now(), '${CLOUDNAME}', '{"plan": "free", "limits": {"projects": 3, "monthly": {"responses": 1500, "miu": 2000}}, "stripeCustomerId": null, "periodStart": "$(date -u +%Y-%m-%dT%H:%M:%S.000Z)", "period": "monthly"}');
INSERT INTO "Membership" ("organizationId", "userId", accepted, role) VALUES ('${ORG}', '${UID_}', true, 'owner');
EOF2

unset PGPASSWORD
systemctl start formbricks.service
systemctl enable formbricks.service

echo "{\"email\":\"${EMAIL}\", \"password\":\"${PASSWD}\", \"dbname\":\"formbricksdb\", \"dbuser\":\"formbricksuser\", \"dbpass\":\"${DBPASS}\"}" > /disk/admin/modules/_config_/formbricks.json
chown admin:admin /disk/admin/modules/_config_/formbricks.json

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
