#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset rally##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
PRIMARY="${CLOUDNAME}.maxi.cloud"
EMAIL="admin@${PRIMARY}"
PASSWD=$(pwgen -s 16 1)
DBPASSP=$(pwgen -s 16 1)
D=/disk/admin/modules/rally
PORT=8247

systemctl stop rally.service
# The password of postgres (md5 for local connections once the postgresql module is set up). citext (emails) created here:
# a migration needs it
export PGPASSWORD=$(jq -r ".password // empty" /disk/admin/modules/_config_/postgresql.json 2> /dev/null)
su postgres -c "psql" << EOF
DROP DATABASE IF EXISTS rallydb;
DROP USER IF EXISTS rallyuser;
CREATE USER rallyuser WITH ENCRYPTED PASSWORD '${DBPASSP}';
CREATE DATABASE rallydb OWNER rallyuser;
\c rallydb
CREATE EXTENSION IF NOT EXISTS citext;
\q
EOF

rm -rf $D
mkdir -p $D/cache
# Mails (login codes, invitations, notifications) through the local postfix. No API_BASE_URL: no update check at api.rallly.co
cat > $D/env << EOF
DATABASE_URL=postgres://rallyuser:${DBPASSP}@127.0.0.1:5432/rallydb
NEXT_PUBLIC_BASE_URL=https://rally.${PRIMARY}
AUTH_URL=https://rally.${PRIMARY}
SECRET_PASSWORD=$(pwgen -s 48 1)
SUPPORT_EMAIL=${EMAIL}
NOREPLY_EMAIL=rally@${PRIMARY}
SMTP_HOST=127.0.0.1
SMTP_PORT=25
SMTP_SECURE=false
SMTP_TLS_ENABLED=false
TRUSTED_PROXIES=127.0.0.1
EOF
chmod 600 $D/env
chown -R admin:admin $D
# The first start runs the migrations (ExecStartPre)
systemctl reset-failed rally.service 2> /dev/null
systemctl start rally.service
systemctl enable rally.service
for I in $(seq 120); do
	[ "$(curl -s -o /dev/null -w "%{http_code}" http://localhost:${PORT}/api/status)" = "200" ] && break
	[ $I -eq 120 ] && echo "rally: no answer on ${PORT}"
	sleep 2
done

# The admin: Rallly creates accounts only through an emailed code. Written as better-auth does: a verified user with the admin
# role, and its "credential" account with the scrypt hash of @better-auth/utils (salt hex:key hex, N 16384 r 16 p 1, 64 bytes).
# The space is created by /setup at the first login
HASH=$(PASSWD="$PASSWD" node -e '
const c = require("node:crypto");
const salt = c.randomBytes(16).toString("hex");
const key = c.scryptSync(process.env.PASSWD.normalize("NFKC"), salt, 64, { N: 16384, r: 16, p: 1, maxmem: 128 * 16384 * 16 * 2 });
process.stdout.write(salt + ":" + key.toString("hex"));
')
UID_=$(pwgen -s -A 25 1)
AID=$(pwgen -s -A 25 1)
su postgres -c "psql -q -v ON_ERROR_STOP=1 -d rallydb -v uid=$UID_ -v aid=$AID -v email=$EMAIL -v hash=$HASH" << 'EOF' || echo "rally: admin account failed"
INSERT INTO users (id, name, email, email_verified, role, created_at, updated_at) VALUES (:'uid', 'Admin', :'email', true, 'admin', now(), now());
INSERT INTO accounts (id, user_id, provider, provider_account_id, password, created_at, updated_at) VALUES (:'aid', :'uid', 'credential', :'uid', :'hash', now(), now());
EOF

echo "{\"email\":\"${EMAIL}\", \"password\":\"${PASSWD}\", \"dbname\":\"rallydb\", \"dbuser\":\"rallyuser\", \"dbpass\":\"${DBPASSP}\"}" > /disk/admin/modules/_config_/rally.json
chown admin:admin /disk/admin/modules/_config_/rally.json

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
