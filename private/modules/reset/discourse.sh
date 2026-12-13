#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset discourse##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
PRIMARY="${CLOUDNAME}.maxi.cloud"
EMAIL="admin@${PRIMARY}"
PASSWD=$(pwgen -s 20 1)
DBPASSP=$(pwgen -s 16 1)
D=/disk/admin/modules/discourse

systemctl stop discourse.service
# hstore, pg_trgm and unaccent need a superuser: created here, before the migrations
# The password of postgres (md5 for local connections once the postgresql module is set up)
export PGPASSWORD=$(jq -r ".password // empty" /disk/admin/modules/_config_/postgresql.json 2> /dev/null)
su postgres -c "psql" << EOF
DROP DATABASE IF EXISTS discoursedb;
DROP USER IF EXISTS discourseuser;
CREATE USER discourseuser WITH ENCRYPTED PASSWORD '${DBPASSP}';
CREATE DATABASE discoursedb OWNER discourseuser;
\c discoursedb
CREATE EXTENSION IF NOT EXISTS hstore;
CREATE EXTENSION IF NOT EXISTS pg_trgm;
CREATE EXTENSION IF NOT EXISTS unaccent;
\q
EOF

rm -rf $D
mkdir -p $D/tmp/pids $D/tmp/sockets $D/log $D/uploads $D/backups $D/plugins $D/jsplugins
# DISCOURSE_* override config/discourse_defaults.conf. TLS is done by Apache
# LOAD_PLUGINS=0: the assets are precompiled without the bundled plugins (install/discourse.sh), the pages of a server
# loading them ask for plugins/chat.js and fail
cat > $D/env << EOF
RAILS_ENV=production
LOAD_PLUGINS=0
UNICORN_PORT=8184
UNICORN_WORKERS=2
UNICORN_SIDEKIQS=1
DISCOURSE_HOSTNAME=discourse.${PRIMARY}
DISCOURSE_FORCE_HTTPS=true
DISCOURSE_SERVE_STATIC_ASSETS=true
DISCOURSE_DB_HOST=127.0.0.1
DISCOURSE_DB_NAME=discoursedb
DISCOURSE_DB_USERNAME=discourseuser
DISCOURSE_DB_PASSWORD=${DBPASSP}
DISCOURSE_REDIS_HOST=127.0.0.1
DISCOURSE_DEVELOPER_EMAILS=${EMAIL}
DISCOURSE_SMTP_ADDRESS=localhost
DISCOURSE_SMTP_PORT=25
DISCOURSE_SMTP_ENABLE_START_TLS=false
DISCOURSE_NOTIFICATION_EMAIL=discourse@${PRIMARY}
HOME=$D
EOF
chmod 600 $D/env
cp /usr/local/modules/discourse/theme-transpiler.js $D/tmp/
chown -R admin:admin $D

# Migrations, then an active admin (what rake admin:create does, without its prompts). No CSP of Discourse (nonce and
# strict-dynamic): it blocks the script of the Automatic Login
cd /usr/local/modules/discourse
su -s /bin/sh admin -c "set -a; . $D/env; set +a; PATH=/usr/local/modules/discourse/pnpm-shim:\$PATH bundle exec rake db:migrate && SEED_EMAIL='${EMAIL}' SEED_PASSWORD='${PASSWD}' bundle exec rails runner 'u = User.new(email: ENV[\"SEED_EMAIL\"], username: \"admin\", name: \"Admin\", password: ENV[\"SEED_PASSWORD\"], active: true, approved: true, admin: true, trust_level: 4); u.skip_email_validation = true; u.save!; u.email_tokens.update_all(confirmed: true); u.activate; SiteSetting.wizard_enabled = false; SiteSetting.content_security_policy = false'"

systemctl start discourse.service
systemctl enable discourse.service

echo "{\"email\":\"${EMAIL}\", \"username\":\"admin\", \"password\":\"${PASSWD}\", \"dbname\":\"discoursedb\", \"dbuser\":\"discourseuser\", \"dbpass\":\"${DBPASSP}\"}" > /disk/admin/modules/_config_/discourse.json
chown admin:admin /disk/admin/modules/_config_/discourse.json

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
