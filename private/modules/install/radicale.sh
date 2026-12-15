#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

apt-get -y install radicale python3-bcrypt
# Run by services/radicale.service (/etc/systemd/system, same name) with the files in /disk/admin/modules/radicale
systemctl disable radicale
