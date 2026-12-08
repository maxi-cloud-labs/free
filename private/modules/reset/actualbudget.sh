#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset actualbudget##################"
systemctl stop actualbudget.service
rm -rf /disk/admin/modules/actualbudget
mkdir -p /disk/admin/modules/actualbudget
chown -R admin:admin /disk/admin/modules/actualbudget
systemctl start actualbudget.service
systemctl enable actualbudget.service

# The server password (bootstrap page of a first start); one password, no accounts
PASSWD=$(pwgen -s 16 1)
for I in $(seq 60); do
	curl -sf -o /dev/null http://127.0.0.1:8141/account/needs-bootstrap && break
	sleep 1
done
curl -s -X POST -H "Content-Type: application/json" -d "{\"password\":\"${PASSWD}\"}" http://127.0.0.1:8141/account/bootstrap | grep -q '"ok"' || echo "actualbudget: bootstrap failed"
echo "{\"password\":\"${PASSWD}\"}" > /disk/admin/modules/_config_/actualbudget.json
chown admin:admin /disk/admin/modules/_config_/actualbudget.json

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
