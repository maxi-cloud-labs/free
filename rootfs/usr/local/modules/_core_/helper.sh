#!/bin/sh

helper() {
echo "*******************************************************"
echo "Usage for helper [-a -h -l -L -m list -s -S] [action]"
echo "a:	Refresh Apache2"
echo "h:	Print this usage and exit"
echo "l:	List modules with service running"
echo "L:	List all modules"
echo "m m:	List only modules"
echo "s:	Suspend any idle module"
echo "S:	Force suspend all possible modules"
echo "z:	Start setup2"
exit 0
}

# RSS in MB of the processes of the units, child cgroups included (pages shared between processes counted in each)
rss() {
	KB=0
	for U in "$@"; do
		CG=$(systemctl show -P ControlGroup "$U")
		[ -n "$CG" ] || continue
		for P in $(find "/sys/fs/cgroup$CG" -name cgroup.procs -exec cat {} + 2> /dev/null); do
			R=$(awk '/^VmRSS:/ {print $2}' "/proc/$P/status" 2> /dev/null)
			KB=$((KB + ${R:-0}))
		done
	done
	echo $((KB / 1024))
}

ACTION="nothing"
MODULES=
while getopts ahlLm:sSz opt
do
	case "$opt" in
		a) ACTION="refresh-apache2";;
		h) helper;;
		l) ACTION="list";;
		L) ACTION="list-all";;
		m) ACTION="list-all";MODULES=$OPTARG;;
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
	printf "%-20s %-4s %-10s %-14s %-8s %8s\n" "Name" "Web" "Type" "Suspend_when" "State" "RSS(MB)"
	TOTAL=0
	J=/usr/local/modules/_core_/web/assets/modulesdefault.json
	# Kept running (never*): the user's noSuspend, the DNS filter of Settings
	USERMODULES=$(cat /disk/admin/modules/_config_/_modules_.json 2> /dev/null || echo "{}")
	DNS=$(jq -r '.dns // "none"' /disk/admin/modules/_config_/_core_.json 2> /dev/null)
	for M in $(jq -r 'keys[]' "$J"); do
		if [ ! -z "$MODULES" ]; then
			DOIT=0
			case " $MODULES " in
				*" $M "*) DOIT=1;;
			esac
		else
			DOIT=1
		fi
		if [ $DOIT = 1 ]; then
			WEB=$(jq -r --arg m "$M" 'if .[$m].web == true then "web" else "" end' "$J")
			TYPE=$(jq -r --arg m "$M" '.[$m] | if .container then "container" elif (.services // []) != [] then "service" else "" end' "$J")
			SUSPEND=$(jq -r --arg m "$M" --argjson u "$USERMODULES" --arg d "$DNS" 'if .[$m].suspendNever then "never" elif $u[$m].noSuspend == true or $m == $d then "never*" else "idle" end' "$J")
			[ -z "$TYPE" ] && [ "$SUSPEND" != "never" ] && SUSPEND=""
			# Containers run as unit fc-<module>; otherwise check the module's own services
			if [ "$TYPE" = "container" ]; then UNITS="fc-$M"; else UNITS=$(jq -r --arg m "$M" '.[$m].services // [] | .[]' "$J"); fi
			STATE="-"
			for U in $UNITS; do systemctl -q is-active "$U" && STATE=running || { STATE=stopped; break; }; done
			# Memory of the running modules (a module partly started shows the RSS of its running units)
			MB=$(rss $UNITS)
			TOTAL=$((TOTAL + MB))
			[ "$MB" = 0 ] && MB="-"
			if [ $ACTION = "list-all" -o $STATE = "running" ]; then
				printf "%-20s %-4s %-10s %-14s %-8s %8s\n" "$M" "$WEB" "$TYPE" "$SUSPEND" "$STATE" "$MB"
			fi
		fi
	done
	printf "%-20s %-4s %-10s %-14s %-8s %8s\n" "Total" "" "" "" "" "$TOTAL"
elif [ "$ACTION" != "nothing" ]; then
	echo "{\"a\":\"$ACTION\"}" | websocat -1 ws://localhost:8094
fi
