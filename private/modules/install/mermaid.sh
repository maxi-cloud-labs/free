#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# The web app of Mermaid is the Mermaid Live Editor (static build in docs/)
FILE=mermaid-live-editor-${VERSION}.tar.gz
cd /home/ai/build
WGET https://github.com/mermaid-js/mermaid-live-editor/archive/${VERSION}.tar.gz $FILE
rm -rf /home/ai/build/mermaid $DIR
mkdir /home/ai/build/mermaid
tar -xzf $FILE -C /home/ai/build/mermaid --strip-components=1
cd /home/ai/build/mermaid
# engines wants node >= 26
jq 'del(.engines)' package.json > package.json.new && mv package.json.new package.json
pnpm install --frozen-lockfile
MERMAID_IS_ENABLED_MERMAID_CHART_LINKS=false MERMAID_ANALYTICS_URL= pnpm build
RET=$?
if [ $RET = 0 ]; then
	echo "**CLEANING**"
	mv docs $DIR
	cd /home/ai/build
	rm -rf /home/ai/build/mermaid
fi
