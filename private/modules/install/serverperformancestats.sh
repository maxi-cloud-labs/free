#!/bin/sh

MODULE=$(basename "$0" .sh)
VERSION=$(jq -r .version "$(dirname "$0")/../$MODULE.json")
echo "Installing $MODULE $VERSION"
DIR=/usr/local/modules/$MODULE

wget -nv -O /usr/local/bin/serverperformancestats.sh https://raw.githubusercontent.com/janisadhi/Server_Performance_Stats/refs/heads/main/scripts.sh
