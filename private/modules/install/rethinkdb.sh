#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

cd /home/ai/build
WGET https://download.rethinkdb.com/repository/debian-trixie/pool/r/rethinkdb/rethinkdb_${VERSION}~0trixie_arm64.deb
dpkg -i rethinkdb*.deb
