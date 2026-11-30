#!/bin/sh

MODULE=$(basename "$0" .sh)
VERSION=$(jq -r .version "$(dirname "$0")/../$MODULE.json")
echo "Installing $MODULE $VERSION"
DIR=/usr/local/modules/$MODULE

apt-get -y install cockpit network-manager-openvpn
rm -f /etc/issue.d/cockpit.issue /run/cockpit/active.issue /usr/share/cockpit/issue/update-issue
cat > /etc/cockpit/cockpit.conf << EOF
[WebService]
ProtocolHeader = X-Forwarded-Proto
AllowUnencrypted = true
EOF
