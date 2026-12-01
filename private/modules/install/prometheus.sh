#!/bin/sh

MODULE=$(basename "$0" .sh)
VERSION=$(jq -r .version "./../$\MODULE.json")
echo "Installing $MODULE $VERSION"
DIR=/usr/local/modules/$MODULE

apt-get -y install prometheus
systemctl disable prometheus
