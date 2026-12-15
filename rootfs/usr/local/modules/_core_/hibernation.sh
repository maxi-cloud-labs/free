#!/bin/sh

if [ "m`id -u`" != "m0" ]; then
	echo "You need to be root"
	exit 0
fi

MODULES=/usr/local/modules/_core_/web/assets/modulesdefault.json

helper() {
echo "*******************************************************"
echo "Usage for hibernation [-h -s -w] module"
echo "h:	Print this usage and exit"
echo "s:	Stop"
echo "w:	Wake"
exit 0
}

services() {
	jq -r --arg m "$1" '.[$m].services // [] | .[]' $MODULES
}

ACTION="nothing"
while getopts hsw opt; do
	case "$opt" in
		h) helper;;
		s) ACTION="stop";;
		w) ACTION="wake";;
	esac
done

shift $((OPTIND -1))

# Idle modules are found by better-auth (modulesIdleWatch), which runs -s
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
