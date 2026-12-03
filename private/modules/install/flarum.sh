#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

cd /home/ai/build/cache/clone/flarum
composer -n install --no-dev
rm -rf $DIR
mkdir -p $DIR
rsync -a --exclude .git ./ $DIR/
# config.php, storage and public/assets live in /disk/admin/modules/flarum, seeded by reset/flarum.sh
cd $DIR
mv storage storage.bak
ln -sf /disk/admin/modules/flarum/storage
mv public/assets public/assets.bak
ln -sf /disk/admin/modules/flarum/assets public/assets
ln -sf /disk/admin/modules/flarum/config.php
