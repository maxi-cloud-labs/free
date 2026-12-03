#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

cd /home/ai/build/cache/clone/mantisbugtracker
composer -n install --no-dev
rm -rf $DIR
mkdir -p $DIR
rsync -a --exclude .git --exclude tests ./ $DIR/
cd $DIR
mv config config.bak
ln -sf /disk/admin/modules/mantisbugtracker/config
