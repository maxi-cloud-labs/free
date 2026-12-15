#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset pihole##################"
systemctl stop pihole-FTL.service
cp /usr/local/modules/pihole/pihole.toml /etc/pihole/pihole.toml
# Upstreams as AdGuard Home (Quad9) instead of the Google ones of the installer
pihole-FTL --config dns.upstreams '["9.9.9.9", "149.112.112.112"]' > /dev/null
systemctl start pihole-FTL.service
systemctl enable pihole-FTL.service
# Interface and port 53 when it is the chosen filter, lo:5336 otherwise (dns.sh restarts it)
/usr/local/modules/_core_/dns.sh

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
