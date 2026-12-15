#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# Apache2 keeps 80/443: nginx is the module's own service (services/nginx.service, user admin, 8080/8443, config in
# /disk/admin/modules/nginx), the nginx.service of the package is replaced. Stream module for the streams of nginxproxymanager
apt-get -y install nginx libnginx-mod-stream
systemctl disable nginx
# The SysV script of the package: systemctl enable (by the reset, user admin) would run update-rc.d and fail
update-rc.d -f nginx remove
rm -f /etc/init.d/nginx
