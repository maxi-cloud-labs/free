#!/bin/sh
# dns.sh [none|adguardhome|pihole]: the DNS filter answering on <LAN IP>:53 (Settings > Connectivity, reset.sh -n).
# Without argument, the choice saved in _core_.json (dns), as the resets of both modules call it.
# One module at a time on port 53; the other one is moved to localhost only (AdGuard Home 127.0.0.1:5335, Pi-hole lo:5336)
# and not started: suspended when idle as any module, the chosen one is kept running by better-auth (as a noSuspend).
# The board keeps its own resolver (postfix and rspamd lookups don't depend on a filter)

helper() {
echo "*******************************************************"
echo "Usage for dns [-h]"
echo "h:	Print this usage and exit"
exit 0
}

CORE=/disk/admin/modules/_config_/_core_.json
while getopts h opt
do
	case "$opt" in
		h) helper;;
	esac
done

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 1
fi

DNS=${1:-$(jq -r '.dns // "none"' $CORE 2> /dev/null)}
case "$DNS" in
	none|adguardhome|pihole) ;;
	*) echo "dns.sh: unknown $DNS"; exit 1;;
esac

# LAN address and interface of the default route (the one the PCs reach)
ROUTE=$(ip -4 route get 1.1.1.1 2> /dev/null)
IP=$(echo "$ROUTE" | sed -n 's/.* src \([0-9.]*\).*/\1/p')
DEV=$(echo "$ROUTE" | sed -n 's/.* dev \([^ ]*\).*/\1/p')
if [ "$DNS" != "none" ] && [ -z "$IP" ]; then
	echo "dns.sh: no LAN address"
	exit 1
fi

# adguard host port [start]: the dns section of AdGuardHome.yaml (rewritten by AdGuard Home at its stop: edited while
# stopped), started again if chosen or running
adguard() {
	Y=/disk/admin/modules/adguardhome/AdGuardHome.yaml
	[ -f $Y ] || return 0
	ACTIVE=$3
	systemctl -q is-active adguardhome.service && ACTIVE=1
	systemctl stop adguardhome.service
	awk -v host="$1" -v port="$2" '
		/^[^ ]/ { dns = ($0 ~ /^dns:/) }
		dns && /^  bind_hosts:/ { print; print "    - " host; skip = 1; next }
		skip && /^    - / { next }
		{ skip = 0 }
		dns && /^  port: / { print "  port: " port; next }
		{ print }' $Y > $Y.new && cat $Y.new > $Y
	rm -f $Y.new
	[ -n "$ACTIVE" ] && systemctl start adguardhome.service
}

# pihole interface port [start]: pihole.toml by its own command, BIND mode (bound to the addresses of this interface only),
# restarted if chosen or running
pihole() {
	[ -f /etc/pihole/pihole.toml ] || return 0
	pihole-FTL --config dns.listeningMode BIND > /dev/null
	pihole-FTL --config dns.interface "$1" > /dev/null
	pihole-FTL --config dns.port "$2" > /dev/null
	if [ -n "$3" ]; then
		systemctl restart pihole-FTL.service
	else
		systemctl try-restart pihole-FTL.service
	fi
}

# The other one first: port 53 free
case "$DNS" in
	adguardhome)
		pihole lo 5336
		adguard "$IP" 53 1;;
	pihole)
		adguard 127.0.0.1 5335
		pihole "$DEV" 53 1;;
	none)
		adguard 127.0.0.1 5335
		pihole lo 5336;;
esac

[ "$DNS" = "none" ] && exit 0
# Check: an answer on <IP>:53 (dig of dnsutils when installed)
command -v dig > /dev/null || exit 0
for I in $(seq 10); do
	dig +short +time=2 +tries=1 @"$IP" example.com > /dev/null 2>&1 && { echo "dns.sh: $DNS answers on $IP:53"; exit 0; }
	sleep 1
done
echo "dns.sh: $DNS doesn't answer on $IP:53"
exit 1
