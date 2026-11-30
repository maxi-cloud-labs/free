#!/bin/sh

MODULE=$(basename "$0" .sh)
VERSION=$(jq -r .version "$(dirname "$0")/../$MODULE.json")
echo "Installing $MODULE $VERSION"
DIR=/usr/local/modules/$MODULE

cat $PP/preseed_roundcube.cfg | debconf-set-selections
apt-get -y install roundcube
cp /etc/roundcube/config.inc.php /etc/roundcube/config.inc.php.template
chmod 666 /etc/roundcube/config.inc.php
chmod 644 /etc/roundcube/config.inc.php.template
ln -sf /usr/local/modules/onetimeemail/autologin.php /usr/share/roundcube
