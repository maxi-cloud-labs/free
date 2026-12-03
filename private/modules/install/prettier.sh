#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

cd /home/ai/build/cache/clone/prettier
yes | yarn install
yarn build
# The CLI only, from the built package
npm install -g ./dist/prettier
