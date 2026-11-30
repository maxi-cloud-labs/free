#!/bin/sh

MODULE=$(basename "$0" .sh)
VERSION=$(jq -r .version "$(dirname "$0")/../$MODULE.json")
echo "Installing $MODULE $VERSION"
DIR=/usr/local/modules/$MODULE

cd /usr/local/modules/minio
make
cp minio /usr/local/bin/
cd /home/ai
rm -rf /usr/local/modules/minio
