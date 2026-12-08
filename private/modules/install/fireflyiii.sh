#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# The release archive includes vendor/ and the built assets
FILE=FireflyIII-${VERSION}.tar.gz
cd /home/ai/build
WGET https://github.com/firefly-iii/firefly-iii/releases/download/${VERSION}/$FILE
rm -rf $DIR
mkdir $DIR
tar -xzf $FILE -C $DIR
cd $DIR
# .env, storage and bootstrap/cache live in /disk/admin/modules/fireflyiii, seeded by reset/fireflyiii.sh
mv storage storage.bak
mv bootstrap/cache bootstrap/cache.bak
ln -sf /disk/admin/modules/fireflyiii/storage
ln -sf /disk/admin/modules/fireflyiii/bootstrapcache bootstrap/cache
ln -sf /disk/admin/modules/fireflyiii/env .env
# public/.htaccess starts with "Allow from all" (Apache 2.2), not allowed by the AllowOverride of the module: 500
sed -i -e '/^Allow from all/d' public/.htaccess
