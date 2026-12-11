#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

cd /home/ai
"$PIPSH" -f $DIR -s
$DIR/bin/pip install sqlite-web==$VERSION
