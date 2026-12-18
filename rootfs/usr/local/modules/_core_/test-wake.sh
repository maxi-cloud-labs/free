#!/bin/sh

# QA: time how long each web module takes from cold to a real page at https://<cloud>.maxi.cloud/m/<module>
# The curl runs from the board (127.0.0.1, no fail2ban risk) with a jwt cookie, so Apache2 lets it reach the
# module and starting.php wakes it up (503 wake chain). helper.sh -S then suspends everything before the next one

helper() {
echo "*******************************************************"
echo "Usage for test-wake [-h -t seconds] [module ...]"
echo "h:	Print this usage and exit"
echo "t:	Timeout per module in seconds (default 300)"
echo "Without module, every web module of modulesdefault.json is tested"
echo "Results: /var/log/_core_/wake.csv (date;module;type;seconds;http;state)"
exit 0
}

J=/usr/local/modules/_core_/web/assets/modulesdefault.json
HELPER=/usr/local/modules/_core_/helper.sh
CSV=/var/log/_core_/wake.csv
TIMEOUT=300
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
while getopts ht:u: opt; do
	case "$opt" in
		h) helper;;
		t) TIMEOUT=$OPTARG;;
		*) helper;;
	esac
done
shift $((OPTIND -1))

case "$TIMEOUT" in ""|*[!0-9]*) echo "Bad timeout"; exit 1;; esac

CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
case "$CLOUDNAME" in ""|null|*[!a-z0-9_-]*) echo "Bad cloudname"; exit 1;; esac
HOST="$CLOUDNAME.maxi.cloud"

if [ -z "$PASSWORD" ]; then
	printf "Password for %s: " "$CLOUDNAME"
	stty -echo; read -r PASSWORD; stty echo; echo
fi

TMP=$(mktemp -d) || exit 1
trap 'rm -rf "$TMP"' EXIT INT TERM
JAR="$TMP/jar"
BODY="$TMP/body"

# Every host (the cloud, then the module subdomain after the /m/ redirect) goes to the local Apache2, same port, same SNI
CURL="curl -s --connect-to ::127.0.0.1: -b $JAR -c $JAR"

# Sign in, then /token sets the jwt cookie on the cloud domain
jq -n --arg u "$CLOUDNAME" --arg p "$PASSWORD" '{username: $u, password: $p}' > "$TMP/login"
CODE=$($CURL -o /dev/null -w "%{http_code}" -H "Content-Type: application/json" --data-binary "@$TMP/login" "https://$HOST/_app_/auth/sign-in/username")
rm -f "$TMP/login"
[ "$CODE" = "200" ] || { echo "Sign-in failed ($CODE)"; exit 1; }
$CURL -o /dev/null "https://$HOST/_app_/auth/token"
grep -q "jwt" "$JAR" || { echo "No jwt cookie (2FA?)"; exit 1; }

if [ $# -gt 0 ]; then
	MODULES="$*"
else
	MODULES=$(jq -r 'to_entries[] | select(.value.web == true) | .key' "$J")
fi

mkdir -p "$(dirname "$CSV")"
[ -f "$CSV" ] || echo "date;module;type;seconds;http;state" > "$CSV"

# Units of a module: fc-<module> for a container, its services for a suspendable one, none otherwise
units() {
	case "$2" in
		container) echo "fc-$1";;
		service) jq -r --arg m "$1" '.[$m].services // [] | .[]' "$J";;
	esac
}

# force-suspend is asynchronous and dropped while an idle check runs: resend it until the units are stopped (60 s max)
suspend() {
	I=0
	while [ $I -lt 60 ]; do
		[ $((I % 10)) -eq 0 ] && $HELPER -S > /dev/null
		ACTIVE=""
		for U in $(units "$1" "$2"); do systemctl -q is-active "$U" && ACTIVE=1; done
		[ -z "$ACTIVE" ] && return
		sleep 1
		I=$((I + 1))
	done
	echo "$1: still running after helper.sh -S"
}

# Start from a clean board
$HELPER -S > /dev/null
sleep 5

for M in $MODULES; do
	case "$M" in *[!a-z0-9_]*) echo "Bad module $M"; continue;; esac
	TYPE=$(jq -r --arg m "$M" '.[$m] | if .suspendNever then "always" elif .container then "container" elif (.services // []) != [] then "service" else "always" end' "$J")
	WARM=""
	for U in $(units "$M" "$TYPE"); do systemctl -q is-active "$U" && WARM=1; done
	[ -n "$WARM" ] && suspend "$M" "$TYPE"
	START=$(date +%s.%N)
	STATE=timeout
	# 000 (no answer), 502/504 (proxy) and 503 (starting.php) mean not started yet. Each 503 resends the wake, as the browser does
	while :; do
		CODE=$($CURL -L --max-redirs 5 -m 10 -o "$BODY" -w "%{http_code}" "https://$HOST/m/$M")
		case "$CODE" in
			000|502|503|504) ;;
			*) STATE=ok; break;;
		esac
		[ $(($(date +%s) - ${START%.*})) -ge "$TIMEOUT" ] && break
		sleep 1
	done
	SECONDS_=$(echo "$(date +%s.%N) $START" | awk '{printf "%.1f", $1 - $2}')
	grep -q 'has been disabled' "$BODY" 2>/dev/null && STATE=disabled
	[ "$STATE" = "ok" ] && [ "$CODE" -ge 400 ] && STATE=error
	echo "$(date +%Y-%m-%dT%H:%M:%S);$M;$TYPE;$SECONDS_;$CODE;$STATE" | tee -a "$CSV"
	suspend "$M" "$TYPE"
done
