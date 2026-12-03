#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# As compose.yaml without docker: the Go server serves the Vue build (FRONTEND_DIST), mongodb of the mongodb module
CLONE schej-it/timeful $VERSION $MODULE || exit 1
cd /home/ai/build/cache/clone/$MODULE
# Listen on localhost only (Apache in front), port of the module
sed -i 's/router.Run(":3002")/router.Run("127.0.0.1:8183")/' server/main.go
cd frontend
npm ci
npm run build || exit 1
cd ../server
go build -buildvcs=false -o server . || exit 1
rm -rf $DIR
mkdir -p $DIR/frontend
cp server $DIR/
cp -a ../frontend/dist $DIR/frontend/
