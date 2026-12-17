#!/bin/sh
# vpn.sh: VPN client of Settings > VPN (reset.sh -v, by better-auth at its start), from /disk/admin/modules/_config_/vpn.json
# written by better-auth: {enabled, routing, username, password (OpenVPN only, if the provider asks), conf (OpenVPN or WireGuard file)}
# Never the default route of the system: the traffic to route is marked by nftables and the mark selects table 51820,
# whose default goes through vpn0, else a blackhole (kill switch: nothing leaks outside when the tunnel is down).
# routing torrent: the units in vpn.slice (qbittorrent, transmission-daemon)
# routing all: everything but novpn.slice (frp: remote access), DNS, the tunnel itself and the replies of inbound connections,
# plus the containers (fc* taps)
# LAN, localhost and containers keep their routes (main table without its default), IPv6 only to LAN (no leak)

helper() {
echo "*******************************************************"
echo "Usage for vpn [-h -u]"
echo "h:	Print this usage and exit"
echo "u:	OpenVPN up hook: default route of vpn0 in the table"
exit 0
}

UP=0
while getopts hu opt
do
	case "$opt" in
		h) helper;;
		u) UP=1;;
	esac
done

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 1
fi

DEV=vpn0
TABLE=51820
# MARK: traffic to route, MARKTUN: the tunnel's own packets (OpenVPN mark, WireGuard fwmark)
MARK=0x5182
MARKTUN=0x5183
CONFIG=/disk/admin/modules/_config_
JSON=$CONFIG/vpn.json
# The provider file taken out of vpn.json, never readable by admin
CONF=/run/vpn.conf.src
OVPN=/etc/openvpn/client/vpn.conf
OVPNCREDS=/etc/openvpn/client/vpn.creds
WG=/etc/wireguard/$DEV.conf
# MTU below the usual 1500 of the tunnels: some links (mobile, PPPoE) don't pass more than ~1370 (seen with PIA)
MTU=1340

# OpenVPN pushes its routes, ignored (route-nopull): the default of the table is set here
if [ $UP = 1 ]; then
	ip -4 route replace default dev $DEV table $TABLE
	sysctl -qw net.ipv4.conf.$DEV.rp_filter=2
	exit 0
fi

ENABLED=$(jq -r '.enabled // false' $JSON 2> /dev/null)
ROUTING=$(jq -r '.routing // "torrent"' $JSON 2> /dev/null)
[ "$ROUTING" = "all" ] || ROUTING=torrent

down() {
	systemctl stop openvpn-client@vpn.service 2> /dev/null
	ip link del $DEV 2> /dev/null
	nft delete table inet maxivpn 2> /dev/null
	for V in -4 -6; do
		while ip $V rule del priority 999 2> /dev/null; do :; done
		while ip $V rule del priority 1000 2> /dev/null; do :; done
		ip $V route flush table $TABLE 2> /dev/null
	done
}

# Provider file → $OVPN: the directives running scripts or reading files of the system are removed, the
# certificates and keys must be inline, the device, routes, credentials and hook are ours
openvpnConf() {
	if grep -qiE '^[[:space:]]*(ca|cert|key|tls-auth|tls-crypt|tls-crypt-v2|secret|pkcs12|dh|extra-certs|crl-verify|askpass)[[:space:]]+[^[:space:]]' $CONF; then
		echo "vpn.sh: certificates and keys must be inline (<ca>...</ca>)"
		return 1
	fi
	mkdir -p /etc/openvpn/client
	umask 077
	awk '
		/^[[:space:]]*<[a-z0-9-]+>/ { inline = 1 }
		inline { print; if (/^[[:space:]]*<\/[a-z0-9-]+>/) inline = 0; next }
		{
			w = tolower($1)
			if (w ~ /^(up|down|route-up|route-pre-down|ipchange|client-connect|client-disconnect|learn-address|tls-verify|auth-user-pass-verify|plugin|script-security|management.*|writepid|log|log-append|status|cd|chroot|config|daemon|setenv|setenv-safe|iproute|dev|dev-type|dev-node|tmp-dir|auth-user-pass|route-nopull|redirect-gateway|route|route-ipv6|pull-filter|user|group|mark|tun-mtu|mssfix|tls-export-cert|echo|up-delay|down-pre|route-noexec|ifconfig-noexec|auth-nocache)$/)
				next
			print
		}' $CONF > $OVPN.new
	# OpenSSL 3 can't load the CRL of some providers (PIA): an unusable one would stop every connection
	CRL=$(awk '/<crl-verify>/{f=1;next}/<\/crl-verify>/{f=0}f' $OVPN.new)
	if [ -n "$CRL" ] && ! echo "$CRL" | openssl crl -noout 2> /dev/null; then
		echo "vpn.sh: CRL of the provider not readable by OpenSSL, removed"
		sed -i '/<crl-verify>/,/<\/crl-verify>/d' $OVPN.new
	fi
	{
		echo "dev $DEV"
		echo "dev-type tun"
		echo "route-nopull"
		echo "tun-mtu $MTU"
		echo "mssfix $((MTU - 40))"
		# Decimal only for OpenVPN
		echo "mark $((MARKTUN))"
		echo "script-security 2"
		echo "up \"/usr/local/modules/_core_/vpn.sh -u\""
		# Old providers (PIA aes-128-cbc) are refused by OpenVPN 2.6 without them
		echo "data-ciphers AES-256-GCM:AES-128-GCM:CHACHA20-POLY1305:AES-256-CBC:AES-128-CBC"
		echo "allow-compression asym"
		if [ -n "$(jq -r '.username // ""' $JSON)" ]; then
			jq -r '.username, .password // ""' $JSON > $OVPNCREDS
			echo "auth-user-pass $OVPNCREDS"
			echo "auth-nocache"
		fi
	} >> $OVPN.new
	mv $OVPN.new $OVPN
	systemctl start openvpn-client@vpn.service
}

