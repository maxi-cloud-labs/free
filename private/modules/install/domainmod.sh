#!/bin/sh

MODULE=$(basename "$0" .sh)
VERSION=$(jq -r .version "$(dirname "$0")/../$MODULE.json")
echo "Installing $MODULE $VERSION"
DIR=/usr/local/modules/$MODULE

ln -sf /disk/admin/modules/domainmod/config.inc.php /usr/local/modules/domainmod/_includes/
