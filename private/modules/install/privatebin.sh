#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

cd /home/ai/build/cache/clone/privatebin
composer -n install --no-dev
rm -rf $DIR
mkdir -p $DIR
rsync -a --exclude .git --exclude tst ./ $DIR/
cd $DIR
ln -sf /disk/admin/modules/privatebin/conf.php cfg
sed -i '0,/basepath/s/^\(.*\basepath.*\)/\/\/ \1/; /basepath/,+5 s/^/\/\/ /' lib/Proxy/AbstractProxy.php
sed -i -e 's@class="alert alert-danger"@class="hidden alert alert-danger"@' tpl/bootstrap5.php
