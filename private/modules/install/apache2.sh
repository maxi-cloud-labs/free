#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

apt-get -y install apache2 libapache2-mod-authnz-external
rm -f /etc/apache2/sites-enabled/*
rm -f /etc/apache2/ports.conf
sed -i -e "s/^ServerTokens .*/ServerTokens Prod/" /etc/apache2/conf-enabled/security.conf
sed -i -e "s/^ServerSignature .*/ServerSignature Off/" /etc/apache2/conf-enabled/security.conf
# Debian's deflate.conf doesn't gzip json and svg
sed -i -e "s|DEFLATE application/xml$|DEFLATE application/xml application/json image/svg+xml|" /etc/apache2/mods-available/deflate.conf
