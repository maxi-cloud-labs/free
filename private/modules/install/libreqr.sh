#!/bin/sh

MODULE=$(basename "$0" .sh)
VERSION=$(jq -r .version "$(dirname "$0")/../$MODULE.json")
echo "Installing $MODULE $VERSION"
DIR=/usr/local/modules/$MODULE

cd /usr/local/modules
if [ ! -d libreqr ]; then
	git clone https://code.antopie.org/miraty/libreqr.git libreqr
	cd libreqr
	git checkout 2.0.1
	rm -rf .git
else
	cd libreqr
fi
composer -n install
chown -R www-data:www-data /usr/local/modules/libreqr/css
