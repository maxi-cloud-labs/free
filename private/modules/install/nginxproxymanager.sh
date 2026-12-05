#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# As docker/Dockerfile without s6 nor the nginx-full image: the backend (node, knex + sqlite3) with the frontend built in
# $DIR/frontend, the apt nginx (its own service, not enabled: Apache2 has 80/443). /data of the container becomes
# /disk/admin/modules/nginxproxymanager in the sources, the nginx files of the image are kept in $DIR/rootfs for the reset
apt-get -y install nginx logrotate
FILE=nginxproxymanager-${VERSION}.tar.gz
cd /home/ai/build
WGET https://github.com/NginxProxyManager/nginx-proxy-manager/archive/refs/tags/${VERSION}.tar.gz $FILE
rm -rf /home/ai/build/$MODULE
mkdir /home/ai/build/$MODULE
tar -xzf $FILE -C /home/ai/build/$MODULE --strip-components=1
command -v yarn > /dev/null || npm -g install yarn
cd /home/ai/build/$MODULE/frontend
yarn install --frozen-lockfile || exit 1
# The lang/*.json the build imports are compiled from src/locale/src (scripts/ci/frontend-build)
yarn locale-compile || exit 1
yarn build || exit 1
cd /home/ai/build/$MODULE
grep -rlE '/data(/|")' backend docker/rootfs | xargs sed -i -E 's#/data(/|")#/disk/admin/modules/nginxproxymanager\1#g'
rm -rf $DIR
mkdir -p $DIR
cp -a backend/. $DIR/
cp -a frontend/dist $DIR/frontend
cp -a docker/rootfs $DIR/rootfs
rm -rf /home/ai/build/$MODULE
cd $DIR
NODE_ENV=production yarn install --frozen-lockfile --production || exit 1
yarn cache clean
[ -f $DIR/frontend/index.html ] && [ -d $DIR/node_modules/sqlite3 ] || exit 1
