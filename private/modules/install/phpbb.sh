#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

V=${VERSION#release-}
FILE=phpBB-${V}.zip
cd /home/ai/build
WGET https://download.phpbb.com/pub/release/$(echo $V | cut -d. -f1,2)/${V}/$FILE
rm -rf $DIR /tmp/phpbb
unzip -o -q -d /tmp/phpbb $FILE
mv /tmp/phpbb/phpBB3 $DIR
rm -rf /tmp/phpbb
cd $DIR
# phpBB refuses to run while install/ exists: reset/phpbb.sh restores it from install.bak for the installer, then deletes it
mv install install.bak
# Writable files live in /disk/admin/modules/phpbb, seeded by reset/phpbb.sh
mv cache cache.bak
mv files files.bak
mv store store.bak
mv images/avatars/upload images/avatars/upload.bak
rm -f config.php
ln -sf /disk/admin/modules/phpbb/config.php
ln -sf /disk/admin/modules/phpbb/cache
ln -sf /disk/admin/modules/phpbb/files
ln -sf /disk/admin/modules/phpbb/store
ln -sf /disk/admin/modules/phpbb/avatars images/avatars/upload
