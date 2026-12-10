#!/bin/sh

if [ "m`id -u`" != "m0" ]; then
	echo "You need to be root"
	exit 0
fi

MODULES=/usr/local/modules/_core_/web/assets/modulesdefault.json

helper() {
echo "*******************************************************"
echo "Usage for hibernation [-h -s -w] module | -S seconds [module...]"
echo "h:	Print this usage and exit"
echo "s:	Stop"
echo "S n:	Stop running service idle for more than seconds (only the modules given, if any: better-auth leaves out noSuspend)"
echo "w:	Wake"
exit 0
}

# services module: the systemd services of the module
services() {
	jq -r --arg m "$1" '.[$m].services // [] | .[]' $MODULES
}

# critical module: a module other modules depend on (databases, redis, ...) never hibernates
critical() {
	[ "$(jq -r --arg m "$1" '[.[] | .setupDependencies // [] | .[]] | index($m) != null' $MODULES)" = "true" ]
}

# hibernating module: hibernation true in the json and not critical
hibernating() {
	[ "$(jq -r --arg m "$1" '.[$m].hibernation == true' $MODULES)" = "true" ] && ! critical "$1"
}

ACTION="nothing"
while getopts hsS:w opt; do
	case "$opt" in
		h) helper;;
		s) ACTION="stop";;
		S) ACTION="autosuspend"; IDLE=$OPTARG;;
		w) ACTION="wake";;
	esac
done

shift $((OPTIND -1))
MODULE=$1

# Stop every hibernating module idle for IDLE seconds: no request in its Apache2 log and no open connection to its reverse proxy ports
# The services are disabled (reset.sh: not at boot), the 503 of Apache2 wakes them up (starting.php → { "a":"wake" } → better-auth → hibernation.sh -w)
if [ $ACTION = "autosuspend" ]; then
	case "$IDLE" in ""|*[!0-9]*) echo "Bad seconds"; exit 1;; esac
	ONLY="$*"
	for M in $(jq -r 'to_entries[] | select(.value.hibernation == true) | .key' $MODULES); do
		hibernating "$M" || continue
		[ -z "$ONLY" ] || case " $ONLY " in *" $M "*) ;; *) continue;; esac
		# Its reset starts and uses the services for minutes (migrations, admin), before any request in its log
		pgrep -f "/_core_/reset/$M\.sh" > /dev/null && continue
		ACTIVE=0
		for SV in $(services "$M"); do
			systemctl is-active -q "$SV.service" && ACTIVE=1
		done
		[ $ACTIVE = 1 ] || continue
		LOG="/var/log/apache2/module-$M.log"
		[ -f "$LOG" ] && [ $(($(date +%s) - $(stat -c %Y "$LOG"))) -lt "$IDLE" ] && continue
		BUSY=0
		for PORT in $(jq -r --arg m "$M" '.[$m].reverseProxy // [] | .[].port' $MODULES | sort -u); do
			[ -n "$(ss -Htn state established "( sport = :$PORT )")" ] && BUSY=1
		done
		[ $BUSY = 1 ] && continue
		echo "Stopping idle $M"
		"$0" -s "$M"
	done
	exit
fi

case "$MODULE" in ""|*[!a-z0-9_]*) echo "Bad module"; exit 1;; esac

if [ $ACTION = "stop" ]; then
	if ! hibernating "$MODULE"; then
		echo "$MODULE doesn't hibernate"
		exit 1
	fi
	for SV in $(services "$MODULE"); do
		systemctl stop "$SV.service"
	done
	exit
fi

if [ $ACTION = "wake" ]; then
	if ! hibernating "$MODULE"; then
		echo "$MODULE doesn't hibernate"
		exit 1
	fi
	# In the order of the json (a backend before its web front, for instance)
	for SV in $(services "$MODULE"); do
		systemctl start "$SV.service"
	done
	exit
fi
