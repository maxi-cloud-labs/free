#!/bin/sh

MODULE=$(basename "$0" .sh)
VERSION=$(jq -r .version "$(dirname "$0")/../$MODULE.json")
echo "Installing $MODULE $VERSION"
DIR=/usr/local/modules/$MODULE

cd /usr/local/modules/fail2banui
go mod tidy
go -o fail2ban-ui cmd/server/main.go
ln -sf /disk/admin/modules/fail2banui/fail2ban-ui.db
ln -sf /disk/admin/modules/fail2banui/fail2ban-ui.db-shm
ln -sf /disk/admin/modules/fail2banui/fail2ban-ui.db-wal
