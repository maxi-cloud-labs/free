#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# An app made by create-nocobase-app (postgres dialect), production dependencies only. .env and storage/ are on /disk
cd /home/ai/build
rm -rf $MODULE
npx -y create-nocobase-app@${VERSION#v} $MODULE --skip-dev-dependencies -d postgres -e APP_ENV=production || exit 1
cd $MODULE
yarn install --production --frozen-lockfile || yarn install --production || exit 1
# The cli renders dist/client/index.html from the env at every start (read-only here): rendered once with the values of the reset,
# then only rewritten when they differ
U=node_modules/@nocobase/cli/src/util.js
sed -i "s|^  fs.writeFileSync(file, replacedData, 'utf-8');|  if (fs.readFileSync(file, 'utf-8') !== replacedData) fs.writeFileSync(file, replacedData, 'utf-8');|" $U
grep -q "!== replacedData" $U || exit 1
APP_PACKAGE_ROOT=$(pwd)/node_modules/@nocobase/app APP_PUBLIC_PATH=/ API_CLIENT_STORAGE_TYPE=localStorage API_CLIENT_STORAGE_PREFIX=NOCOBASE_ API_BASE_PATH=/api/ WS_PATH=/ws \
	node -e 'require("@nocobase/cli/src/util.js").buildIndexHtml()' || exit 1
rm -rf $DIR
mkdir -p $DIR
rsync -a --exclude /.env --exclude /storage ./ $DIR/
cp -a storage $DIR/storage.bak
ln -sf /disk/admin/modules/nocobase/env $DIR/.env
ln -sf /disk/admin/modules/nocobase/storage $DIR/storage
# The cli rewrites tsconfig.paths.json at every start
ln -sf /disk/admin/modules/nocobase/tsconfig.paths.json $DIR/tsconfig.paths.json
