#!/bin/sh

MODULE=$(basename "$0" .sh)
VERSION=$(jq -r .version "$(dirname "$0")/../$MODULE.json")
echo "Installing $MODULE $VERSION"
DIR=/usr/local/modules/$MODULE

mkdir /usr/local/modules/rediscommander
cd /usr/local/modules/rediscommander
npm install redis-commander
