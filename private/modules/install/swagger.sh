#!/bin/sh

MODULE=$(basename "$0" .sh)
VERSION=$(jq -r .version "$(dirname "$0")/../$MODULE.json")
echo "Installing $MODULE $VERSION"
DIR=/usr/local/modules/$MODULE

 wget -nv --show-progress --progress=bar:force:noscroll https://repo1.maven.org/maven2/io/swagger/codegen/v3/swagger-codegen-cli/3.0.78/swagger-codegen-cli-3.0.78.jar -O /usr/local/bin/swagger-codegen-cli.jar
