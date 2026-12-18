#!/bin/sh

if [ "$(id -u)" = "0" ]; then
	echo "You should not be root"
	exit 0
fi

echo "#Create prowlarr settings##################"
PORT=9696
URL="http://localhost:$PORT"
TIMEOUT=20
while [ $TIMEOUT -gt 0 ]; do
	sleep 3
	TIMEOUT=$((TIMEOUT - 1))
	[ $TIMEOUT -eq 0 ] && echo "Timeout port waiting for prowlarr" && exit
	nc -z localhost $PORT 2> /dev/null
	if [ $? = 0 ]; then
		break
	fi
done
TIMEOUT=20
while [ $TIMEOUT -gt 0 ]; do
	sleep 3
	TIMEOUT=$((TIMEOUT - 1))
	[ $TIMEOUT -eq 0 ] && echo "Timeout api waiting for prowlarr" && exit
	STATUS=`curl -s -o /dev/null -w "%{http_code}" "$URL"`
	if [ $STATUS = 200 ]; then
		break
	fi
done
echo "Doing prowlarr settings"

PASSWD=`jq -r .password /disk/admin/modules/_config_/qbittorrent.json`
APIKEY=`jq -r .apikey /disk/admin/modules/_config_/prowlarr.json`
DATA="{ \"name\": \"qBittorrent\", \"enable\": true, \"implementation\": \"QBittorrent\", \"implementationName\": \"qBittorrent\", \"configContract\": \"QBittorrentSettings\", \"protocol\": \"torrent\", \"priority\": 25, \"tags\": [], \"presets\": [], \"categories\": [], \"fields\": [ { \"name\": \"host\", \"value\": \"localhost\" }, { \"name\": \"port\", \"value\": 8109 }, { \"name\": \"useSsl\", \"value\": false }, { \"name\": \"username\", \"value\": \"admin\" }, { \"name\": \"password\", \"value\": \"${PASSWD}\" }, { \"name\": \"category\", \"value\": \"prowlarr\" }, { \"name\": \"initialState\", \"value\": 2 }, { \"name\": \"sequentialOrder\", \"value\": false }, { \"name\": \"firstAndLast\", \"value\": false }, { \"name\": \"contentLayout\", \"value\": 0 } ]}"
response=`curl -sS -X POST "$URL/api/v1/downloadclient" -H "X-Api-Key: $APIKEY" -H "Content-Type: application/json" -d "$DATA"`
#echo $response

# The apps already set up (each one adds itself at its reset, prowlarr is one of its dependencies). Prowlarr tests the
# connection: a stopped (idle) app is started, stopped again by better-auth once idle
addApp() {
	M=$(echo "$1" | tr '[:upper:]' '[:lower:]')
	C=/disk/admin/modules/_config_/$M.json
	[ -f $C ] || return
	AK=`jq -r .apikey $C`
	systemctl start $M.service
	for I in $(seq 60); do
		[ "$(curl -s -o /dev/null -w "%{http_code}" -H "X-Api-Key: $AK" http://localhost:$2/api/$3/system/status)" = "200" ] && break
		[ $I -eq 60 ] && echo "prowlarr: no answer of $M"
		sleep 2
	done
	DATA="{ \"name\":\"$1\", \"implementation\":\"$1\", \"configContract\":\"${1}Settings\", \"fields\":[ { \"name\":\"baseUrl\", \"value\":\"http://localhost:$2\" }, { \"name\":\"apiKey\", \"value\":\"$AK\" }, { \"name\":\"syncLevel\", \"value\":\"fullSync\" } ], \"syncLevel\":\"fullSync\", \"enabled\":true }"
	response=`curl -sS -X POST "$URL/api/v1/applications" -H "X-Api-Key: $APIKEY" -H "Content-Type: application/json" -d "$DATA"`
#	echo $response
}
addApp "Lidarr" 8686 v1
addApp "Radarr" 7878 v3
addApp "Sonarr" 8989 v3
addApp "Whisparr" 6969 v3

DATA="{ \"name\": \"YTS\", \"enable\": true, \"protocol\": \"torrent\", \"priority\": 25, \"appProfileId\": 1, \"fields\": [ { \"name\": \"definitionFile\", \"value\": \"yts\" } ], \"implementationName\": \"Cardigann\", \"implementation\": \"Cardigann\", \"configContract\": \"CardigannSettings\", \"tags\": [] }"
response=`curl -sS -X POST "$URL/api/v1/indexer" -H "X-Api-Key: $APIKEY" -H "Content-Type: application/json" -d "$DATA"`
#echo $response

DATA="{ \"name\": \"EZTV\", \"enable\": true, \"protocol\": \"torrent\", \"priority\": 25, \"appProfileId\": 1, \"fields\": [ { \"name\": \"definitionFile\", \"value\": \"eztv\" } ], \"implementationName\": \"Cardigann\", \"implementation\": \"Cardigann\", \"configContract\": \"CardigannSettings\", \"tags\": [] }"
response=`curl -sS -X POST "$URL/api/v1/indexer" -H "X-Api-Key: $APIKEY" -H "Content-Type: application/json" -d "$DATA"`
#echo $response

# FlareSolverr (dependencies) as indexer proxy, used by the indexers with the tag "flaresolverr" (the ones behind Cloudflare)
FS="http://127.0.0.1:8235"
for I in $(seq 60); do
	curl -s $FS/ | grep -q "ready" && break
	[ $I -eq 60 ] && echo "prowlarr: no answer of flaresolverr"
	sleep 2
done
TAG=$(curl -s -H "X-Api-Key: $APIKEY" $URL/api/v1/tag | jq -r '.[] | select(.label == "flaresolverr") | .id')
[ -n "$TAG" ] || TAG=$(curl -s -X POST -H "X-Api-Key: $APIKEY" -H "Content-Type: application/json" -d '{"label":"flaresolverr"}' $URL/api/v1/tag | jq -r .id)
for ID in $(curl -s -H "X-Api-Key: $APIKEY" $URL/api/v1/indexerProxy | jq -r '.[] | select(.implementation == "FlareSolverr") | .id'); do
	curl -s -o /dev/null -X DELETE -H "X-Api-Key: $APIKEY" $URL/api/v1/indexerProxy/$ID
done
jq -n --arg url "$FS/" --argjson tag "$TAG" '{name: "FlareSolverr", implementation: "FlareSolverr", configContract: "FlareSolverrSettings",
	fields: [{name: "host", value: $url}, {name: "requestTimeout", value: 60}], tags: [$tag]}' \
	| curl -s -o /dev/null -w "%{http_code}" -X POST -H "X-Api-Key: $APIKEY" -H "Content-Type: application/json" -d @- $URL/api/v1/indexerProxy | grep -q "^20" \
	|| echo "prowlarr: flaresolverr proxy not added"

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 -user.sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
