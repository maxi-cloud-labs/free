#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

cd /home/ai/build/cache/clone/joomla
composer -n install --no-dev
npm ci
rm -rf $DIR
mkdir -p $DIR
rsync -a --exclude .git --exclude node_modules --exclude build --exclude tests --exclude media_source ./ $DIR/
cd $DIR
# The CLI installer of reset/joomla.sh deletes installation/, keep a copy to restore it
cp -a installation installation.bak
# Writable files live in /disk/admin/modules/joomla, seeded by reset/joomla.sh
mv images images.bak
rm -rf tmp cache administrator/cache administrator/logs
ln -sf /disk/admin/modules/joomla/configuration.php
ln -sf /disk/admin/modules/joomla/images
ln -sf /disk/admin/modules/joomla/tmp
ln -sf /disk/admin/modules/joomla/cache
ln -sf /disk/admin/modules/joomla/admincache administrator/cache
ln -sf /disk/admin/modules/joomla/adminlogs administrator/logs
