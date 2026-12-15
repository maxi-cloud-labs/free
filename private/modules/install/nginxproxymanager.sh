#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# As docker/Dockerfile without s6 nor the nginx-full image: the backend (node, knex + sqlite3) with the frontend built in
# $DIR/frontend, the apt nginx (its own service, not enabled: Apache2 has 80/443). /data of the container becomes
# /disk/admin/modules/nginxproxymanager in the sources, the nginx files of the image are kept in $DIR/rootfs for the reset
apt-get -y install nginx libnginx-mod-stream logrotate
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
# The nginx of the nginx module (services/nginx.service, user admin): its config for -t/reload, and 8080/8443 for the hosts
# (Apache2 has 80/443). The API on $PORT (3000 is invidious)
NGINX='"-c", "/disk/admin/modules/nginx/nginx.conf", "-e", "/disk/admin/modules/nginx/logs/error.log", '
sed -i "s#execFile(\"/usr/sbin/nginx\", \[#execFile(\"/usr/sbin/nginx\", [${NGINX}#" backend/internal/nginx.js
[ "$(grep -c "/disk/admin/modules/nginx/nginx.conf" backend/internal/nginx.js)" = "2" ] || exit 1
# "error_log off" is a file named off in the nginx prefix (/usr/share/nginx, not writable by admin)
sed -i 's#"error_log off;"#"error_log /dev/null crit;"#' backend/internal/nginx.js
grep -q '"error_log /dev/null crit;"' backend/internal/nginx.js || exit 1
sed -i -E "s#listen (\[::\]:)?80( |;)#listen \18080\2#; s#listen (\[::\]:)?443( |;)#listen \18443\2#; s#listen 8080 default;#listen 8080;#; s#listen \[::\]:8080 default;#listen [::]:8080;#" backend/templates/*.conf
grep -rqE "listen (\[::\]:)?(80|443)[ ;]" backend/templates && exit 1
sed -i "s#app.listen(3000,#app.listen(process.env.PORT || 3000,#" backend/index.js
grep -q "process.env.PORT" backend/index.js || exit 1
# Routes under /api (the nginx of its image strips /api, Apache2 passes the path as is)
sed -i 's#app.use("/", mainRoutes);#app.use("/api", mainRoutes);#' backend/app.js
grep -q 'app.use("/api", mainRoutes);' backend/app.js || exit 1
# Its log would keep the first admin's password (_config_/nginxproxymanager.json has it)
sed -i 's# with password: ${initialAdminPassword}##' backend/setup.js
grep -q "initialAdminPassword}" backend/setup.js && exit 1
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
