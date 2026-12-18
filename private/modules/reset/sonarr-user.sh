#!/bin/sh

if [ "$(id -u)" = "0" ]; then
	echo "You should not be root"
	exit 0
fi

echo "#Create sonarr settings##################"
PORT=8989
URL="http://localhost:$PORT"
TIMEOUT=20
while [ $TIMEOUT -gt 0 ]; do
	sleep 3
	TIMEOUT=$((TIMEOUT - 1))
	[ $TIMEOUT -eq 0 ] && echo "Timeout port waiting for sonarr" && exit
	nc -z localhost $PORT 2> /dev/null
	if [ $? = 0 ]; then
		break
	fi
done
TIMEOUT=20
while [ $TIMEOUT -gt 0 ]; do
	sleep 3
	TIMEOUT=$((TIMEOUT - 1))
	[ $TIMEOUT -eq 0 ] && echo "Timeout api waiting for sonarr" && exit
	STATUS=`curl -s -o /dev/null -w "%{http_code}" "$URL"`
	if [ $STATUS = 200 ]; then
		break
	fi
done
echo "Doing sonarr settings"

PASSWD=`jq -r .password /disk/admin/modules/_config_/qbittorrent.json`
APIKEY=`jq -r .apikey /disk/admin/modules/_config_/sonarr.json`
DATA="{ \"name\":\"qBittorrent\", \"implementation\":\"QBittorrent\", \"configContract\":\"QBittorrentSettings\", \"protocol\":\"torrent\", \"enable\":true, \"priority\":25, \"tags\":[], \"fields\":[ { \"name\":\"host\", \"value\":\"localhost\"}, { \"name\":\"port\", \"value\":8109 }, { \"name\":\"username\", \"value\":\"admin\" }, { \"name\":\"password\", \"value\":\"${PASSWD}\" }, { \"name\": \"initialState\", \"value\": 2 } ], \"enable\":true }"
response=`curl -sS -X POST "$URL/api/v3/downloadclient" -H "X-Api-Key: $APIKEY" -H "Content-Type: application/json" -d "$DATA"`
#echo $response

DATA="{\"path\":\"/disk/admin/modules/sonarr/downloads\"}"
response=`curl -sS -X POST "$URL/api/v3/rootfolder" -H "X-Api-Key: $APIKEY" -H "Content-Type: application/json" -d "$DATA"`
#echo $response

# Prowlarr (dependencies): this app in its applications, replaced (a new API key), the indexers synced to it
PURL="http://localhost:9696"
PKEY=`jq -r .apikey /disk/admin/modules/_config_/prowlarr.json`
for I in $(seq 60); do
	[ "$(curl -s -o /dev/null -w "%{http_code}" -H "X-Api-Key: $PKEY" $PURL/api/v1/system/status)" = "200" ] && break
	[ $I -eq 60 ] && echo "sonarr: no answer of prowlarr"
	sleep 2
done
for ID in $(curl -s -H "X-Api-Key: $PKEY" $PURL/api/v1/applications | jq -r '.[] | select(.implementation == "Sonarr") | .id'); do
	curl -s -o /dev/null -X DELETE -H "X-Api-Key: $PKEY" $PURL/api/v1/applications/$ID
done
DATA="{ \"name\":\"Sonarr\", \"implementation\":\"Sonarr\", \"configContract\":\"SonarrSettings\", \"fields\":[ { \"name\":\"baseUrl\", \"value\":\"http://localhost:8989\" }, { \"name\":\"apiKey\", \"value\":\"$APIKEY\" }, { \"name\":\"syncLevel\", \"value\":\"fullSync\" } ], \"syncLevel\":\"fullSync\", \"enabled\":true }"
curl -s -o /dev/null -w "%{http_code}" -X POST "$PURL/api/v1/applications" -H "X-Api-Key: $PKEY" -H "Content-Type: application/json" -d "$DATA" | grep -q "^20" \
	|| echo "sonarr: not added to prowlarr"

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 -user.sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
