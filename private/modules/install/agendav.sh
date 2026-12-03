#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

FILE=agendav-${VERSION}.tar.gz
cd /home/ai/build
WGET https://github.com/agendav/agendav/releases/download/${VERSION}/$FILE
rm -rf $DIR
mkdir $DIR
tar -xzf $FILE -C $DIR --strip-components=1
# settings.php and var/ (cache, logs) live in /disk/admin/modules/agendav, seeded by reset/agendav.sh
cd $DIR/web
rm -rf var
ln -sf /disk/admin/modules/agendav/var
ln -sf /disk/admin/modules/agendav/settings.php config/settings.php
