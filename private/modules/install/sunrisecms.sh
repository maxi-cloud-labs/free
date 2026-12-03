#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

FILE=sunrisecms-${VERSION}.tar.gz
cd /home/ai/build
WGET https://github.com/cityssm/sunrise-cms/archive/refs/tags/${VERSION}.tar.gz $FILE
rm -rf $DIR
mkdir $DIR
tar -xzf $FILE -C $DIR --strip-components=1
cd $DIR
npm ci --omit=dev
# Only listen on 127.0.0.1
sed -i -e 's|^httpServer.listen(httpPort);|httpServer.listen(httpPort, "127.0.0.1");|' bin/wwwProcess.js
# config.js, the database and its backups live in /disk/admin/modules/sunrisecms, created by reset/sunrisecms.sh
rm -rf data/backups
ln -sf /disk/admin/modules/sunrisecms/config.js data/config.js
ln -sf /disk/admin/modules/sunrisecms/sunrise.db data/sunrise.db
ln -sf /disk/admin/modules/sunrisecms/backups data/backups
# express-session file store
ln -sfn /disk/admin/modules/sunrisecms/sessions $DIR/data/sessions
