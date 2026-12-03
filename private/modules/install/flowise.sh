#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

mkdir -p $DIR
cd $DIR
npm init -y
# better-sqlite3 9.x doesn't build with the headers of node 24 (C++20): the 12.x line does
jq '.overrides = {"better-sqlite3": "^12.11.1"}' package.json > package.json.new && mv package.json.new package.json
npm install flowise@$VERSION
