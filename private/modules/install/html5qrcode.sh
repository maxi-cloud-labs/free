#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

cd /home/ai/build/cache/clone/html5qrcode
npm ci
npm run build
# Only the demo page and the built library
rm -rf $DIR
mkdir -p $DIR
cp -a examples/html5/. $DIR/
cp dist/html5-qrcode.min.js $DIR/
