#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

apt-get -y install python3-dev python3-babel python3-venv python-is-python3 uwsgi uwsgi-plugin-python3 git build-essential libxslt-dev zlib1g-dev libffi-dev libssl-dev

# Source tree and its venv in $DIR (a venv can't be moved)
rm -rf $DIR
mkdir -p $DIR
rsync -a --exclude .git --exclude tests /home/ai/build/cache/clone/searxng/ $DIR/
cd $DIR
/home/ai/rootfs/usr/local/modules/_core_/pip.sh -f $DIR/penv -s
$DIR/penv/bin/pip install setuptools wheel
$DIR/penv/bin/pip install -r requirements.txt
$DIR/penv/bin/pip install --use-pep517 --no-build-isolation .
