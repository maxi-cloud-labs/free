#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# As docker/alpine/Dockerfile without caddy/php-fpm: composer + vite build, tusd for the resumable uploads.
# storage/ and .env are linked to /disk/admin/modules/erugo
apt-get -y install php-cli php-sqlite3 php-gd php-curl php-mbstring php-xml php-zip php-bcmath php-intl ffmpeg
FILE=erugo-${VERSION}.tar.gz
TUSD=tusd_linux_arm64-v2.10.4.tar.gz
cd /home/ai/build
WGET https://github.com/ErugoOSS/Erugo/archive/refs/tags/${VERSION}.tar.gz $FILE
WGET https://github.com/tus/tusd/releases/download/v2.10.4/tusd_linux_arm64.tar.gz $TUSD
rm -rf /home/ai/build/$MODULE
mkdir /home/ai/build/$MODULE
tar -xzf $FILE -C /home/ai/build/$MODULE --strip-components=1
cd /home/ai/build/$MODULE
composer -n install --no-dev --optimize-autoloader || exit 1
npm ci
npx vite build || exit 1
rm -rf $DIR
mkdir -p $DIR
rsync -a --exclude node_modules --exclude /tests --exclude /docker --exclude /storage --exclude /.env ./ $DIR/
tar -xzf /home/ai/build/$TUSD -C /home/ai/build
install -m 755 /home/ai/build/tusd_linux_arm64/tusd $DIR/tusd
rm -rf /home/ai/build/tusd_linux_arm64 /home/ai/build/$MODULE
ln -sf /disk/admin/modules/erugo/storage $DIR/storage
ln -sf /disk/admin/modules/erugo/env $DIR/.env
# The links of start-container
cd $DIR/public
rm -rf storage backgrounds images
ln -s ../storage/app/public storage
ln -s ../storage/app/backgrounds backgrounds
ln -s ../storage/app/public/images images
