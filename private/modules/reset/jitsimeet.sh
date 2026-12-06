#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset jitsimeet##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
PRIMARY="${CLOUDNAME}.maxi.cloud"
HOST="jitsimeet.${PRIMARY}"
# The XMPP domain stays the one of the installation (internal only): the client reaches prosody at https://$HOST
X=jitsimeet.localhost
FOCUSPASS=$(pwgen -s 16 1)
JVBPASS=$(pwgen -s 16 1)
SERVICES="prosody.service jicofo.service jitsi-videobridge2.service"

systemctl stop $SERVICES

# Prosody: HTTP (BOSH, websocket) and c2s on 127.0.0.1 only (Apache proxies), no s2s. Global options: at the top of the file
# (after a VirtualHost or Component line, an option belongs to that host)
P=/etc/prosody/prosody.cfg.lua
sed -i "/^-- maxi begin$/,/^-- maxi end$/d" $P
sed -i "1i -- maxi begin\\nhttp_interfaces = { \"127.0.0.1\" }\\nhttps_interfaces = {}\\nc2s_interfaces = { \"127.0.0.1\" }\\ns2s_interfaces = {}\\ncomponent_interfaces = { \"127.0.0.1\" }\\n-- requests for the public host (Host kept by Apache) go to the XMPP domain\\nhttp_default_host = \"jitsimeet.localhost\"\\n-- maxi end" $P
# Secrets of this device (the ones of the image are shared by every device)
prosodyctl register focus auth.$X "$FOCUSPASS"
prosodyctl register jvb auth.$X "$JVBPASS"
sed -i "s|^\( *password: \).*|\1\"${FOCUSPASS}\"|" /etc/jitsi/jicofo/jicofo.conf
sed -i "s|^\( *PASSWORD=\).*|\1\"${JVBPASS}\"|" /etc/jitsi/videobridge/jvb.conf
sed -i "s|^\(JVB_SECRET=\).*|\1${JVBPASS}|" /etc/jitsi/videobridge/config 2> /dev/null

# Videobridge: colibri websocket on 8222 (9090, its default, is a socket of systemd here), behind Apache at wss://$HOST/colibri-ws
sed -i "/^# maxi begin$/,/^# maxi end$/d" /etc/jitsi/videobridge/jvb.conf
cat >> /etc/jitsi/videobridge/jvb.conf << EOF
# maxi begin
videobridge {
    http-servers {
        public {
            host = 127.0.0.1
            port = 8222
        }
        private {
            host = 127.0.0.1
        }
    }
    websockets {
        enabled = true
        domain = "${HOST}"
        tls = true
    }
}
# maxi end
EOF

# Web client: BOSH and websocket on this host
C=/etc/jitsi/meet/$X-config.js
sed -i -e "s|^\( *bosh: \).*|\1'https://${HOST}/http-bind',|" -e "s|^\( *websocket: \).*|\1'wss://${HOST}/xmpp-websocket',|" $C

systemctl reset-failed $SERVICES 2> /dev/null
systemctl start $SERVICES
systemctl enable $SERVICES

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
