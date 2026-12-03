#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

wget -nv -O /usr/local/bin/acme.sh https://raw.githubusercontent.com/acmesh-official/acme.sh/refs/tags/3.1.7/acme.sh
chmod a+x /usr/local/bin/acme.sh
