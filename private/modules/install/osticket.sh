#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

cd /usr/local/modules/osticket
ln -sf /disk/admin/modules/osticket/ost-config.php include/ost-config.php
