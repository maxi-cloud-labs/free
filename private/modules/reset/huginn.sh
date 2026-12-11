#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset huginn##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
PRIMARY="${CLOUDNAME}.maxi.cloud"
EMAIL="admin@${PRIMARY}"
PASSWD=$(pwgen -s 16 1)
DBPASSM=$(pwgen -s -B -c -y -n -r "\"\!\'\`\$@~#%^&*()+={[}]|:;<>?/" 12 1)
D=/disk/admin/modules/huginn

systemctl stop huginnjobs.service huginn.service
mysql --defaults-file=/disk/admin/modules/mysql/conf.txt << EOF
DROP DATABASE IF EXISTS huginnDB;
CREATE DATABASE huginnDB CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
DROP USER IF EXISTS 'huginnUser'@'localhost';
CREATE USER 'huginnUser'@'localhost' IDENTIFIED BY '${DBPASSM}';
GRANT ALL PRIVILEGES ON huginnDB.* TO 'huginnUser'@'localhost';
FLUSH PRIVILEGES;
EOF

rm -rf $D
mkdir -p $D/tmp/pids $D/tmp/sockets $D/tmp/cache $D/log
# The .env of .env.example; TLS is done by Apache
cat > $D/env << EOF
APP_SECRET_TOKEN=$(pwgen -s 64 1)
DOMAIN=huginn.${PRIMARY}
FORCE_SSL=false
RAILS_ENV=production
# The precompiled assets are served by puma (Apache2 proxies everything)
RAILS_SERVE_STATIC_FILES=true
DATABASE_ADAPTER=mysql2
DATABASE_ENCODING=utf8mb4
DATABASE_NAME=huginnDB
DATABASE_POOL=20
DATABASE_USERNAME=huginnUser
DATABASE_PASSWORD=${DBPASSM}
DATABASE_HOST=localhost
INVITATION_CODE=$(pwgen -s 16 1)
SKIP_INVITATION_CODE=false
REQUIRE_CONFIRMED_EMAIL=false
IMPORT_DEFAULT_SCENARIO_FOR_ALL_USERS=true
EMAIL_FROM_ADDRESS=huginn@${PRIMARY}
SMTP_SERVER=localhost
SMTP_PORT=25
SMTP_ENABLE_STARTTLS_AUTO=false
SMTP_AUTHENTICATION=none
EOF
chmod 600 $D/env
chown -R admin:admin $D

# Schema and the admin user (db/seeds/seeder.rb)
cd /usr/local/modules/huginn
su -s /bin/sh admin -c "export PATH=/usr/local/ruby-4.0/bin:\$PATH RAILS_ENV=production HOME=$D; bundle exec rake db:migrate && SEED_USERNAME=admin SEED_EMAIL='${EMAIL}' SEED_PASSWORD='${PASSWD}' bundle exec rake db:seed"

systemctl start huginn.service huginnjobs.service
systemctl enable huginn.service huginnjobs.service

echo "{\"email\":\"${EMAIL}\", \"username\":\"admin\", \"password\":\"${PASSWD}\", \"dbname\":\"huginnDB\", \"dbuser\":\"huginnUser\", \"dbpass\":\"${DBPASSM}\"}" > /disk/admin/modules/_config_/huginn.json
chown admin:admin /disk/admin/modules/_config_/huginn.json

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
