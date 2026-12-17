#!/bin/sh

helper() {
echo "*******************************************************"
echo "Usage for setup [-d -h -n dns -R -s 0-1 -S -t t -u u -v] name"
echo "d:	Do dependency"
echo "h:	Print this usage and exit"
echo "n dns:	DNS filter on port 53: none, adguardhome or pihole"
echo "R:	Hard reset"
echo "S:	Called by setup2"
echo "u u:	Launch as user 0:admin, 1:root, -1:read from json (default)"
echo "s 0-1:	Enable or disable admin in sudoers"
echo "t t:	Set time zone"
echo "v:	Apply the VPN client (vpn.sh)"
exit 0
}

if [ "m`id -u`" != "m0" ]; then
	echo "You need to be root"
	exit 0
fi

USER=-1
SUDOERS=-1
TIMEZONE=
DNS=
DEPENDENCIES=0
SETUP=0
HARDRESET=0
VPN=0
while getopts dhn:Rs:St:u:v opt
do
	case "$opt" in
		d) DEPENDENCIES=1;;
		h) helper;;
		n) DNS=$OPTARG;;
		R) HARDRESET=1;;
		s) SUDOERS=$OPTARG;;
		S) SETUP=1;;
		t) TIMEZONE=$OPTARG;;
		u) USER=$OPTARG;;
		v) VPN=1;;
	esac
done

cd `dirname $0`
PP=`pwd`

if [ $HARDRESET = 1 ]; then
	touch /disk/reset.overlay /disk/reset.admin || exit 1
	sync
	systemctl reboot
	exit
fi

if [ $VPN = 1 ]; then
	"$PP/vpn.sh"
	exit
fi

if [ -n "$DNS" ]; then
	"$PP/dns.sh" "$DNS"
	exit
fi

if [ -n "$TIMEZONE" ]; then
	if timedatectl list-timezones | grep -qx "$TIMEZONE"; then
		timedatectl set-timezone -- "$TIMEZONE" || exit 1
	else
		echo "Unknown timezone $TIMEZONE"
		exit 1
	fi
	exit
fi

if [ "$SUDOERS" != "-1" ]; then
	# Only when it changes: deluser fails if admin isn't in the group (first setup)
	if id -nG admin | tr ' ' '\n' | grep -qx sudo; then
		[ "$SUDOERS" = "1" ] || deluser admin sudo
	else
		[ "$SUDOERS" != "1" ] || adduser admin sudo
	fi
	exit
fi

shift $((OPTIND -1))
NAME=$1
case "$NAME" in
	""|*[!a-z0-9_-]*) echo "Invalid name"; exit 1;;
esac
if [ $DEPENDENCIES = 1 ]; then
	LIST2=`jq -r ".\"$NAME\".setupDependencies | join(\" \")" $PP/web/assets/modulesdefault.json 2> /dev/null`
	for tt in $LIST2; do
		ALREADYDONE=`jq -r ".\"$tt\".setupDone" /disk/admin/modules/_config_/_modules_.json 2> /dev/null`
		if [ "$ALREADYDONE" != "true" ]; then
			"$PP/reset.sh" -d "$tt"
		fi
	done
fi
if [ "$USER" = "-1" ]; then
	USER=`jq -r ".\"$NAME\".setupRoot | if . == true then 1 else 0 end" $PP/web/assets/modulesdefault.json 2> /dev/null`
fi
resetModule() {
	if [ "$USER" = "1" ]; then
		"$PP/reset/$NAME.sh"
	else
		su admin -c "$PP/reset/$NAME.sh"
	fi
}

if [ ! -f "$PP/reset/$NAME.sh" ]; then
	echo "#Doing nothing for $NAME##################"
