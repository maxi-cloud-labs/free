#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# The server: Go binary of the release, in $DIR
V=${VERSION#v}
cd /home/ai/build
WGET https://github.com/livekit/livekit/releases/download/${VERSION}/livekit_${V}_linux_arm64.tar.gz
rm -rf $DIR
mkdir -p $DIR
tar -xzf livekit_${V}_linux_arm64.tar.gz -C $DIR livekit-server || exit 1
chmod 755 $DIR/livekit-server

# LiveKit Meet (Next.js), the web page of the module, in $DIR/meet: no release, a commit of its main branch. Server settings at
# runtime (env of the reset)
MEET=489508e4
CLONE livekit-examples/meet $MEET livekitmeet || exit 1
rm -rf /home/ai/build/$MODULE
cp -a /home/ai/build/cache/clone/livekitmeet /home/ai/build/$MODULE
cd /home/ai/build/$MODULE
# Git LFS files (the background images): the clone has their pointers only. Raw files of media.githubusercontent.com, checked
# against the sha256 of the pointer
for F in $(grep -rl --exclude-dir=node_modules "^version https://git-lfs.github.com/spec/v1" .); do
	OID=$(sed -n "s/^oid sha256://p" "$F")
	curl -sfL -o "$F.lfs" "https://media.githubusercontent.com/media/livekit-examples/meet/$MEET/${F#./}" || exit 1
	echo "$OID  $F.lfs" | sha256sum -c - > /dev/null || { echo "livekit: bad LFS file $F"; exit 1; }
	mv "$F.lfs" "$F"
done
P=/home/ai/build/cache/pnpm-10.18.2
[ -x $P/node_modules/.bin/pnpm ] || (cd /home/ai/build && npm install --prefix $P --no-save pnpm@10.18.2) || exit 1
CI=true $P/node_modules/.bin/pnpm install --frozen-lockfile || exit 1
NEXT_TELEMETRY_DISABLED=1 $P/node_modules/.bin/pnpm build || exit 1
[ -d .next ] || exit 1
rm -rf node_modules .next/cache
CI=true $P/node_modules/.bin/pnpm install --prod --frozen-lockfile || exit 1
mkdir -p $DIR/meet
rsync -a --exclude .git ./ $DIR/meet/
cd /home/ai/build
rm -rf /home/ai/build/$MODULE
[ -x $DIR/meet/node_modules/.bin/next ] || exit 1
