#!/bin/sh

MODULE=$(basename "$0" .sh)
VERSION=$(jq -r .version "$(dirname "$0")/../$MODULE.json")
echo "Installing $MODULE $VERSION"
DIR=/usr/local/modules/$MODULE

cd /home/ai/build
curl -L -sS --fail https://install.meilisearch.com | sh
chmod a+x meilisearch
mv meilisearch /usr/local/bin/
