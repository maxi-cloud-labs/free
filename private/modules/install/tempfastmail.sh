#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# Symfony 7.4 at 0d269a1: the last commit for php 8.4 (a9d8450 requires php 8.5), React front built by webpack encore.
# As the Dockerfile without frankenphp: Apache2 + mod_php on public/ (FallbackResource of the json).
# var/, sqlite/, public/uploads and .env.local live in /disk/admin/modules/tempfastmail
apt-get -y install php-intl php-sqlite3 php-xml php-mbstring php-zip php-apcu
rm -rf /home/ai/build/$MODULE
cp -a /home/ai/build/cache/clone/$MODULE /home/ai/build/$MODULE
cd /home/ai/build/$MODULE
# The auto-scripts (cache:clear, assets:install) need the kernel: run after, without the dev bundles. As root, composer
# disables its plugins (symfony/runtime writes vendor/autoload_runtime.php) without COMPOSER_ALLOW_SUPERUSER
COMPOSER_ALLOW_SUPERUSER=1 APP_ENV=prod composer -n install --no-dev --optimize-autoloader --no-scripts || exit 1
# The kernel opens the database (sqlite/data.db of .env, folder not in the repository)
mkdir -p sqlite
APP_ENV=prod APP_DEBUG=0 php bin/console assets:install public --no-interaction || exit 1
# @symfony/ux-react comes from vendor/ (file: dependency)
npm ci || exit 1
npm run build || exit 1
rm -rf $DIR
mkdir -p $DIR
rsync -a --exclude node_modules --exclude /assets --exclude /var --exclude /sqlite --exclude /public/uploads --exclude /.git* \
	--exclude /.github --exclude /docs --exclude /frankenphp --exclude /Dockerfile --exclude "/docker-compose*" --exclude /Makefile \
	--exclude /.env.dev --exclude /.clone ./ $DIR/
cp -a public/uploads $DIR/public/uploads.default
rm -rf /home/ai/build/$MODULE
ln -sf /disk/admin/modules/tempfastmail/var $DIR/var
ln -sf /disk/admin/modules/tempfastmail/sqlite $DIR/sqlite
ln -sf /disk/admin/modules/tempfastmail/uploads $DIR/public/uploads
ln -sf /disk/admin/modules/tempfastmail/env.local $DIR/.env.local
[ -f $DIR/public/build/manifest.json ] && [ -f $DIR/vendor/autoload.php ] || exit 1
