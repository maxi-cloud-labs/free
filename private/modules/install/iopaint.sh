#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

cd /home/ai
"$PIPSH" -f $DIR -s -v 3.11
$DIR/bin/pip install iopaint==$VERSION
