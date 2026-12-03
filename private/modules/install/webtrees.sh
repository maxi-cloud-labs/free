#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

cd /home/ai/build/cache/clone/webtrees
composer -n install --no-dev
rm -rf $DIR
mkdir -p $DIR
rsync -a --exclude .git --exclude tests ./ $DIR/
cd $DIR
mv data data.bak
ln -sf /disk/admin/modules/webtrees/data
