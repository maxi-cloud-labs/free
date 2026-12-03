#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

rm -rf $DIR
mkdir -p $DIR
rsync -a --exclude .git /home/ai/build/cache/clone/domainmod/ $DIR/
ln -sf /disk/admin/modules/domainmod/config.inc.php $DIR/_includes/
