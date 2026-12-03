#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

cd /home/ai/build/cache/clone/projectsend
composer -n install --no-dev --optimize-autoloader
npm ci
npm run build
RET=$?
if [ $RET = 0 ]; then
	echo "**CLEANING**"
	rm -rf node_modules
fi
rm -rf $DIR
mkdir -p $DIR
rsync -a --exclude .git --exclude node_modules --exclude tests ./ $DIR/
cd $DIR
# .env, storage and bootstrap/cache live in /disk/admin/modules/projectsend, seeded by reset/projectsend.sh
mv storage storage.bak
mv bootstrap/cache bootstrap/cache.bak
ln -sf /disk/admin/modules/projectsend/storage
ln -sf /disk/admin/modules/projectsend/bootstrapcache bootstrap/cache
ln -sf /disk/admin/modules/projectsend/env .env
ln -sf ../storage/app/public public/storage
