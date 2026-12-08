#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

cd /home/ai/build/cache/clone/prettier
yes | yarn install
yarn build
# The CLI only, from the built package; packed first: "npm install -g <folder>" only links the folder (a link into the build
# cache in the image, dangling for admin: llama-server died on it walking /usr/local/bin)
cd dist/prettier
TGZ=$(npm pack --silent | tail -n 1)
npm install -g "./$TGZ" || exit 1
rm -f "$TGZ"