# WireGuard without wg-quick: its PostUp/PreDown commands are never run, and its routes would be the ones of the whole system
wireguardUp() {
	mkdir -p /etc/wireguard
	umask 077
	ADDRS=$(awk -F= 'tolower($1) ~ /^[[:space:]]*address[[:space:]]*$/ { gsub(/[[:space:]]/, "", $2); gsub(/,/, " ", $2); print $2 }' $CONF)
	M=$(awk -F= 'tolower($1) ~ /^[[:space:]]*mtu[[:space:]]*$/ { gsub(/[[:space:]]/, "", $2); print $2 }' $CONF)
	cp $CONF $WG
	wg-quick strip $DEV > $WG.strip || return 1
	ip link add $DEV type wireguard || return 1
	wg setconf $DEV $WG.strip || return 1
	rm -f $WG.strip
	wg set $DEV fwmark $MARKTUN
	for A in $ADDRS; do
		ip address add "$A" dev $DEV
	done
	ip link set $DEV mtu "${M:-$MTU}" up
	ip -4 route replace default dev $DEV table $TABLE
	sysctl -qw net.ipv4.conf.$DEV.rp_filter=2
}

rules() {
	systemctl start vpn.slice novpn.slice
	if [ "$ROUTING" = "torrent" ]; then
		OUTPUT="socket cgroupv2 level 1 \"vpn.slice\" meta mark set $MARK"
		PREROUTING=""
	else
		OUTPUT="socket cgroupv2 level 1 \"novpn.slice\" return
		udp dport 53 return
		tcp dport 53 return
		ct direction original meta mark set $MARK"
		PREROUTING="iifname \"fc*\" ct direction original meta mark set $MARK"
	fi
	# Main table first without its default: LAN, localhost, containers and docker stay where they are
	for V in -4 -6; do
		ip $V rule add fwmark $MARK lookup main suppress_prefixlength 0 priority 999
		ip $V rule add fwmark $MARK lookup $TABLE priority 1000
		ip $V route replace blackhole default metric 32000 table $TABLE
	done
	nft -f - <<EOF
table inet maxivpn {
	chain output {
		type route hook output priority mangle; policy accept;
		meta mark $MARKTUN return
		$OUTPUT
	}
	chain prerouting {
		type filter hook prerouting priority mangle; policy accept;
		$PREROUTING
	}
	chain postrouting {
		type nat hook postrouting priority srcnat; policy accept;
		oifname "$DEV" meta mark $MARK masquerade
	}
}
EOF
}

down
umask 077
rm -f $CONF
jq -r '.conf // ""' $JSON > $CONF 2> /dev/null
if [ "$ENABLED" != "true" ] || [ ! -s $CONF ] || [ "$(cat $CONF)" = "" ]; then
	rm -f $CONF $OVPN $OVPNCREDS $WG
	exit 0
fi
# Kill switch before the tunnel: nothing goes out unprotected while it connects
rules || exit 1
if grep -qi '^[[:space:]]*\[interface\]' $CONF; then
	wireguardUp || { rm -f $CONF; echo "vpn.sh: WireGuard failed"; exit 1; }
else
	openvpnConf || { rm -f $CONF; exit 1; }
fi
rm -f $CONF
exit 0
