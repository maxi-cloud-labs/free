#!/bin/sh

if [ "$(id -u)" = "0" ]; then
	echo "You should not be root"
	exit 0
fi

echo "#Reset livekit##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
D=/disk/admin/modules/livekit
APIKEY=API$(pwgen -s 12 1)
# At least 32 characters (livekit-server refuses shorter secrets)
APISECRET=$(pwgen -s 48 1)

systemctl stop livekitmeet.service livekit.service
rm -rf $D
mkdir -p $D
# Signaling (WebSocket /rtc, API /twirp/) on localhost for Apache2 (wss://livekit.<domain>, LiveKit Meet at / of the same host). Media: 7881/tcp (ICE over TCP) and one
# UDP port 7882 (mux) instead of the 50000-60000 range: the only ports to open/forward for calls from outside the LAN.
# Candidates: the LAN address and the public one (STUN), the LAN works without forwarding
cat > $D/livekit.yaml << EOF
port: 8239
bind_addresses:
  - 127.0.0.1
rtc:
  tcp_port: 7881
  udp_port: 7882
  use_external_ip: true
  advertise_internal_ip: true
  skip_external_ip_validation: true
keys:
  ${APIKEY}: ${APISECRET}
logging:
  level: info
EOF
chmod 600 $D/livekit.yaml
echo "{\"apikey\":\"${APIKEY}\", \"apisecret\":\"${APISECRET}\", \"url\":\"wss://livekit.${CLOUDNAME}.maxi.cloud\"}" > /disk/admin/modules/_config_/livekit.json
chmod 600 /disk/admin/modules/_config_/livekit.json
# LiveKit Meet: its API route signs the room tokens with the key
cat > $D/meet.env << EOF
LIVEKIT_API_KEY=${APIKEY}
LIVEKIT_API_SECRET=${APISECRET}
LIVEKIT_URL=wss://livekit.${CLOUDNAME}.maxi.cloud
EOF
chmod 600 $D/meet.env

systemctl reset-failed livekit.service 2> /dev/null
systemctl start livekit.service
systemctl enable livekit.service
for I in $(seq 30); do
	curl -s http://127.0.0.1:8239/ | grep -q "OK" && break
	[ $I -eq 30 ] && echo "livekit: no answer on 8239"
	sleep 1
done
systemctl reset-failed livekitmeet.service 2> /dev/null
systemctl start livekitmeet.service
systemctl enable livekitmeet.service
for I in $(seq 60); do
	[ "$(curl -s -o /dev/null -w "%{http_code}" http://127.0.0.1:8245/)" = "200" ] && break
	[ $I -eq 60 ] && echo "livekit: no answer of LiveKit Meet on 8245"
	sleep 2
done

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
