#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# sqlite3 by dbconfig (the database of the reset is in /disk/admin/modules/redmine). Served by puma (services/redmine.service, as the
# redmine-puma-default.service example of the package), not passenger
debconf-set-selections < "$(dirname "$0")/../../preseed_redmine.cfg" || exit 1
apt-get -y install redmine puma
[ -x /usr/bin/puma ] && [ -d /usr/share/redmine ] || exit 1
