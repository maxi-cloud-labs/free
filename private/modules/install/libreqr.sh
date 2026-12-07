#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

rm -rf $DIR
cd /usr/local/modules
git clone https://code.antopie.org/miraty/libreqr.git libreqr
cd libreqr
git checkout $VERSION
rm -rf .git
# php >= 8.5 is only a dev requirement (the image has php 8.4): no dev packages
composer -n install --no-dev || exit 1
chown -R www-data:www-data /usr/local/modules/libreqr/css
