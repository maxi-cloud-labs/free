#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset maybe##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
PRIMARY="${CLOUDNAME}.maxi.cloud"
EMAIL="admin@${PRIMARY}"
PASSWD=$(pwgen -s 16 1)
DBPASSP=$(pwgen -s 16 1)
D=/disk/admin/modules/maybe

systemctl stop maybeworker.service maybe.service
# The password of postgres (md5 for local connections once the postgresql module is set up)
export PGPASSWORD=$(jq -r ".password // empty" /disk/admin/modules/_config_/postgresql.json 2> /dev/null)
su postgres -c "psql" << EOF
DROP DATABASE IF EXISTS maybedb;
DROP USER IF EXISTS maybeuser;
CREATE USER maybeuser WITH ENCRYPTED PASSWORD '${DBPASSP}';
CREATE DATABASE maybedb OWNER maybeuser;
\q
EOF

rm -rf $D
mkdir -p $D/tmp/pids $D/tmp/cache $D/log $D/storage
# The environment of compose.example.yml; TLS is done by Apache
cat > $D/env << EOF
RAILS_ENV=production
SECRET_KEY_BASE=$(pwgen -s 128 1)
SELF_HOSTED=true
RAILS_FORCE_SSL=false
RAILS_ASSUME_SSL=true
REQUIRE_EMAIL_CONFIRMATION=false
DB_HOST=127.0.0.1
DB_PORT=5432
POSTGRES_USER=maybeuser
POSTGRES_PASSWORD=${DBPASSP}
POSTGRES_DB=maybedb
REDIS_URL=redis://127.0.0.1:6379/1
HOME=$D
EOF
chmod 600 $D/env
chown -R admin:admin $D

# db:prepare (as bin/docker-entrypoint), then the admin of a new family (what registrations#create does, onboarding done) and invite-only signups
cd /usr/local/modules/maybe
su -s /bin/sh admin -c "set -a; . $D/env; set +a; export PATH=/usr/local/ruby-3.4/bin:\$PATH; ./bin/rails db:prepare && SEED_EMAIL='${EMAIL}' SEED_PASSWORD='${PASSWD}' ./bin/rails runner 'f = Family.create!(name: \"${CLOUDNAME}\"); User.create!(family: f, email: ENV[\"SEED_EMAIL\"], password: ENV[\"SEED_PASSWORD\"], first_name: \"Admin\", last_name: \"${CLOUDNAME}\", role: :admin, onboarded_at: Time.current); Setting.require_invite_for_signup = true'"

systemctl start maybe.service maybeworker.service
systemctl enable maybe.service maybeworker.service

echo "{\"email\":\"${EMAIL}\", \"password\":\"${PASSWD}\", \"dbname\":\"maybedb\", \"dbuser\":\"maybeuser\", \"dbpass\":\"${DBPASSP}\"}" > /disk/admin/modules/_config_/maybe.json
chown admin:admin /disk/admin/modules/_config_/maybe.json

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
