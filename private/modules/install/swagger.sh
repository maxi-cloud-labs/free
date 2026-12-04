#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

cd /home/ai/build
WGET https://repo1.maven.org/maven2/io/swagger/codegen/v3/swagger-codegen-cli/3.0.86/swagger-codegen-cli-3.0.86.jar
install -m 644 swagger-codegen-cli-3.0.86.jar /usr/local/bin/swagger-codegen-cli.jar
