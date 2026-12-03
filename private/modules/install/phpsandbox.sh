#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

FILE=phpsandbox-${VERSION}.tar.gz
cd /home/ai/build
WGET https://github.com/Corveda/PHPSandbox/archive/refs/tags/${VERSION}.tar.gz $FILE
rm -rf $DIR
mkdir $DIR
tar -xzf $FILE -C $DIR --strip-components=1
cd $DIR
# The web interface is toolkit/ (json path)
composer -n install --no-dev
