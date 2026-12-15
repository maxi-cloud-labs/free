#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

apt-get -y install libxslt1-dev libxml2-dev
cd /home/ai
"$PIPSH" -f $DIR -s
$DIR/bin/pip install changedetection.io==$VERSION
# No Hacker News among the default watches of a new datastore: its add_watch call is 3 lines (url, tag, extras)
F=$(ls $DIR/lib/python3*/site-packages/changedetectionio/store.py)
sed -i "/self.add_watch(url='https:\/\/news.ycombinator.com\/',/,+2d" $F
grep -q "ycombinator" $F && exit 1
rm -f $(dirname $F)/__pycache__/store.*.pyc
