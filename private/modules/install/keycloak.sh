#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

FILE=keycloak-${VERSION}.tar.gz
cd /home/ai/build
WGET https://github.com/keycloak/keycloak/releases/download/${VERSION}/$FILE
rm -rf $DIR
mkdir $DIR
tar -xzf $FILE -C $DIR --strip-components=1
# Optimized build for MySQL, the configuration (conf/keycloak.conf) and data live in /disk/admin/modules/keycloak
cd $DIR
bin/kc.sh build --db=mysql --cache=local --health-enabled=false --metrics-enabled=false
mv conf conf.bak
rm -rf data
ln -sf /disk/admin/modules/keycloak/conf
ln -sf /disk/admin/modules/keycloak/data
