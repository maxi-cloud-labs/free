#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset dify##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
PRIMARY="${CLOUDNAME}.maxi.cloud"
URL="https://dify.${PRIMARY}"
EMAIL="admin@${PRIMARY}"
# Letters and digits (password policy of the setup)
PASSWD=$(pwgen -s 14 1)a1
DBPASS=$(pwgen -s 16 1)
PLUGINKEY=$(pwgen -s 32 1)
INNERKEY=$(pwgen -s 32 1)
SANDBOXKEY=$(pwgen -s 32 1)
D=/disk/admin/modules/dify
L=/usr/local/modules/dify
SERVICES="difyapi.service difyworker.service difybeat.service difyweb.service difyplugin.service difysandbox.service"

systemctl stop $SERVICES
export PGPASSWORD=$(jq -r ".password // empty" /disk/admin/modules/_config_/postgresql.json 2> /dev/null)
su postgres -c "psql" << EOF
DROP DATABASE IF EXISTS difydb;
DROP DATABASE IF EXISTS difyplugindb;
DROP USER IF EXISTS difyuser;
CREATE USER difyuser WITH ENCRYPTED PASSWORD '${DBPASS}';
CREATE DATABASE difydb OWNER difyuser;
CREATE DATABASE difyplugindb OWNER difyuser;
\c difydb
CREATE EXTENSION IF NOT EXISTS vector;
\q
EOF
unset PGPASSWORD
# Cache (9) and celery broker (10)
redis-cli -n 9 flushdb > /dev/null
redis-cli -n 10 flushdb > /dev/null

rm -rf $D
mkdir -p $D/storage $D/plugin/storage $D/plugin/cwd $D/sandbox-logs
# api, worker and beat (docker/.env of the project): pgvector as the vector store, files on /disk (opendal fs)
cat > $D/env << EOF
SECRET_KEY=$(openssl rand -base64 42)
DEPLOY_ENV=PRODUCTION
FLASK_APP=app.py
LOG_LEVEL=WARNING
MIGRATION_ENABLED=true
CONSOLE_API_URL=${URL}
CONSOLE_WEB_URL=${URL}
SERVICE_API_URL=${URL}
APP_API_URL=${URL}
APP_WEB_URL=${URL}
FILES_URL=${URL}
INTERNAL_FILES_URL=http://127.0.0.1:8215
DB_TYPE=postgresql
DB_USERNAME=difyuser
DB_PASSWORD=${DBPASS}
DB_HOST=127.0.0.1
DB_PORT=5432
DB_DATABASE=difydb
REDIS_HOST=127.0.0.1
REDIS_PORT=6379
REDIS_DB=9
CELERY_BROKER_URL=redis://127.0.0.1:6379/10
VECTOR_STORE=pgvector
PGVECTOR_HOST=127.0.0.1
PGVECTOR_PORT=5432
PGVECTOR_USER=difyuser
PGVECTOR_PASSWORD=${DBPASS}
PGVECTOR_DATABASE=difydb
STORAGE_TYPE=opendal
OPENDAL_SCHEME=fs
OPENDAL_FS_ROOT=${D}/storage
PLUGIN_DAEMON_URL=http://127.0.0.1:8217
PLUGIN_DAEMON_KEY=${PLUGINKEY}
INNER_API_KEY_FOR_PLUGIN=${INNERKEY}
CODE_EXECUTION_ENDPOINT=http://127.0.0.1:8218
CODE_EXECUTION_API_KEY=${SANDBOXKEY}
MAIL_TYPE=smtp
MAIL_DEFAULT_SEND_FROM=dify@${PRIMARY}
SMTP_SERVER=127.0.0.1
SMTP_PORT=25
SMTP_USE_TLS=false
CHECK_UPDATE_URL=
EOF
cat > $D/env.web << EOF
DEPLOY_ENV=PRODUCTION
CONSOLE_API_URL=${URL}
APP_API_URL=${URL}
CONSOLE_WEB_URL=${URL}
MARKETPLACE_API_URL=https://marketplace.dify.ai
MARKETPLACE_URL=https://marketplace.dify.ai
TEXT_GENERATION_TIMEOUT_MS=60000
EOF
# Local runtime: the plugins (marketplace) get a venv each, by the uv of $L/plugin/venv
cat > $D/env.plugin << EOF
SERVER_PORT=8217
SERVER_KEY=${PLUGINKEY}
DIFY_INNER_API_URL=http://127.0.0.1:8215
DIFY_INNER_API_KEY=${INNERKEY}
DB_TYPE=postgresql
DB_HOST=127.0.0.1
DB_PORT=5432
DB_USERNAME=difyuser
DB_PASSWORD=${DBPASS}
DB_DATABASE=difyplugindb
REDIS_HOST=127.0.0.1
REDIS_PORT=6379
REDIS_DB=9
PLATFORM=local
PLUGIN_REMOTE_INSTALLING_ENABLED=false
PLUGIN_REMOTE_INSTALLING_HOST=127.0.0.1
PLUGIN_REMOTE_INSTALLING_PORT=5003
PLUGIN_STORAGE_TYPE=local
PLUGIN_STORAGE_LOCAL_ROOT=${D}/plugin/storage
PLUGIN_INSTALLED_PATH=plugin
PLUGIN_WORKING_PATH=${D}/plugin/cwd
PYTHON_INTERPRETER_PATH=${L}/plugin/venv/bin/python
UV_PATH=${L}/plugin/venv/bin/uv
TIKTOKEN_CACHE_DIR=${L}/plugin/tiktoken
FORCE_VERIFYING_SIGNATURE=true
EOF
echo "API_KEY=${SANDBOXKEY}" > $D/env.sandbox
sed -e "s|^  port: .*|  port: 8218|; s|^  key: .*|  key: ${SANDBOXKEY}|; s|^  debug: .*|  debug: False|; s|^python_path: .*|python_path: /usr/bin/python3|; s|^log_path: .*|log_path: \"${D}/sandbox-logs\"|; s|^enable_network: .*|enable_network: False|" \
	$L/sandbox/conf/config.yaml.default > $D/sandbox.yaml
