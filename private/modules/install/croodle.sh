#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

FILE=croodle-${VERSION}.tar.gz
cd /home/ai/build
WGET https://github.com/jelhan/croodle/releases/download/${VERSION}/$FILE
rm -rf $DIR
mkdir $DIR
tar -xzf $FILE -C $DIR
# Polls are stored in /disk/admin/modules/croodle, created by reset/croodle.sh
cat > $DIR/api/config.php << EOF
<?php
return array(
	'dataDir' => '/disk/admin/modules/croodle/',
	'debug' => false
);
EOF
