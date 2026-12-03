#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

cd /home/ai/build/cache/clone/limesurvey
npm install
composer -n install --no-dev
rm -rf $DIR
mkdir -p $DIR
rsync -a --exclude .git --exclude tests ./ $DIR/
cd $DIR
mv upload upload.bak
ln -sf /disk/admin/modules/limesurvey/config.php application/config/
ln -sf /disk/admin/modules/limesurvey/security.php application/config/
ln -sf /disk/admin/modules/limesurvey/upload
chown -R www-data:www-data tmp
chown -R www-data:www-data application/config
