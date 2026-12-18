#!/bin/sh

if [ "m`id -u`" != "m0" ]; then
	echo "You need to be root"
	exit 0
fi

MODULES=/usr/local/modules/_core_/web/assets/modulesdefault.json

helper() {
echo "*******************************************************"
echo "Usage for hibernation [-d -h -s -w] module"
echo "d:	Print the dependencies to start before the module (dependencies), deepest first"
echo "h:	Print this usage and exit"
echo "s:	Stop"
echo "w:	Wake"
exit 0
}

services() {
	jq -r --arg m "$1" '.[$m].services // [] | .[]' $MODULES
}

# As suspendClosure of better-auth (common.ts): each once, a cycle is cut
dependencies() {
	jq -r --arg m "$1" '. as $all
		| def deps($n): ($all[$n].dependencies // []) | map(select(type == "string" and $all[.] != null));
		def closure($n; $path): [deps($n)[] | select(. as $d | $path | index([$d]) | not) | . as $d | closure($d; $path + [$d])[], $d];
		closure($m; [$m]) | reduce .[] as $x ([]; if index([$x]) then . else . + [$x] end) | .[]' $MODULES
}

ACTION="nothing"
while getopts dhsw opt; do
	case "$opt" in
		d) ACTION="dependencies";;
		h) helper;;
		s) ACTION="stop";;
		w) ACTION="wake";;
	esac
done

shift $((OPTIND -1))

# Idle modules are found by better-auth (modulesIdleWatch), which runs -s
MODULE=$1
case "$MODULE" in ""|*[!a-z0-9_]*) echo "Bad module"; exit 1;; esac

if [ $ACTION = "dependencies" ]; then
	dependencies "$MODULE"
	exit
fi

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
