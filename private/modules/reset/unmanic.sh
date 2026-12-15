#!/bin/sh

if [ "$(id -u)" = "0" ]; then
	echo "You should not be root"
	exit 0
fi

echo "#Reset unmanic##################"
systemctl stop unmanic.service
rm -rf /disk/admin/modules/unmanic
# The default library (media to process) next to its settings; others are added in its web UI
mkdir -p /disk/admin/modules/unmanic/library
systemctl start unmanic.service
systemctl enable unmanic.service

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
