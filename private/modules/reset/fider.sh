#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset fider##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
PRIMARY="${CLOUDNAME}.maxi.cloud"
EMAIL="admin@${PRIMARY}"
DBPASSP=$(pwgen -s 16 1)
D=/disk/admin/modules/fider
PORT=8185

systemctl stop fider.service
# The password of postgres (md5 for local connections once the postgresql module is set up)
export PGPASSWORD=$(jq -r ".password // empty" /disk/admin/modules/_config_/postgresql.json 2> /dev/null)
su postgres -c "psql" << EOF
DROP DATABASE IF EXISTS fiderdb;
DROP USER IF EXISTS fideruser;
CREATE USER fideruser WITH ENCRYPTED PASSWORD '${DBPASSP}';
CREATE DATABASE fiderdb OWNER fideruser;
\q
EOF

rm -rf $D
mkdir -p $D
# Single host mode, mails (sign-in links: fider has no passwords) through the local postfix
cat > $D/env << EOF
HOST=127.0.0.1
PORT=${PORT}
BASE_URL=https://fider.${PRIMARY}
DATABASE_URL=postgres://fideruser:${DBPASSP}@127.0.0.1:5432/fiderdb?sslmode=disable
JWT_SECRET=$(pwgen -s 64 1)
EMAIL_NOREPLY=fider@${PRIMARY}
EMAIL_SMTP_HOST=localhost
EMAIL_SMTP_PORT=25
EMAIL_SMTP_ENABLE_STARTTLS=false
EOF
chmod 600 $D/env
chown -R admin:admin $D
systemctl start fider.service
systemctl enable fider.service

# The installation page (POST /_api/tenants) sends a verification link: the reset follows it itself, which creates the admin
for I in $(seq 60); do
	curl -s -o /dev/null http://127.0.0.1:${PORT}/_health && break
	sleep 1
done
curl -s -H "Content-Type: application/json" http://127.0.0.1:${PORT}/_api/tenants -d "{\"tenantName\":\"${CLOUDNAME}\",\"name\":\"Admin\",\"email\":\"${EMAIL}\",\"legalAgreement\":true}"
echo
KEY=$(su postgres -c "psql -t -A -d fiderdb -c \"SELECT key FROM email_verifications ORDER BY id DESC LIMIT 1\"")
curl -s -o /dev/null -w "verify %{http_code}\n" "http://127.0.0.1:${PORT}/signup/verify?k=${KEY}"

echo "{\"email\":\"${EMAIL}\", \"dbname\":\"fiderdb\", \"dbuser\":\"fideruser\", \"dbpass\":\"${DBPASSP}\"}" > /disk/admin/modules/_config_/fider.json
chown admin:admin /disk/admin/modules/_config_/fider.json

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
