#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Create user jellyfin##################"
PORT=8096
URL="http://127.0.0.1:$PORT"
# Ready when the public info answers in JSON (before, the port answers HTML "server is starting" pages)
for I in $(seq 120); do
	curl -sf "$URL/System/Info/Public" 2> /dev/null | jq -e ".Version" > /dev/null 2>&1 && break
	[ $I -eq 120 ] && echo "Timeout waiting for jellyfin" && exit
	sleep 2
done
echo "Doing jellyfin user"

CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
PASSWD=$(pwgen -s -B -c -y -n -r "\"\!\'\`\$@~#%^&*()+={[}]|:;<>?/" 12 1)

# Jellyfin (10.10.7 here) reads the client only from "Authorization: MediaBrowser ...", no more X-Emby-Authorization/X-Emby-Token
AUTH='MediaBrowser Client="Maxi", Device="Linux", DeviceId="maxi-reset", Version="1.0.0"'
curl -sS -X POST "$URL/Startup/Configuration" -H "Content-Type: application/json" -d '{"UICulture":"en-US", "MetadataCountryCode":"US", "PreferredMetadataLanguage":"en"}'
curl -sS -o /dev/null "$URL/Startup/FirstUser"
jq -n --arg u "$CLOUDNAME" --arg p "$PASSWD" '{Name: $u, Password: $p}' | curl -sS -X POST "$URL/Startup/User" -H "Content-Type: application/json" -d @-
curl -sS -X POST "$URL/Startup/Complete"

TOKEN=$(jq -n --arg u "$CLOUDNAME" --arg p "$PASSWD" '{Username: $u, Pw: $p}' | curl -sS -X POST "$URL/Users/AuthenticateByName" -H "Content-Type: application/json" -H "Authorization: $AUTH" -d @- | jq -r ".AccessToken")
curl -sS -X POST "$URL/Auth/Keys?App=ApiKey" -H "Authorization: $AUTH, Token=\"$TOKEN\""
APIKEY=$(curl -sS "$URL/Auth/Keys" -H "Authorization: $AUTH, Token=\"$TOKEN\"" | jq -r ".Items[0].AccessToken // empty")
[ -n "$APIKEY" ] || echo "jellyfin: API key creation failed"

jq -n --arg u "$CLOUDNAME" --arg p "$PASSWD" --arg k "$APIKEY" '{username: $u, password: $p, apikey: $k}' > /disk/admin/modules/_config_/jellyfin.json
chown admin:admin /disk/admin/modules/_config_/jellyfin.json

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 -user.sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
