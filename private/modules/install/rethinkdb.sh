#!/bin/sh

MODULE=$(basename "$0" .sh)
VERSION=$(jq -r .version "$(dirname "$0")/../$MODULE.json")
echo "Installing $MODULE $VERSION"
DIR=/usr/local/modules/$MODULE

cd /home/ai/build
wget -nv https://download.rethinkdb.com/repository/debian-trixie/pool/r/rethinkdb/rethinkdb_2.4.5~0trixie_arm64.deb
dpkg -i rethinkdb*.deb
