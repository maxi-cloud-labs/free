#!/bin/sh

helper() {
echo "*******************************************************"
echo "Usage for setup [-d -h -u u -s 0-1 -t t] name"
echo "d:	Do dependency"
echo "h:	Print this usage and exit"
echo "u u:	Launch as user 0:admin, 1:root, -1:read from json (default)"
echo "s 0-1:	Enable or disable admin in sudoers"
echo "t t:	Set time zone"
echo "c 0-1:	Https certificate 0:copy the image's one, 1:self-signed of the board's IPs"
exit 0
}

# Self-signed (1) or image (0) certificate in /disk/admin/modules/letsencrypt, for setup without Let's Encrypt
certificate() {
	DIR=/disk/admin/modules/letsencrypt
	mkdir -p "$DIR" || exit 1
	if [ "$1" = "1" ]; then
		# Every LAN IPv4 (ethernet, Wi-Fi), not the 169.254.0.1 of the VM taps
		SAN=$(ip -4 -o addr show | awk '$2 != "lo" { split($4, a, "/"); if (a[1] !~ /^169\.254\./) print "IP:" a[1] }' | sort -u | paste -sd, -)
		if [ -z "$SAN" ]; then
			echo "No IP address"
			exit 1
		fi
		CN=${SAN%%,*}
		openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:prime256v1 -nodes -days 3650 -subj "/CN=${CN#IP:}" \
			-addext "subjectAltName=$SAN" -addext "basicConstraints=critical,CA:FALSE" -addext "keyUsage=critical,digitalSignature" \
			-addext "extendedKeyUsage=serverAuth" -keyout "$DIR/privkey.pem.new" -out "$DIR/fullchain.pem.new" || exit 1
		echo "Self certificate created for $SAN"
	else
		cp "$PP/../apache2/self-privkey.pem" "$DIR/privkey.pem.new" || exit 1
		cp "$PP/../apache2/self-fullchain.pem" "$DIR/fullchain.pem.new" || exit 1
	fi
	# Same owner as the certificate written by better-auth during setup, the key private
	chown --reference="$DIR" "$DIR/privkey.pem.new" "$DIR/fullchain.pem.new"
	chmod 600 "$DIR/privkey.pem.new"
	chmod 644 "$DIR/fullchain.pem.new"
	mv "$DIR/privkey.pem.new" "$DIR/privkey.pem" && mv "$DIR/fullchain.pem.new" "$DIR/fullchain.pem"
}

if [ "m`id -u`" != "m0" ]; then
	echo "You need to be root"
	exit 0
fi

USER=-1
SUDOERS=-1
TIMEZONE=
CERTIFICATE=
DEPENDENCIES=0
while getopts dhu:s:t:c: opt
do
	case "$opt" in
		d) DEPENDENCIES=1;;
		h) helper;;
		u) USER=$OPTARG;;
		s) SUDOERS=$OPTARG;;
		t) TIMEZONE=$OPTARG;;
		c) CERTIFICATE=$OPTARG;;
	esac
done

cd `dirname $0`
PP=`pwd`

if [ -n "$CERTIFICATE" ]; then
	certificate "$CERTIFICATE"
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
if [ ! -f "$PP/reset/$NAME.sh" ]; then
	echo "#Doing nothing for $NAME##################"
else
	export RESET_SYNC=1
	START=$(date +%s)
	if [ "$USER" = "1" ]; then
		"$PP/reset/$NAME.sh"
	else
		su admin -c "$PP/reset/$NAME.sh"
	fi
	RET=$?
	# QA/dev: time of each reset (dependencies on their own line), only when the file exists (touch it to enable)
	LOG=/var/log/_core_/reset.csv
	[ -f "$LOG" ] && echo "$(date -Iseconds);$NAME;$(jq -r --arg m "$NAME" '.[$m].version // ""' "$PP/web/assets/modulesmeta.json");$(($(date +%s) - START));$RET" >> "$LOG"
	exit $RET
fi
