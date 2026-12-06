#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset openproject##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
PRIMARY="${CLOUDNAME}.maxi.cloud"
EMAIL="admin@${PRIMARY}"
PASSWD=$(pwgen -s 16 1)
DBPASSP=$(pwgen -s 16 1)
D=/disk/admin/modules/openproject

systemctl stop openproject.service openprojectworker.service
# The password of postgres (md5 for local connections once the postgresql module is set up)
export PGPASSWORD=$(jq -r ".password // empty" /disk/admin/modules/_config_/postgresql.json 2> /dev/null)
su postgres -c "psql" << EOF
DROP DATABASE IF EXISTS openprojectdb;
DROP USER IF EXISTS openprojectuser;
CREATE USER openprojectuser WITH ENCRYPTED PASSWORD '${DBPASSP}';
CREATE DATABASE openprojectdb OWNER openprojectuser;
\q
EOF

rm -rf $D
mkdir -p $D/tmp/pids $D/tmp/cache $D/log $D/files
# The seed makes the admin (login "admin") with our password and mail, without the forced reset of the default admin/admin
cat > $D/env << EOF
RAILS_ENV=production
SECRET_KEY_BASE=$(openssl rand -hex 64)
DATABASE_URL=postgres://openprojectuser:${DBPASSP}@127.0.0.1:5432/openprojectdb
OPENPROJECT_HOST__NAME=openproject.${PRIMARY}
OPENPROJECT_HTTPS=true
OPENPROJECT_ENABLE__INTERNAL__ASSETS__SERVER=true
OPENPROJECT_RAILS__CACHE__STORE=file_store
OPENPROJECT_ATTACHMENTS__STORAGE__PATH=${D}/files
OPENPROJECT_WEB_WORKERS=1
OPENPROJECT_DEFAULT__LANGUAGE=en
OPENPROJECT_EMAIL__DELIVERY__METHOD=smtp
OPENPROJECT_SMTP__ADDRESS=127.0.0.1
OPENPROJECT_SMTP__PORT=25
OPENPROJECT_SMTP__ENABLE__STARTTLS__AUTO=false
OPENPROJECT_MAIL__FROM=openproject@${PRIMARY}
OPENPROJECT_SEED_ADMIN_USER_PASSWORD=${PASSWD}
OPENPROJECT_SEED_ADMIN_USER_PASSWORD_RESET=false
OPENPROJECT_SEED_ADMIN_USER_MAIL=${EMAIL}
OPENPROJECT_SEED_ADMIN_USER_NAME="Admin ${CLOUDNAME}"
RAILS_LOG_TO_STDOUT=1
EOF
chmod 600 $D/env
chown -R admin:admin $D

# As docker/prod/seeder (db:structure:load is gone with rails 8): migrations, then the seed
cd /usr/local/modules/openproject
su -s /bin/sh admin -c "set -a; . $D/env; set +a; export PATH=/usr/local/ruby-3.4/bin:\$PATH; bundle exec rake db:migrate && bundle exec rake db:seed" > $D/log/seed.log 2>&1 || echo "openproject: seed failed, see $D/log/seed.log"
systemctl start openproject.service openprojectworker.service
systemctl enable openproject.service openprojectworker.service

echo "{\"username\":\"admin\", \"email\":\"${EMAIL}\", \"password\":\"${PASSWD}\", \"dbname\":\"openprojectdb\", \"dbuser\":\"openprojectuser\", \"dbpass\":\"${DBPASSP}\"}" > /disk/admin/modules/_config_/openproject.json
chown admin:admin /disk/admin/modules/_config_/openproject.json

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
