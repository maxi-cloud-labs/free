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
	LIST2=`jq -r ".\"$NAME\".dependencies // [] | join(\" \")" $PP/web/assets/modulesdefault.json 2> /dev/null`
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

# Wait until the native http ports of the module answer (180 s at most) or one of its services failed
portsWait() {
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
}

if [ ! -f "$PP/reset/$NAME.sh" ]; then
	echo "#Doing nothing for $NAME##################"
else
	# The modules it needs (dependencies), stopped since the boot or idle: started first, as by a wake. better-auth keeps
	# them running while this reset runs
	for DEP in $("$PP/hibernation.sh" -d "$NAME"); do
		if jq -e --arg m "$DEP" '.[$m].container' "$PP/web/assets/modulesdefault.json" > /dev/null; then
			"$PP/container.sh" -w "$DEP"
		else
			"$PP/hibernation.sh" -w "$DEP"
		fi
	done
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
	# Container module: the reset ran the app natively on the host (first start, account...) in /disk/admin/modules/<module>.
	# Once it answers (a first start may still be writing its database), native service stopped, then a new container is
	# created (container.sh -c): in A a gVisor sandbox on the host root running the same services on the same files
	CONTAINER=0
	if jq -e --arg m "$NAME" '.[$m].container' "$PP/web/assets/modulesdefault.json" > /dev/null; then
		CONTAINER=1
		portsWait
		for SV in $(jq -r --arg m "$NAME" '.[$m].services // [] | .[]' "$PP/web/assets/modulesdefault.json"); do
			systemctl stop "$SV.service"
		done
		[ $RET = 0 ] && "$PP/container.sh" -c "$NAME"
	fi
	NEVER=$(jq -r --arg m "$NAME" '.[$m].suspendNever // false' "$PP/web/assets/modulesdefault.json")
	# Service(s) of a module suspended when idle (no suspendNever) don't start at boot: woken by its first request, by a
	# module that needs it, or started by better-auth (the user's noSuspend, the DNS filter)
	if [ "$NEVER" != "true" ]; then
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
	# Only from setup2 (-S) for an idle module, once its http ports answer (180 s at most): stopped while starting,
	# an app exits in error (OnFailure notification), ignores SIGTERM until the 90 s timeout or leaves a half migrated database
	# A new container the same once it answers (its first checkpoint): better-auth suspends nothing during a setup, all the
	# containers created would stay running (8 GB and the swap full after 9 of them on the Pi5)
	if [ $SETUP = 1 ] && [ "$NEVER" != "true" ]; then
		portsWait
		if [ $CONTAINER = 1 ] && [ $RET = 0 ]; then
			"$PP/container.sh" -s "$NAME"
		else
			"$PP/hibernation.sh" -s "$NAME"
		fi
	fi
	exit $RET
fi
