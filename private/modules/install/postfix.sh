#!/bin/sh

MODULE=$(basename "$0" .sh)
VERSION=$(jq -r .version "$(dirname "$0")/../$MODULE.json")
echo "Installing $MODULE $VERSION"
DIR=/usr/local/modules/$MODULE

cat $PP/preseed_postfix.cfg | debconf-set-selections
apt-get -y install postfix swaks s-nail
