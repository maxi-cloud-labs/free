#!/bin/sh

if [ "$(id -u)" = "0" ]; then
	echo "You should not be root"
	exit 0
fi

echo "#Reset flaresolverr##################"
D=/disk/admin/modules/flaresolverr
URL="http://127.0.0.1:8235"

systemctl stop flaresolverr.service
rm -rf $D
mkdir -p $D
# Patched in place by undetected_chromedriver (sed of install/flaresolverr.sh)
cp /usr/bin/chromedriver $D/chromedriver
systemctl reset-failed flaresolverr.service 2> /dev/null
systemctl start flaresolverr.service
systemctl enable flaresolverr.service
for I in $(seq 60); do
	curl -s $URL/ | grep -q "ready" && break
	[ $I -eq 60 ] && echo "flaresolverr: no answer"
	sleep 2
done

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
