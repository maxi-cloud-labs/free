#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# The libraries used by postfix-parser
CLONE Privex/python-loghelper HEAD
cd /home/ai/build/cache/clone/python-loghelper
python3 setup.py install
CLONE Privex/python-helpers HEAD
cd /home/ai/build/cache/clone/python-helpers
python3 setup.py install
