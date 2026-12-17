#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

IMMICH_PATH=/usr/local/modules/immich
APP=$IMMICH_PATH/app
export NODE_OPTIONS="--max-old-space-size=4096"
mkdir -p /var/log/immich
# Built in the cached clone ($TMP), only the result is kept in $IMMICH_PATH
TMP=/home/ai/build/cache/clone/immich
rm -rf $IMMICH_PATH
mkdir -p $APP

cd $TMP
grep -Rl --exclude-dir=.git --exclude-dir=node_modules /usr/src . | xargs -n1 sed -i -e "s@/usr/src@$IMMICH_PATH@g"
mkdir -p $IMMICH_PATH/cache
grep -RlE --exclude-dir=.git --exclude-dir=node_modules "\"/build\"|'/build'" . | xargs -n1 sed -i -e "s@\"/build\"@\"$APP\"@g" -e "s@'/build'@'$APP'@g"
# As server/Dockerfile of v3: sdk, plugin-sdk, server (pruned deploy), web, then the core plugin when its toolchain (extism-js of mise) is there
pnpm --filter @immich/sdk install --frozen-lockfile
pnpm --filter @immich/sdk build
pnpm --filter @immich/plugin-sdk install --frozen-lockfile
pnpm --filter @immich/plugin-sdk build
pnpm --filter immich install --frozen-lockfile
pnpm --filter immich build || exit 1
rm -rf /home/ai/build/immich-server
# With the optional dependencies: the prebuilt sharp of linux-arm64 (@img/sharp-linux-arm64)
pnpm --filter immich --prod deploy /home/ai/build/immich-server || exit 1
pnpm --filter immich-web install --frozen-lockfile
pnpm --filter immich-web build || exit 1
cp -a /home/ai/build/immich-server/. $APP/
rm -rf /home/ai/build/immich-server
cp -a web/build $APP/www
if pnpm --filter @immich/plugin-core install --frozen-lockfile && pnpm --filter @immich/plugin-core build; then
	mkdir -p $APP/plugins/immich-plugin-core
	cp -a packages/plugin-core/dist packages/plugin-core/manifest.json $APP/plugins/immich-plugin-core/
fi
cp -a LICENSE $APP/
cp -a i18n $APP/../
cd $APP
pnpm store prune
cd -

mkdir -p $APP/machine-learning
"$PIPSH" -f $APP/machine-learning/venv -v 3.12 -s
echo "PATH before any modif: $PATH"
PATHOLD=$PATH
PATH=$APP/machine-learning/venv/bin:$PATHOLD
export PATH=$APP/machine-learning/venv/bin:$PATHOLD
echo "PATH new: $PATH python: `python --version`"
pip3 install uv
cd machine-learning
# The venv of the module (--active needs VIRTUAL_ENV, unset here: uv installed into ./.venv of the build tree)
UV_PROJECT_ENVIRONMENT=$APP/machine-learning/venv uv sync --no-install-project --no-install-workspace --extra cpu --no-cache --link-mode=copy || exit 1
cd ..
PATH=$PATHOLD
export PATH=$PATHOLD
echo "PATH restored: $PATH"
cp -a machine-learning/immich_ml $APP/machine-learning/

mkdir -p $APP/geodata
cd $APP/geodata
wget -nv -O admin1CodesASCII.txt https://download.geonames.org/export/dump/admin1CodesASCII.txt
wget -nv -O admin2Codes.txt https://download.geonames.org/export/dump/admin2Codes.txt
wget -nv -O cities500.zip https://download.geonames.org/export/dump/cities500.zip
WGET https://raw.githubusercontent.com/nvkelso/natural-earth-vector/v5.1.2/geojson/ne_10m_admin_0_countries.geojson
unzip -o cities500.zip
rm cities500.zip
# WGET leaves links into the download cache, which isn't in the image
for F in *; do
	[ -L "$F" ] && { cp --remove-destination "$(readlink "$F")" "$F" || exit 1; }
done
date --iso-8601=seconds | tr -d "\n" > geodata-date.txt

cd $APP

ln -sf /disk/admin/modules/immich/upload $APP/
ln -sf /disk/admin/modules/immich/upload $APP/machine-learning/
