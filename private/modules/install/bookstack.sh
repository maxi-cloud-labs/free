#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# The release branch of BookStack includes the built assets
FILE=bookstack-${VERSION}.tar.gz
cd /home/ai/build
WGET https://github.com/BookStackApp/BookStack/archive/refs/tags/${VERSION}.tar.gz $FILE
rm -rf $DIR
mkdir $DIR
tar -xzf $FILE -C $DIR --strip-components=1
cd $DIR
composer -n install --no-dev --optimize-autoloader
# .env, storage, uploads and bootstrap/cache live in /disk/admin/modules/bookstack, seeded by reset/bookstack.sh
mv storage storage.bak
mv public/uploads public/uploads.bak
mv bootstrap/cache bootstrap/cache.bak
ln -sf /disk/admin/modules/bookstack/storage
ln -sf /disk/admin/modules/bookstack/uploads public/uploads
ln -sf /disk/admin/modules/bookstack/bootstrapcache bootstrap/cache
ln -sf /disk/admin/modules/bookstack/env .env
