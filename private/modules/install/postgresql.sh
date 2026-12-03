#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

apt-get -y install postgresql
apt-get -y install postgresql-17-pgvector
