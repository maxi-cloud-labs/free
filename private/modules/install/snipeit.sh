#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# The release tag includes the built assets (public/js, public/css)
FILE=snipeit-${VERSION}.tar.gz
cd /home/ai/build
WGET https://github.com/grokability/snipe-it/archive/refs/tags/${VERSION}.tar.gz $FILE
rm -rf $DIR
mkdir $DIR
tar -xzf $FILE -C $DIR --strip-components=1
cd $DIR
composer -n install --no-dev --optimize-autoloader
# .env, storage, uploads and bootstrap/cache live in /disk/admin/modules/snipeit, seeded by reset/snipeit.sh
mv storage storage.bak
mv public/uploads public/uploads.bak
mv bootstrap/cache bootstrap/cache.bak
ln -sf /disk/admin/modules/snipeit/storage
ln -sf /disk/admin/modules/snipeit/uploads public/uploads
ln -sf /disk/admin/modules/snipeit/bootstrapcache bootstrap/cache
ln -sf /disk/admin/modules/snipeit/env .env
