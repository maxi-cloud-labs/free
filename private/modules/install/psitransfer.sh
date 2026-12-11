#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# The npm package has no frontend (public/app empty): built from the repository as its Dockerfile does
cd /home/ai/build/cache/clone/psitransfer
cd app
NODE_ENV=dev npm ci || exit 1
npm run build || exit 1
cd ..
rm -rf $DIR
mkdir -p $DIR
cp -a *.js package.json package-lock.json lib lang plugins public $DIR/
cd $DIR
npm ci --omit=dev || exit 1
