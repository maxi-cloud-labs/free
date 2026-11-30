#!/bin/sh

MODULE=$(basename "$0" .sh)
VERSION=$(jq -r .version "$(dirname "$0")/../$MODULE.json")
echo "Installing $MODULE $VERSION"
DIR=/usr/local/modules/$MODULE

mkdir /usr/local/modules/redoc
cd /usr/local/modules/redoc
npm install redoc @redocly/cli
