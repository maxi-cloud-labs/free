#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# A classic site made by create-docusaurus, built in /home/ai/build and served statically from build/ (json path)
mkdir -p /home/ai/build
cd /home/ai/build
rm -rf $MODULE
npx -y create-docusaurus@${VERSION#v} $MODULE classic --javascript --package-manager npm --skip-install
cd $MODULE
# webpackbar of docusaurus 3.9 rejects the ProgressPlugin options of webpack >= 5.103
jq '.overrides.webpack = "5.102.1"' package.json > package.json.new && mv package.json.new package.json
npm install
NODE_OPTIONS="--max-old-space-size=2048" npm run build || exit 1
rm -rf $DIR
mkdir -p $DIR
cp -a build $DIR/
