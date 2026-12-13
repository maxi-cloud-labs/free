#!/bin/sh

if [ "$(id -u)" = "0" ]; then
	echo "You should not be root"
	exit 0
fi

echo "#Create user portainer##################"
PORT=8115
URL="http://localhost:$PORT"
TIMEOUT=20
while [ $TIMEOUT -gt 0 ]; do
	sleep 3
	TIMEOUT=$((TIMEOUT - 1))
	[ $TIMEOUT -eq 0 ] && echo "Timeout port waiting for portainer" && exit
	nc -z localhost $PORT 2> /dev/null
	if [ $? = 0 ]; then
		break
	fi
done
TIMEOUT=20
while [ $TIMEOUT -gt 0 ]; do
	sleep 3
	TIMEOUT=$((TIMEOUT - 1))
	[ $TIMEOUT -eq 0 ] && echo "Timeout api waiting for portainer" && exit
	STATUS=`curl -s -o /dev/null -w "%{http_code}" "$URL/api/system/status"`
	if [ $STATUS = 200 ]; then
		break
	fi
done
echo "Doing portainer user"

CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
PASSWD=$(pwgen -s -B -c -y -n -r "\"\!\'\`\$@~#%^&*()+={[}]|:;<>?/" 12 1)
data="{\"Username\":\"${CLOUDNAME}\", \"Password\":\"${PASSWD}\"}"
curl -sS -X POST "${URL}/api/users/admin/init" -H "Content-Type: application/json" -d "$data" | grep -q '"Username"' || echo "portainer: admin init failed"
# The local docker (socket of the docker module, admin is in the docker group): no environment wizard after the login
JWT=$(curl -sS -X POST "${URL}/api/auth" -H "Content-Type: application/json" -d "$data" | jq -r .jwt)
curl -sS -o /dev/null -X POST "${URL}/api/endpoints" -H "Authorization: Bearer ${JWT}" -F Name=local -F EndpointCreationType=1

echo "{\"username\":\"${CLOUDNAME}\", \"password\":\"${PASSWD}\"}" > /disk/admin/modules/_config_/portainer.json

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 -user.sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
