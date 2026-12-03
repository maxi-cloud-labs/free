#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

cd /home/ai/build
wget -nv https://download.rethinkdb.com/repository/debian-trixie/pool/r/rethinkdb/rethinkdb_2.4.5~0trixie_arm64.deb
dpkg -i rethinkdb*.deb
