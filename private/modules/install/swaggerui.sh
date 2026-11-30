#!/bin/sh

MODULE=$(basename "$0" .sh)
VERSION=$(jq -r .version "$(dirname "$0")/../$MODULE.json")
echo "Installing $MODULE $VERSION"
DIR=/usr/local/modules/$MODULE

mkdir /usr/local/modules/swaggerui
cd /usr/local/modules/swaggerui
npm install swagger-ui-dist
