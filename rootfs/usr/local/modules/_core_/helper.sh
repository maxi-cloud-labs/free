#!/bin/sh

helper() {
echo "*******************************************************"
echo "Usage for helper [-a -h -l -L -s -S] [action]"
echo "a:	Refresh Apache2"
echo "h:	Print this usage and exit"
echo "l:	List web modules with service running"
echo "L:	List all web modules"
echo "s:	Suspend any idle module"
echo "S:	Force suspend all possible modules"
echo "z:	Start setup2"
exit 0
}

ACTION="nothing"
while getopts ahlLsSz opt
do
	case "$opt" in
		a) ACTION="refresh-apache2";;
		h) helper;;
		l) ACTION="list";;
		L) ACTION="list-all";;
		s) ACTION="try-suspend";;
		S) ACTION="force-suspend";;
		z) ACTION="setup2";;
	esac
done

shift $((OPTIND -1))
if [ -n "$1" ]; then
	ACTION="$1"
fi

if [ "$ACTION" = "list" -o "$ACTION" = "list-all" ]; then
    printf "%-20s %-12s %s\n" "Name" "Type" "State"
	J=/usr/local/modules/_core_/web/assets/modulesdefault.json
	for M in $(jq -r 'to_entries[] | select(.value.web == true) | .key' "$J"); do
		TYPE=$(jq -r --arg m "$M" '.[$m] | if .container then "container" elif .hibernation then "hibernation" else "" end' "$J")
		# Containers run as unit fc-<module>; otherwise check the module's own services
		if [ "$TYPE" = "container" ]; then UNITS="fc-$M"; else UNITS=$(jq -r --arg m "$M" '.[$m].services // [] | .[]' "$J"); fi
		STATE="-"
		for U in $UNITS; do systemctl -q is-active "$U" && STATE=running || { STATE=stopped; break; }; done
		if [ $ACTION = "list-all" -o $STATE = "running" ]; then
		    printf "%-20s %-12s %s\n" "$M" "$TYPE" "$STATE"
		fi
	done
elif [ "$ACTION" != "nothing" ]; then
	echo "{\"a\":\"$ACTION\"}" | websocat -1 ws://localhost:8094
fi
