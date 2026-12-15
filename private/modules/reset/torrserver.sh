#!/bin/sh

if [ "$(id -u)" = "0" ]; then
	echo "You should not be root"
	exit 0
fi

echo "#Reset torrserver##################"
D=/disk/admin/modules/torrserver

systemctl stop torrserver.service
rm -rf $D
mkdir -p $D
systemctl reset-failed torrserver.service 2> /dev/null
systemctl start torrserver.service
systemctl enable torrserver.service
for I in $(seq 30); do
	curl -s -o /dev/null http://127.0.0.1:8236/echo && break
	[ $I -eq 30 ] && echo "torrserver: no answer"
	sleep 1
done

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
