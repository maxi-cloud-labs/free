#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset lobechat##################"
systemctl stop lobechat.service
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
EMAIL="admin@${CLOUDNAME}.maxi.cloud"
PRIMARY="$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json).maxi.cloud"
KEY_VAULTS_SECRET=$(tr -dc 'a-f0-9' < /dev/urandom | head -c 32)
# 32 random bytes (32 hex characters were reported as low-entropy by better-auth)
BETTER_AUTH_SECRET=$(openssl rand -base64 32)
QSTASH_TOKEN=$(tr -dc 'a-f0-9' < /dev/urandom | head -c 32)
DBPASSP=$(pwgen -s -B -c -y -n -r "\"\!\'\`\$@~#%^&*()+={[}]|:;<>?/," 12 1)
AITOKEN="lobechat.$(pwgen -s 32 1)"

export PGPASSWORD=`jq -r .password /disk/admin/modules/_config_/postgresql.json`
su postgres -c "psql" << EOF
DROP DATABASE IF EXISTS lobechatdb;
CREATE DATABASE lobechatdb;
DROP USER IF EXISTS lobechatuser;
CREATE USER lobechatuser WITH ENCRYPTED PASSWORD '${DBPASSP}';
GRANT ALL PRIVILEGES ON DATABASE lobechatdb TO lobechatuser;
\c lobechatdb
GRANT ALL ON SCHEMA public TO lobechatuser;
CREATE EXTENSION vector;
\dx
\q
EOF
unset PGPASSWORD

rm -rf /disk/admin/modules/lobechat
mkdir /disk/admin/modules/lobechat
# DATABASE_DRIVER node: a local PostgreSQL (neon over TLS otherwise); pg_like: no pg_search extension (ParadeDB).
# The OpenAI provider is the AI proxy of the cloud, called by the server (env-configured proxy URLs may be local)
cat > /disk/admin/modules/lobechat/env << EOF
APP_URL=https://lobechat.${PRIMARY}
DATABASE_DRIVER=node
FTS_SEARCH_PROVIDER=pg_like
REDIS_URL=redis://localhost:6379
REDIS_PREFIX=lobechat

SMTP_HOST=${PRIMARY}
SMTP_PORT=465
SMTP_SECURE=false
SMTP_USER=${EMAIL}
SMTP_PASS=demodemo

DATABASE_URL=postgres://lobechatuser:${DBPASSP}@127.0.0.1:5432/lobechatdb?sslmode=disable

KEY_VAULTS_SECRET=${KEY_VAULTS_SECRET}
BETTER_AUTH_SECRET=${BETTER_AUTH_SECRET}
AUTH_SECRET=${BETTER_AUTH_SECRET}
QSTASH_TOKEN=${QSTASH_TOKEN}

OPENAI_API_KEY=${AITOKEN}
OPENAI_PROXY_URL=http://127.0.0.1:8091/ai/v1
OPENAI_MODEL_LIST=-all,+_chat_,+_codechat_,+_mcp_
DEFAULT_AGENT_CONFIG="model=_chat_;provider=openai"
EOF

chown -R admin:admin /disk/admin/modules/lobechat
# The migrations (db:migrate of package.json)
cd /usr/local/modules/lobechat
su -s /bin/sh admin -c "set -a; . /disk/admin/modules/lobechat/env; set +a; MIGRATION_DB=1 node_modules/.bin/tsx ./scripts/migrateServerDB/index.ts" > /disk/admin/modules/lobechat/migrate.log 2>&1 || echo "lobechat: migrations failed, see /disk/admin/modules/lobechat/migrate.log"

systemctl start lobechat.service
systemctl enable lobechat.service

# The admin account (the sign-up page) through better-auth
PASSWD=$(pwgen -s 16 1)
for I in $(seq 90); do
	curl -s -o /dev/null -f http://127.0.0.1:3210/signin && break
	sleep 2
done
curl -s -X POST http://127.0.0.1:3210/api/auth/sign-up/email -H "Content-Type: application/json" -H "Origin: https://lobechat.${PRIMARY}" \
	-d "{\"email\":\"${EMAIL}\", \"password\":\"${PASSWD}\", \"name\":\"${CLOUDNAME}\"}" | grep -q '"user"' || echo "lobechat: admin sign-up failed"
echo "{\"email\":\"${EMAIL}\", \"password\":\"${PASSWD}\", \"dbname\":\"lobechatdb\", \"dbuser\":\"lobechatuser\", \"dbpass\":\"${DBPASSP}\", \"aiToken\":\"${AITOKEN}\"}" > /disk/admin/modules/_config_/lobechat.json
chown admin:admin /disk/admin/modules/_config_/lobechat.json

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
