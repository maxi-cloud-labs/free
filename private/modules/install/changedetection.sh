#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

apt-get -y install libxslt1-dev libxml2-dev
cd /home/ai
"$PIPSH" -f $DIR -s
$DIR/bin/pip install changedetection.io==$VERSION
