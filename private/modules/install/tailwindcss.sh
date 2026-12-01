#!/bin/sh

MODULE=$(basename "$0" .sh)
VERSION=$(jq -r .version "./../$\MODULE.json")
echo "Installing $MODULE $VERSION"
DIR=/usr/local/modules/$MODULE

npm -g install tailwindcss
