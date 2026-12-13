#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset openviking##################"
AIKEY=$(jq -r ".ai.keys._server_" /disk/admin/modules/_config_/_core_.json)
ROOTKEY=$(pwgen -s 32 1)
D=/disk/admin/modules/openviking

systemctl stop openviking.service
rm -rf $D
mkdir -p $D/data
# ov.conf: server on localhost, api_key auth (root key), data in /disk.
# Models: the VLM through the AI proxy of the cloud (as librechat), embeddings with nomic-embed-text of ollama (as agentzero)
cat > $D/ov.conf << EOF
{
	"server": { "host": "127.0.0.1", "port": 8186, "root_api_key": "${ROOTKEY}" },
	"storage": { "workspace": "$D/data" },
	"log": { "level": "INFO", "output": "stdout" },
	"embedding": {
		"dense": { "provider": "openai", "model": "nomic-embed-text", "api_key": "ollama", "api_base": "http://127.0.0.1:11434/v1", "dimension": 768, "input": "text" }
	},
	"vlm": { "provider": "openai", "model": "default", "api_key": "${AIKEY}", "api_base": "https://aiproxy.maxi.cloud/v1", "temperature": 0.0 }
}
EOF
chmod 600 $D/ov.conf
chown -R admin:admin $D
systemctl start openviking.service
systemctl enable openviking.service

# The root key added by Apache to the requests of the logged-in admin (Remote-User): the Studio connects without a key
echo "RequestHeader set X-API-Key \"${ROOTKEY}\" \"expr=-n req('Remote-User')\"" > $D/apache2.conf
chown root:root $D/apache2.conf
chmod 600 $D/apache2.conf
echo "{\"rootkey\":\"${ROOTKEY}\"}" > /disk/admin/modules/_config_/openviking.json
chown admin:admin /disk/admin/modules/_config_/openviking.json

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
