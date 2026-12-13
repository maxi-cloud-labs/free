#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

apt-get -y install php-gnupg php-intl php-mbstring php-xml php-gd php-mysql gnupg
FILE=passbolt-${VERSION}.tar.gz
cd /home/ai/build
WGET https://github.com/passbolt/passbolt_api/archive/refs/tags/${VERSION}.tar.gz $FILE
rm -rf $DIR
mkdir $DIR
tar -xzf $FILE -C $DIR --strip-components=1
cd $DIR
composer -n install --no-dev --optimize-autoloader
# config/passbolt.php, the server and JWT keys, tmp/ and logs/ live in /disk/admin/modules/passbolt, created by reset/passbolt.sh
rm -rf tmp logs
ln -sf /disk/admin/modules/passbolt/tmp
ln -sf /disk/admin/modules/passbolt/logs
ln -sf /disk/admin/modules/passbolt/passbolt.php config/passbolt.php
ln -sf /disk/admin/modules/passbolt/gpg/serverkey.asc config/gpg/serverkey.asc
ln -sf /disk/admin/modules/passbolt/gpg/serverkey_private.asc config/gpg/serverkey_private.asc
# The JWT key pair of the install (passbolt install writes config/jwt/jwt.key, jwt.pem)
rm -rf config/jwt
ln -sf /disk/admin/modules/passbolt/jwt config/jwt
