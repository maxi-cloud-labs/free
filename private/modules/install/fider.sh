#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# As the Dockerfile of the project: Go server, SSR script and webpack UI; only what /app holds is copied
FILE=fider-${VERSION}.tar.gz
cd /home/ai/build
WGET https://github.com/getfider/fider/archive/refs/tags/${VERSION}.tar.gz $FILE
rm -rf /home/ai/build/$MODULE
mkdir /home/ai/build/$MODULE
tar -xzf $FILE -C /home/ai/build/$MODULE --strip-components=1
cd /home/ai/build/$MODULE
go build -ldflags "-s -w" -o fider . || exit 1
npm ci --maxsockets 1
npx lingui extract public/
npx lingui compile
NODE_ENV=production node esbuild.config.js || exit 1
NODE_ENV=production npx webpack-cli || exit 1
rm -rf $DIR
mkdir -p $DIR
cp -a migrations views locale LICENSE fider favicon.png dist robots.txt ssr.js $DIR/
