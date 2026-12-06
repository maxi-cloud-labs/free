#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# Packages of download.jitsi.org (stable), without the jitsi-meet meta package: the web files, prosody (XMPP), jicofo (focus),
# jitsi-videobridge2 (media). The hostname jitsimeet.localhost of the debconf answers is a placeholder the reset replaces.
# Their services are disabled until the reset configured them
curl -fsSL https://download.jitsi.org/jitsi-key.gpg.key | gpg --dearmor --yes -o /etc/apt/keyrings/jitsi.gpg
echo "deb [signed-by=/etc/apt/keyrings/jitsi.gpg] https://download.jitsi.org stable/" > /etc/apt/sources.list.d/jitsi.list
apt-get update
debconf-set-selections << EOF2
jitsi-videobridge2 jitsi-videobridge/jvb-hostname string jitsimeet.localhost
jitsi-meet-web-config jitsi-meet/cert-choice select Generate a new self-signed certificate
jitsi-meet-web-config jitsi-meet/jaas-choice boolean false
jitsi-meet-prosody jitsi-meet-prosody/turn-secret string placeholder
EOF2
DEBIAN_FRONTEND=noninteractive apt-get -y install --no-install-recommends jitsi-meet-web jitsi-meet-web-config jitsi-meet-prosody jicofo jitsi-videobridge2 prosody lua-unbound || exit 1
# Apache2 serves /usr/share/jitsi-meet (the reset): no site in nginx (sites-available kept as reference of the rewrites/proxies)
rm -f /etc/nginx/sites-enabled/jitsimeet.localhost.conf
for SV in jicofo jitsi-videobridge2 prosody; do
	systemctl disable --now $SV.service
done
dpkg -s jitsi-meet-web jicofo jitsi-videobridge2 prosody | grep -E "^(Package|Version):"
