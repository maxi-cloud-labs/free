#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

FILE=freshrss-${VERSION}.tar.gz
cd /home/ai/build
WGET https://github.com/FreshRSS/FreshRSS/archive/refs/tags/${VERSION}.tar.gz $FILE
rm -rf $DIR
mkdir $DIR
tar -xzf $FILE -C $DIR --strip-components=1
# data/ lives in /disk/admin/modules/freshrss, seeded by reset/freshrss.sh
mv $DIR/data $DIR/data.bak
cat > $DIR/constants.local.php << EOF
<?php
define('DATA_PATH', '/disk/admin/modules/freshrss/data');
EOF
