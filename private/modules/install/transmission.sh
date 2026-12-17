#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

apt-get -y install transmission-common transmission-daemon transmission-cli
sed -i -e "s|^User=.*|User=admin\nEnvironment=TRANSMISSION_HOME=/disk/admin/modules/transmission\nSlice=vpn.slice|" /usr/lib/systemd/system/transmission-daemon.service
# Without the SysV script, "systemctl enable" by admin in the reset doesn't run update-rc.d (permission denied)
rm -f /etc/init.d/transmission-daemon
update-rc.d -f transmission-daemon remove
systemctl daemon-reload
systemctl disable transmission-daemon.service
