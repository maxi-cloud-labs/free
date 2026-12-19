#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset anythingllm##################"
PASSWD=$(pwgen -s -B -c -y -n -r "\"\!\'\`\$@~#%^&*()+={[}]|:;<>?/" 12 1)
SECRET=$(tr -dc 'a-f0-9' < /dev/urandom | head -c 64)
SIG=$(tr -dc 'a-f0-9' < /dev/urandom | head -c 64)
SALT=$(tr -dc 'a-f0-9' < /dev/urandom | head -c 64)
AITOKEN="anythingllm.$(pwgen -s 32 1)"

systemctl stop anythingllm.service anythingllm-collector.service
rm -rf /disk/admin/modules/anythingllm
mkdir -p /disk/admin/modules/anythingllm/storage
# Single user mode protected by AUTH_TOKEN; AnythingLLM rewrites this file from its settings page.
# LLM: the AI proxy of the cloud (route chosen on the AI page), embeddings: the native local model
cat > /disk/admin/modules/anythingllm/env << EOF
SERVER_PORT=8170
COLLECTOR_PORT=8171
STORAGE_DIR="/disk/admin/modules/anythingllm/storage"
JWT_SECRET="${SECRET}"
SIG_KEY="${SIG}"
SIG_SALT="${SALT}"
AUTH_TOKEN="${PASSWD}"
DISABLE_TELEMETRY="true"
LLM_PROVIDER="generic-openai"
GENERIC_OPEN_AI_BASE_PATH="http://127.0.0.1:8091/ai/v1"
GENERIC_OPEN_AI_API_KEY="${AITOKEN}"
GENERIC_OPEN_AI_MODEL_PREF="_chat_"
GENERIC_OPEN_AI_MODEL_TOKEN_LIMIT="128000"
GENERIC_OPEN_AI_MAX_TOKENS="4096"
EOF
chmod 600 /disk/admin/modules/anythingllm/env
echo "{\"password\":\"${PASSWD}\", \"aiToken\":\"${AITOKEN}\"}" > /disk/admin/modules/_config_/anythingllm.json
chown admin:admin /disk/admin/modules/_config_/anythingllm.json
chown -R admin:admin /disk/admin/modules/anythingllm
systemctl start anythingllm-collector.service anythingllm.service
systemctl enable anythingllm-collector.service anythingllm.service

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
