#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

FILE=metabase-${VERSION}.jar
cd /home/ai/build
WGET https://downloads.metabase.com/${VERSION}/metabase.jar $FILE
mkdir -p $DIR
cp $FILE $DIR/metabase.jar
