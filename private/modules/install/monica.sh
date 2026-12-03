#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# The release archive (with vendor/) and the built assets
FILE=monica-${VERSION}.tar.bz2
ASSETS=monica-assets-${VERSION}.tar.bz2
cd /home/ai/build
WGET https://github.com/monicahq/monica/releases/download/${VERSION}/$FILE
WGET https://github.com/monicahq/monica/releases/download/${VERSION}/$ASSETS
rm -rf $DIR
mkdir $DIR
tar -xjf $FILE -C $DIR --strip-components=1
tar -xjf $ASSETS -C $DIR --strip-components=1
cd $DIR
# .env, storage and bootstrap/cache live in /disk/admin/modules/monica, seeded by reset/monica.sh
mv storage storage.bak
mv bootstrap/cache bootstrap/cache.bak
ln -sf /disk/admin/modules/monica/storage
ln -sf /disk/admin/modules/monica/bootstrapcache bootstrap/cache
ln -sf /disk/admin/modules/monica/env .env
