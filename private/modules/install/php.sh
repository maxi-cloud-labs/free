#!/bin/sh

MODULE=$(basename "$0" .sh)
VERSION=$(jq -r .version "$(dirname "$0")/../$MODULE.json")
echo "Installing $MODULE $VERSION"
DIR=/usr/local/modules/$MODULE

apt-get -y install php php-json php-mysql php-gd php-sqlite3 php-xml php-yaml php-curl php-zip php-apcu php-memcache php-redis php-ldap php-bcmath php-imagick php-mongodb php-pgsql  libapache2-mod-php
