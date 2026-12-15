#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

apt-get -y install wordpress php-mysql
# wp-content of the reset in /disk, served inside the folder of the module (its permissions apply, followSymLinks)
ln -sfn /disk/admin/modules/wordpress/wp-content /usr/share/wordpress/wp-content-maxi
