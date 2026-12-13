#!/bin/sh

if [ "m`id -u`" != "m0" ]; then
	echo "You need to be root"
	exit 0
fi

MODULES=/usr/local/modules/_core_/web/assets/modulesdefault.json

helper() {
echo "*******************************************************"
echo "Usage for hibernation [-h -s -w] module | -S seconds module..."
echo "h:	Print this usage and exit"
echo "s:	Stop"
echo "S n:	Stop the modules given idle for more than n seconds"
echo "w:	Wake"
exit 0
}

services() {
	jq -r --arg m "$1" '.[$m].services // [] | .[]' $MODULES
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

# better-auth decides which modules hibernate (hibernation, noSuspend, dependencies of a running module)
# Stop those idle for IDLE seconds, no request in their Apache2 log and no open connection to their ports
if [ $ACTION = "autosuspend" ]; then
	case "$IDLE" in ""|*[!0-9]*) echo "Bad seconds"; exit 1;; esac
	for M in "$@"; do
		case "$M" in ""|*[!a-z0-9_]*) continue;; esac
		# Its reset starts and uses the services for minutes (migrations, admin), before any request in its log
		pgrep -f "/_core_/reset/$M\.sh" > /dev/null && continue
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

MODULE=$1
case "$MODULE" in ""|*[!a-z0-9_]*) echo "Bad module"; exit 1;; esac

if [ $ACTION = "stop" ]; then
	for SV in $(services "$MODULE"); do
		systemctl stop "$SV.service"
	done
	exit
fi

if [ $ACTION = "wake" ]; then
	for SV in $(services "$MODULE"); do
		systemctl start "$SV.service"
	done
	exit
fi
