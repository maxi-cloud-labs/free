#!/bin/sh

if [ "$(id -u)" = "0" ]; then
	echo "You should not be root"
	exit 0
fi

echo "#Reset flaresolverr##################"
D=/disk/admin/modules/flaresolverr
URL="http://127.0.0.1:8235"
P="http://127.0.0.1:9696"

systemctl stop flaresolverr.service
rm -rf $D
mkdir -p $D
# Patched in place by undetected_chromedriver (sed of install/flaresolverr.sh)
cp /usr/bin/chromedriver $D/chromedriver
systemctl reset-failed flaresolverr.service 2> /dev/null
systemctl start flaresolverr.service
systemctl enable flaresolverr.service
for I in $(seq 60); do
	curl -s $URL/ | grep -q "ready" && break
	[ $I -eq 60 ] && echo "flaresolverr: no answer"
	sleep 2
done

# Prowlarr: FlareSolverr as indexer proxy, used by the indexers with the tag "flaresolverr" (the ones behind Cloudflare)
systemctl start prowlarr.service
KEY=$(jq -r .apikey /disk/admin/modules/_config_/prowlarr.json)
for I in $(seq 60); do
	[ "$(curl -s -o /dev/null -w "%{http_code}" -H "X-Api-Key: $KEY" $P/api/v1/system/status)" = "200" ] && break
	[ $I -eq 60 ] && echo "flaresolverr: no answer of prowlarr"
	sleep 2
done
TAG=$(curl -s -H "X-Api-Key: $KEY" $P/api/v1/tag | jq -r '.[] | select(.label == "flaresolverr") | .id')
[ -n "$TAG" ] || TAG=$(curl -s -X POST -H "X-Api-Key: $KEY" -H "Content-Type: application/json" -d '{"label":"flaresolverr"}' $P/api/v1/tag | jq -r .id)
for ID in $(curl -s -H "X-Api-Key: $KEY" $P/api/v1/indexerProxy | jq -r '.[] | select(.implementation == "FlareSolverr") | .id'); do
	curl -s -o /dev/null -X DELETE -H "X-Api-Key: $KEY" $P/api/v1/indexerProxy/$ID
done
jq -n --arg url "$URL/" --argjson tag "$TAG" '{name: "FlareSolverr", implementation: "FlareSolverr", configContract: "FlareSolverrSettings",
	fields: [{name: "host", value: $url}, {name: "requestTimeout", value: 60}], tags: [$tag]}' \
	| curl -s -o /dev/null -w "%{http_code}" -X POST -H "X-Api-Key: $KEY" -H "Content-Type: application/json" -d @- $P/api/v1/indexerProxy | grep -q "^20" \
	|| echo "flaresolverr: proxy not added to prowlarr"

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