chmod 600 $D/env $D/env.web $D/env.plugin $D/env.sandbox $D/sandbox.yaml
chown -R admin:admin $D
chown root:root $D/sandbox.yaml $D/env.sandbox $D/sandbox-logs

# Migrations (MIGRATION_ENABLED of api/docker/entrypoint.sh)
su -s /bin/sh admin -c "set -a; . $D/env; set +a; cd $L/api; .venv/bin/flask upgrade-db" > $D/migrate.log 2>&1 || echo "dify: migrations failed, see $D/migrate.log"
# Plugin daemon tables (commandline migrate of its image)
su -s /bin/sh admin -c "set -a; . $D/env.plugin; set +a; $L/bin/plugin-commandline migrate" >> $D/migrate.log 2>&1 || echo "dify: plugin migrations failed, see $D/migrate.log"
systemctl reset-failed $SERVICES 2> /dev/null
systemctl start $SERVICES
systemctl enable $SERVICES

# The admin (setup page of a first start)
for I in $(seq 60); do
	curl -sf -o /dev/null http://127.0.0.1:8215/health && break
	sleep 2
done
curl -s -o $D/setup.log -w "%{http_code}" -X POST -H "Content-Type: application/json" \
	-d "{\"email\":\"${EMAIL}\",\"name\":\"Admin\",\"password\":\"${PASSWD}\",\"language\":\"en-US\"}" http://127.0.0.1:8215/console/api/setup | grep -q "^20" || echo "dify: setup failed, see $D/setup.log"

echo "{\"email\":\"${EMAIL}\", \"password\":\"${PASSWD}\", \"dbname\":\"difydb\", \"dbuser\":\"difyuser\", \"dbpass\":\"${DBPASS}\"}" > /disk/admin/modules/_config_/dify.json
chown admin:admin /disk/admin/modules/_config_/dify.json

# Automatic login of the admin: the console sends the password base64-encoded (no placeholder for mod_app to swap).
# /_dflogin.php (the homepage, Apache config of the json) logs in through the console API when mod_app has set Remote-User
# (the admin only) and gives its cookies (__Host-access_token, refresh, csrf) to the browser
cat > $D/dflogin.php << 'PHPEOF'
<?php
header("Cache-Control: no-store");
$config = json_decode(@file_get_contents("/disk/admin/modules/_config_/dify.json"), true);
if (empty($_SERVER["HTTP_REMOTE_USER"]) || empty($config["email"]) || empty($config["password"])) {
	header("Location: /");
	exit;
}
// This page isn't proxied: a hibernated Dify gets no 503 wake from Apache. The starting page of the wake chain (as its
// ErrorDocument) wakes it and reloads this page every 3 s until it is ready
$ch = curl_init("http://127.0.0.1:8215/console/api/system-features");
curl_setopt_array($ch, [CURLOPT_RETURNTRANSFER => true, CURLOPT_TIMEOUT => 3]);
curl_exec($ch);
if (curl_getinfo($ch, CURLINFO_RESPONSE_CODE) != 200) {
	$_GET["m"] = "dify";
	$_SERVER["REDIRECT_STATUS"] = "503";
	include "/usr/local/modules/apache2/pages/starting.php";
	exit;
}
$ch = curl_init("http://127.0.0.1:8215/console/api/login");
curl_setopt_array($ch, [
	CURLOPT_RETURNTRANSFER => true,
	CURLOPT_HEADER => true,
	CURLOPT_POST => true,
	CURLOPT_POSTFIELDS => json_encode(["email" => $config["email"], "password" => base64_encode($config["password"]), "remember_me" => true]),
	CURLOPT_HTTPHEADER => ["Host: " . $_SERVER["HTTP_HOST"], "Content-Type: application/json"],
	CURLOPT_TIMEOUT => 20,
]);
$response = curl_exec($ch);
foreach (explode("\r\n", substr($response, 0, curl_getinfo($ch, CURLINFO_HEADER_SIZE))) as $line)
	if (stripos($line, "Set-Cookie:") === 0)
		header($line, false);
header("Location: /apps");
PHPEOF
chown root:root $D/dflogin.php
chmod 644 $D/dflogin.php

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
