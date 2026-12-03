#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

cd /home/ai/build/cache/clone/osticket
rm -rf $DIR
mkdir -p $DIR
rsync -a --exclude .git ./ $DIR/
cd $DIR
ln -sf /disk/admin/modules/osticket/ost-config.php include/ost-config.php
