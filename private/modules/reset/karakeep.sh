#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset karakeep##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
SECRET=$(tr -dc 'a-f0-9' < /dev/urandom | head -c 64)
MEILI=$(jq -r .key /disk/admin/modules/_config_/meilisearch.json)
EMAIL="admin@${CLOUDNAME}.maxi.cloud"
PASSWD=$(pwgen -s -B -c -y -n -r "\"\!\'\`\$@~#%^&*()+={[}]|:;<>?/" 12 1)

systemctl stop karakeep.service karakeep-workers.service
rm -rf /disk/admin/modules/karakeep
mkdir -p /disk/admin/modules/karakeep/data
cat > /disk/admin/modules/karakeep/env << EOF
NODE_ENV=production
NEXTAUTH_SECRET=${SECRET}
NEXTAUTH_URL=https://karakeep.${CLOUDNAME}.maxi.cloud
DATA_DIR=/disk/admin/modules/karakeep/data
MEILI_ADDR=http://127.0.0.1:7700
MEILI_MASTER_KEY=${MEILI}
EOF
chmod 600 /disk/admin/modules/karakeep/env
chown -R admin:admin /disk/admin/modules/karakeep
cd /usr/local/modules/karakeep/packages/db
su admin -c "set -a; . /disk/admin/modules/karakeep/env; pnpm migrate" > /tmp/reset-karakeep-$(date +%s).log 2>&1
systemctl start karakeep-workers.service karakeep.service
systemctl enable karakeep-workers.service karakeep.service

# The first account created is the admin: through the sign up API (tRPC, superjson), then sign up is disabled
for i in $(seq 1 120); do
	curl -s -o /dev/null --max-time 2 http://127.0.0.1:8172/signin && break
	sleep 1
done
jq -n --arg n "${CLOUDNAME}" --arg e "${EMAIL}" --arg p "${PASSWD}" '{ "0": { json: { name:$n, email:$e, password:$p, confirmPassword:$p } } }' | \
	curl -s -X POST -H "Content-Type: application/json" --data-binary @- "http://127.0.0.1:8172/api/trpc/users.create?batch=1" | grep -q '"role":"admin"' || echo "Karakeep admin not created"
echo "DISABLE_SIGNUPS=true" >> /disk/admin/modules/karakeep/env
systemctl restart karakeep.service
echo "{\"email\":\"${EMAIL}\", \"password\":\"${PASSWD}\"}" > /disk/admin/modules/_config_/karakeep.json
chown admin:admin /disk/admin/modules/_config_/karakeep.json

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
