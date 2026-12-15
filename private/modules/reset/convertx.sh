#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset convertx##################"
SECRET=$(tr -dc 'a-f0-9' < /dev/urandom | head -c 64)
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
EMAIL="admin@${CLOUDNAME}.maxi.cloud"
PASSWD=$(pwgen -s 16 1)

systemctl stop convertx.service
rm -rf /disk/admin/modules/convertx
mkdir -p /disk/admin/modules/convertx/uploads /disk/admin/modules/convertx/output
echo "JWT_SECRET=${SECRET}" > /disk/admin/modules/convertx/env
chmod 600 /disk/admin/modules/convertx/env
chown -R admin:admin /disk/admin/modules/convertx
systemctl start convertx.service
systemctl enable convertx.service

# The account (registration is only open while there is no user, the page of a first visit)
for I in $(seq 30); do
	curl -s -o /dev/null http://127.0.0.1:8150/login && break
	sleep 1
done
curl -s -o /dev/null -w "%{http_code}" http://127.0.0.1:8150/register --data-urlencode "email=${EMAIL}" --data-urlencode "password=${PASSWD}" | grep -q "^30" || echo "convertx: register failed"
echo "{\"email\":\"${EMAIL}\", \"password\":\"${PASSWD}\"}" > /disk/admin/modules/_config_/convertx.json
chown admin:admin /disk/admin/modules/_config_/convertx.json

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
