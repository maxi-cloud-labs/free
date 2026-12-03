#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

cd /usr/local/modules
wget -nv -O phplist-3.7.0.tgz https://downloads.sourceforge.net/project/phplist/phplist/3.7.0/phplist-3.7.0.tgz
tar -xpf phplist-*
rm phplist-*.tgz
mv phplist-* phplist
