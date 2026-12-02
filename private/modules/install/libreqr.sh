#!/bin/sh

MODULE=$(basename "$0" .sh)
VERSION=$(jq -r .version "$(dirname "$0")/../$MODULE.json")
echo "Installing $MODULE $VERSION"
DIR=/usr/local/modules/$MODULE

rm -rf $DIR
cd /usr/local/modules
git clone https://code.antopie.org/miraty/libreqr.git libreqr
cd libreqr
git checkout $VERSION
rm -rf .git
composer -n install
chown -R www-data:www-data /usr/local/modules/libreqr/css