else
	CSV=/var/log/_core_/reset.csv
	START=$(date +%s)
	if [ -f "$CSV" ]; then
		mkdir -p /var/log/_core_/reset
		OUT="/var/log/_core_/reset/$NAME.log"
		resetModule > "$OUT" 2>&1
	else
		resetModule
	fi
	RET=$?
	HIBERNATION=$(jq -r --arg m "$NAME" '.[$m].hibernation == true' "$PP/web/assets/modulesdefault.json")
	# Service(s) of a hibernation module shouldn't start at boot
	if [ "$HIBERNATION" = "true" ]; then
		for SV in $(jq -r --arg m "$NAME" '.[$m].services // [] | .[]' "$PP/web/assets/modulesdefault.json"); do
			systemctl disable -q "$SV.service"
		done
	fi
	if [ -f "$CSV" ]; then
		DURATION=$(($(date +%s) - START))
		cat "$OUT"
		# Stats after a 15s sleep: duration, ret, memory, active/total, output errors
		sleep 15
		ACTIVE=0
		TOTAL=0
		KB=0
		for SV in $(jq -r --arg m "$NAME" '.[$m].services // [] | .[]' "$PP/web/assets/modulesdefault.json"); do
			TOTAL=$((TOTAL + 1))
			systemctl is-active -q "$SV.service" && ACTIVE=$((ACTIVE + 1))
			for P in $(cat "/sys/fs/cgroup$(systemctl show -P ControlGroup "$SV.service")/cgroup.procs" 2>/dev/null); do
				R=$(awk '/^VmRSS:/ { print $2 }' "/proc/$P/status" 2>/dev/null)
				KB=$((KB + ${R:-0}))
			done
		done
		MEM=$((KB / 1024))
		ERRORS=$(grep -ciE "error|fatal|traceback|failed|denied|not found" "$OUT")
		VERSION=$(jq -r --arg m "$NAME" '.[$m].version // ""' "$PP/web/assets/modulesmeta.json")
		echo "$(date -Iseconds);$NAME;$VERSION;$DURATION;$RET;$MEM;$ACTIVE/$TOTAL;$ERRORS" >> "$CSV"
	fi
	# Only from setup2 (-S) for a hibernation module, once its http ports answer (180 s at most): stopped while starting,
	# an app exits in error (OnFailure notification), ignores SIGTERM until the 90 s timeout or leaves a half migrated database
	if [ $SETUP = 1 ] && [ "$HIBERNATION" = "true" ]; then
		PORTS=$(jq -r --arg m "$NAME" '.[$m].reverseProxy // [] | map(select(.type == "http")) | .[].port' "$PP/web/assets/modulesdefault.json" | sort -u)
		I=0
		while [ $I -lt 180 ]; do
			OK=1
			for P in $PORTS; do
				C=$(curl -s -o /dev/null -w "%{http_code}" --max-time 3 "http://localhost:$P/")
				[ "$C" = 000 ] && C=$(curl -sk -o /dev/null -w "%{http_code}" --max-time 3 "https://localhost:$P/")
				case "$C" in 000|502|503|504) OK=0;; esac
			done
			for SV in $(jq -r --arg m "$NAME" '.[$m].services // [] | .[]' "$PP/web/assets/modulesdefault.json"); do
				systemctl is-failed -q "$SV.service" && OK=1
			done
			[ $OK = 1 ] && break
			sleep 2
			I=$((I + 2))
		done
		"$PP/hibernation.sh" -s "$NAME"
	fi
	exit $RET
fi

#Two pieces of code left on the side for prowlarr:

# Wake-up dependencies that hibernate
#HDEPS=$(jq -r --arg m "$NAME" '. as $all | .[$m].setupDependencies // [] | .[] | select($all[.].hibernation == true)' "$PP/web/assets/modulesdefault.json")
#for DEP in $HDEPS; do
#	"$PP/hibernation.sh" -w "$DEP"
#done

#During setup2, hibernates the dependencies that hibernate
#if [ $SETUP = 1 ]; then
#	HDEPS=$(jq -r --arg m "$NAME" '. as $all | .[$m].setupDependencies // [] | .[] | select($all[.].hibernation == true)' "$PP/web/assets/modulesdefault.json")
#	for DEP in $HDEPS; do
#		"$PP/hibernation.sh" -s "$DEP"
#	done
#fi
