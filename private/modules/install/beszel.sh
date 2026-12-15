#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# The hub, and the agent of the system itself (services/beszelagent.service, registered by the reset). The agents of
# other systems are installed there
FILE=beszel_linux_arm64-${VERSION}.tar.gz
cd /home/ai/build
WGET https://github.com/henrygd/beszel/releases/download/${VERSION}/beszel_linux_arm64.tar.gz $FILE
tar -xzf $FILE -C /usr/local/bin beszel
FILE=beszel-agent_linux_arm64-${VERSION}.tar.gz
WGET https://github.com/henrygd/beszel/releases/download/${VERSION}/beszel-agent_linux_arm64.tar.gz $FILE
tar -xzf $FILE -C /usr/local/bin beszel-agent
