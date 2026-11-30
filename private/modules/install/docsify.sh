#!/bin/sh

MODULE=$(basename "$0" .sh)
VERSION=$(jq -r .version "$(dirname "$0")/../$MODULE.json")
echo "Installing $MODULE $VERSION"
DIR=/usr/local/modules/$MODULE

cd /usr/local/modules/docsify
npm install
npm run build
RET=$?
if [ $RET = 0 ]; then
	echo "**CLEANING**"
	rm -rf node_modules
fi
