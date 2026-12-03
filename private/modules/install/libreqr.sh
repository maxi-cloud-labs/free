#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

rm -rf $DIR
cd /usr/local/modules
git clone https://code.antopie.org/miraty/libreqr.git libreqr
cd libreqr
git checkout $VERSION
rm -rf .git
composer -n install
chown -R www-data:www-data /usr/local/modules/libreqr/css
