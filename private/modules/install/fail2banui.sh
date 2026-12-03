#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

cd /home/ai/build/cache/clone/fail2banui
go mod tidy
go build -o fail2ban-ui ./cmd/server
rm -rf $DIR
mkdir -p $DIR
cp fail2ban-ui $DIR/
cd $DIR
ln -sf /disk/admin/modules/fail2banui/fail2ban-ui.db
ln -sf /disk/admin/modules/fail2banui/fail2ban-ui.db-shm
ln -sf /disk/admin/modules/fail2banui/fail2ban-ui.db-wal
