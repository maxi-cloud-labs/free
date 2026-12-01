#!/bin/sh

MODULE=$(basename "$0" .sh)
VERSION=$(jq -r .version "$(dirname "$0")/../$MODULE.json")
echo "Installing $MODULE $VERSION"
DIR=/usr/local/modules/$MODULE

apt-get -y install apache2 libapache2-mod-authnz-external
rm -f /etc/apache2/sites-enabled/*
rm -f /etc/apache2/ports.conf
sed -i -e "s/^ServerTokens .*/ServerTokens Prod/" /etc/apache2/conf-enabled/security.conf
sed -i -e "s/^ServerSignature .*/ServerSignature Off/" /etc/apache2/conf-enabled/security.conf
