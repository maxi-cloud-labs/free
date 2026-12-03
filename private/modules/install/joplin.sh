#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# Joplin Server only, as Dockerfile.server: a build tree with just the server packages of the monorepo
FILE=joplin-${VERSION}.tar.gz
cd /home/ai/build
WGET https://github.com/laurent22/joplin/archive/refs/tags/${VERSION}.tar.gz $FILE
rm -rf /home/ai/build/joplin-src /home/ai/build/$MODULE
mkdir -p /home/ai/build/joplin-src /home/ai/build/$MODULE/packages /home/ai/build/$MODULE/.yarn
tar -xzf $FILE -C /home/ai/build/joplin-src --strip-components=1
cd /home/ai/build/joplin-src
cp -a .yarn/releases .yarn/patches /home/ai/build/$MODULE/.yarn/
cp -a package.json .yarnrc.yml yarn.lock gulpfile.js tsconfig.json /home/ai/build/$MODULE/
for P in turndown turndown-plugin-gfm fork-htmlparser2 fork-sax fork-uslug htmlpack renderer tools utils lib server; do
	cp -a packages/$P /home/ai/build/$MODULE/packages/
done
cd /home/ai/build/$MODULE
rm -rf /home/ai/build/joplin-src
sed -i '/onenote-converter/d' packages/lib/package.json
# Listen on localhost only (Apache in front)
sed -i 's/app.listen(config().port);/app.listen(config().port, "127.0.0.1");/' packages/server/src/app.ts
corepack enable
# sharp would build against the system libvips (libvips-dev of other modules) instead of its prebuilt linux-arm64
export SHARP_IGNORE_GLOBAL_LIBVIPS=1
BUILD_SEQUENCIAL=1 yarn install --inline-builds || exit 1
[ -f packages/server/dist/app.js ] || exit 1
rm -rf $DIR
mkdir -p $DIR
rsync -a --exclude .yarn/cache --exclude .yarn/berry ./ $DIR/
# Writable logs/ and temp/ of the server
rm -rf $DIR/packages/server/logs $DIR/packages/server/temp
ln -sfn /disk/admin/modules/joplin/logs $DIR/packages/server/logs
ln -sfn /disk/admin/modules/joplin/temp $DIR/packages/server/temp
