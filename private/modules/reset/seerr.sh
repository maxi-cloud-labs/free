#!/bin/sh

if [ "$(id -u)" = "0" ]; then
	echo "You should not be root"
	exit 0
fi

echo "#Reset seerr##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
PRIMARY="${CLOUDNAME}.maxi.cloud"
EMAIL="admin@${PRIMARY}"
D=/disk/admin/modules/seerr
URL="http://127.0.0.1:8234"
COOKIES=$(mktemp)
JSON="Content-Type: application/json"

# waitUrl url: until it answers 200 (2 min)
waitUrl() {
	for I in $(seq 60); do
		[ "$(curl -s -o /dev/null -w "%{http_code}" "$1")" = "200" ] && return 0
		sleep 2
	done
	echo "seerr: no answer of $1"
	return 1
}

systemctl stop seerr.service
rm -rf $D
mkdir -p $D
systemctl reset-failed seerr.service 2> /dev/null
systemctl start seerr.service
systemctl enable seerr.service
# Jellyfin, Radarr and Sonarr hibernate: awake for the setup
systemctl start jellyfin.service radarr.service sonarr.service
waitUrl $URL/api/v1/status || exit 1
waitUrl http://127.0.0.1:8096/System/Info/Public || exit 1

JUSER=$(jq -r .username /disk/admin/modules/_config_/jellyfin.json)
JPASS=$(jq -r .password /disk/admin/modules/_config_/jellyfin.json)
JKEY=$(jq -r .apikey /disk/admin/modules/_config_/jellyfin.json)

# Jellyfin libraries on the root folders of Radarr and Sonarr: a request ends in Jellyfin (none by the Jellyfin reset)
for L in "Movies movies /disk/admin/modules/radarr/downloads" "Shows tvshows /disk/admin/modules/sonarr/downloads"; do
	set -- $L
	curl -s -o /dev/null -G -X POST "http://127.0.0.1:8096/Library/VirtualFolders" -H "Authorization: MediaBrowser Token=\"$JKEY\"" \
		--data-urlencode "name=$1" --data-urlencode "collectionType=$2" --data-urlencode "paths=$3" --data-urlencode "refreshLibrary=true"
done

# Setup wizard: the Jellyfin admin signs in (first user = Seerr admin), with the server of Jellyfin
jq -n --arg u "$JUSER" --arg p "$JPASS" --arg e "$EMAIL" '{username: $u, password: $p, hostname: "127.0.0.1", port: 8096, useSsl: false, urlBase: "", email: $e, serverType: 2}' \
	| curl -s -c $COOKIES -b $COOKIES -o $D/setup.log -w "%{http_code}" -X POST -H "$JSON" -d @- $URL/api/v1/auth/jellyfin | grep -q "^20" \
	|| { echo "seerr: Jellyfin sign-in failed, see $D/setup.log"; rm -f $COOKIES; exit 1; }
curl -s -b $COOKIES -X POST -H "$JSON" -d "{\"applicationUrl\":\"https://seerr.${PRIMARY}\"}" $URL/api/v1/settings/main > /dev/null
# Libraries of Jellyfin, all enabled
for ID in $(curl -s -b $COOKIES -X POST "$URL/api/v1/settings/jellyfin/library/sync" | jq -r '.[]?.id'); do
	curl -s -b $COOKIES -o /dev/null -X PUT -H "$JSON" -d '{"enabled":true}' "$URL/api/v1/settings/jellyfin/library/$ID"
done

# dvr name port module extra: Radarr/Sonarr as default servers, first quality profile, their root folder
dvr() {
	KEY=$(jq -r .apikey /disk/admin/modules/_config_/$3.json)
	PROFILE=$(curl -s -H "X-Api-Key: $KEY" http://127.0.0.1:$2/api/v3/qualityprofile | jq -c '.[0] // empty')
	[ -n "$PROFILE" ] || { echo "seerr: no quality profile of $1"; return 1; }
	jq -n --arg n "$1" --argjson port $2 --arg k "$KEY" --argjson p "$PROFILE" --arg dir "/disk/admin/modules/$3/downloads" --arg url "https://$3.${PRIMARY}" --argjson x "$4" \
		'{name: $n, hostname: "127.0.0.1", port: $port, apiKey: $k, useSsl: false, baseUrl: "", activeProfileId: $p.id, activeProfileName: $p.name,
		activeDirectory: $dir, tags: [], is4k: false, isDefault: true, externalUrl: $url, syncEnabled: true, preventSearch: false, tagRequests: false, overrideRule: []} + $x' \
		| curl -s -b $COOKIES -o /dev/null -w "%{http_code}" -X POST -H "$JSON" -d @- $URL/api/v1/settings/$3 | grep -q "^20" || echo "seerr: $1 not added"
}
dvr Radarr 7878 radarr '{"minimumAvailability": "released"}'
dvr Sonarr 8989 sonarr '{"seriesType": "standard", "animeSeriesType": "anime", "enableSeasonFolders": true, "monitorNewItems": "all"}'
curl -s -b $COOKIES -o /dev/null -X POST $URL/api/v1/settings/initialize
rm -f $COOKIES

# Autologin: the Jellyfin account (login page of Seerr)
jq -n --arg u "$JUSER" --arg p "$JPASS" --arg e "$EMAIL" '{username: $u, password: $p, email: $e}' > /disk/admin/modules/_config_/seerr.json

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
