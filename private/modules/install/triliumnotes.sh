#!/bin/sh

MODULE=$(basename "$0" .sh)
VERSION=$(jq -r .version "$(dirname "$0")/../$MODULE.json")
echo "Installing $MODULE $VERSION"
DIR=/usr/local/modules/$MODULE

cd /home/ai/build
wget -nv https://github.com/TriliumNext/Trilium/releases/download/v0.108.0/TriliumNotes-Server-v0.108.0-linux-arm64.tar.xz
tar -xJpf TriliumNotes-Server*
mv TriliumNotes-Server-0.*/ /usr/local/modules/triliumnotes
rm -rf /usr/local/modules/triliumnotes/node
