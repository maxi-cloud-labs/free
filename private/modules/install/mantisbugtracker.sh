#!/bin/sh

MODULE=$(basename "$0" .sh)
VERSION=$(jq -r .version "$(dirname "$0")/../$MODULE.json")
echo "Installing $MODULE $VERSION"
DIR=/usr/local/modules/$MODULE

cd /usr/local/modules/mantisbugtracker
composer -n install
mv config config.bak
ln -sf /disk/admin/modules/mantisbugtracker/config
