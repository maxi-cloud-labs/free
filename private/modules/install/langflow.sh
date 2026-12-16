#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

cd /home/ai
# clickhouse-connect 0.7.19 (of langflow-base) has no cp313 wheel and its sdist doesn't build: python 3.12
"$PIPSH" -f $DIR -v 3.12 -s
$DIR/bin/pip install uv || exit 1
$DIR/bin/uv pip install --python $DIR/bin/python langflow==$VERSION
