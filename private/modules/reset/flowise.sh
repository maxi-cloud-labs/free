#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset flowise##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
EMAIL="admin@${CLOUDNAME}.maxi.cloud"
# Flowise wants a lower case, an upper case, a digit and a special character
PASSWD="$(pwgen -s -c -n 15 1)#"
systemctl stop flowise.service
rm -rf /disk/admin/modules/flowise
mkdir -p /disk/admin/modules/flowise/logs /disk/admin/modules/flowise/storage
chown -R admin:admin /disk/admin/modules/flowise
systemctl start flowise.service
systemctl enable flowise.service
# The administrator (the organization setup page)
for I in $(seq 60); do
	curl -s -o /dev/null -f http://127.0.0.1:8137/api/v1/ping && break
	sleep 2
done
curl -s -X POST http://127.0.0.1:8137/api/v1/account/register -H "Content-Type: application/json" \
	-d "{\"user\":{\"name\":\"${CLOUDNAME}\",\"email\":\"${EMAIL}\",\"credential\":\"${PASSWD}\"}}" | grep -q "${EMAIL}" || echo "flowise: administrator failed"
echo "{\"username\":\"${CLOUDNAME}\", \"email\":\"${EMAIL}\", \"password\":\"${PASSWD}\"}" > /disk/admin/modules/_config_/flowise.json
chown admin:admin /disk/admin/modules/_config_/flowise.json

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
