#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset beszel##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
EMAIL="admin@${CLOUDNAME}.maxi.cloud"
PASSWD=$(pwgen -s -B -c -y -n -r "\"\!\'\`\$@~#%^&*()+={[}]|:;<>?/" 12 1)

systemctl stop beszel.service beszelagent.service
rm -rf /disk/admin/modules/beszel
mkdir -p /disk/admin/modules/beszel
# The first user of the app and the superuser of PocketBase (/_/), made by the first start (initial-settings migration)
printf 'USER_EMAIL=%s\nUSER_PASSWORD=%s\n' "${EMAIL}" "${PASSWD}" > /disk/admin/modules/beszel/env
chmod 600 /disk/admin/modules/beszel/env
chown -R admin:admin /disk/admin/modules/beszel
echo "{\"email\":\"${EMAIL}\", \"password\":\"${PASSWD}\"}" > /disk/admin/modules/_config_/beszel.json
chown admin:admin /disk/admin/modules/_config_/beszel.json
systemctl start beszel.service
systemctl enable beszel.service

# The agent of this system, on 127.0.0.1 only: its KEY is the public key of the hub, then the system is added for the user
for I in $(seq 60); do
	curl -s -o /dev/null -f http://127.0.0.1:8131/api/health && break
	sleep 1
done
AUTH=$(jq -n --arg e "${EMAIL}" --arg p "${PASSWD}" '{identity:$e, password:$p}' | curl -s -H "Content-Type: application/json" -d @- http://127.0.0.1:8131/api/collections/users/auth-with-password)
TOKEN=$(echo "$AUTH" | jq -r ".token // empty")
USERID=$(echo "$AUTH" | jq -r ".record.id // empty")
KEY=$(curl -s -H "Authorization: ${TOKEN}" http://127.0.0.1:8131/api/beszel/getkey | jq -r ".key // empty")
[ -n "$KEY" ] || echo "beszel: no hub key"
mkdir -p /disk/admin/modules/beszel/agent
printf 'KEY=%s\nLISTEN=127.0.0.1:45876\nDATA_DIR=/disk/admin/modules/beszel/agent\n' "${KEY}" > /disk/admin/modules/beszel/agent.env
chown -R admin:admin /disk/admin/modules/beszel/agent /disk/admin/modules/beszel/agent.env
systemctl start beszelagent.service
systemctl enable beszelagent.service
jq -n --arg n "${CLOUDNAME}" --arg u "${USERID}" '{name:$n, host:"127.0.0.1", port:"45876", users:[$u]}' | \
	curl -s -o /dev/null -w "%{http_code}" -H "Authorization: ${TOKEN}" -H "Content-Type: application/json" -d @- http://127.0.0.1:8131/api/collections/systems/records | \
	grep -q "^200" || echo "beszel: adding the system failed"

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
