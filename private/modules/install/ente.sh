#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

cd /home/ai/build/cache/clone/ente/server
go mod tidy
go build -o museum cmd/museum/main.go
go build -o keys tools/gen-random-keys/main.go
# The server: binaries and the files it reads from its working directory
rm -rf $DIR
mkdir -p $DIR/server
for F in museum keys configurations migrations mail-templates web-templates; do
	[ -e $F ] && cp -a $F $DIR/server/
done
ln -sf /disk/admin/modules/ente/museum.yaml $DIR/server/
cd ../web
# The wasm packages (wasm-pack of their package.json) with the toolchains of upstream: the wasm32 std of Debian advertises
# reference-types, which puts wasm-bindgen in externref mode ("failed to find the __wbindgen_externref_table_dealloc function",
# setup 2026-12-16: auth, cast, ensu and photos not built). rustup stable + wasm32, and for cast the nightly of its
# rust-toolchain.toml with rust-src (-Z build-std: the Chromecast browsers need plain wasm)
export RUSTUP_HOME=/home/ai/build/cache/rustup CARGO_HOME=/home/ai/build/cache/cargo
if [ ! -x $CARGO_HOME/bin/rustup ]; then
	curl -sSf https://sh.rustup.rs | sh -s -- -y --profile minimal --default-toolchain none --no-modify-path || exit 1
fi
export PATH=$CARGO_HOME/bin:/usr/local/bin:/usr/bin:/bin
rustup toolchain install stable --profile minimal --target wasm32-unknown-unknown || exit 1
rustup default stable
NIGHTLY=$(sed -n 's/^channel = "\(.*\)"/\1/p' ../rust/bindings/wasm/cast/rust-toolchain.toml)
rustup toolchain install "$NIGHTLY" --profile minimal --component rust-src --target wasm32-unknown-unknown || exit 1
# packageManager is npm (package-lock.json)
npm ci || exit 1

# The API origin is inlined by Next at build time (window.env of older versions no longer reaches it: setup 2026-12-16 called
# api.ente.com): a placeholder, replaced by <origin of the page>/api, which each web app proxies to museum (json): same origin,
# so no CORS preflight and the maxi login cookie applies (ente.<domain> from another origin got 403 without it)
export NEXT_PUBLIC_ENTE_ENDPOINT=https://ente-endpoint.invalid
EXPR='(window.location.origin+"/api")'
for A in auth cast ensu photos; do
	echo "*********************"
	echo $A
	if ! npm run build:$A; then
		# cast is only the Chromecast receiver
		[ $A = cast ] && continue
		exit 1
	fi
	find apps/$A/out -name "*.js" -exec sed -i "s|\"https://ente-endpoint.invalid\"|$EXPR|g" {} \;
	grep -rq "ente-endpoint.invalid" apps/$A/out && { echo "ente: endpoint placeholder left in $A"; exit 1; }
	rm -rf /usr/local/modules/ente$A
	cp -a apps/$A/out /usr/local/modules/ente$A
done

#yarn build:payments

#yarn build:accounts
#find apps/accounts/out -name "*.js" -exec sed -i 's/[a-zA-Z0-9]\+.env.NEXT_PUBLIC_ENTE_ENDPOINT/window.env.NEXT_PUBLIC_ENTE_ENDPOINT/g' {} \;
#find apps/accounts/out -name "*.html" -exec sed -i 's@</head>@<script>window.env = { NEXT_PUBLIC_ENTE_ENDPOINT: window.location.protocol + "//" + window.location.hostname.replace("enteaccounts.", "ente.") };</script></head>@' {} \;
#rm -rf /usr/local/modules/enteaccounts
#cp -a apps/accounts/out /usr/local/modules/enteaccounts

#yarn build:embed
#find apps/embed/out -name "*.js" -exec sed -i 's/[a-zA-Z0-9]\+.env.NEXT_PUBLIC_ENTE_ENDPOINT/window.env.NEXT_PUBLIC_ENTE_ENDPOINT/g' {} \;
#find apps/embed/out -name "*.html" -exec sed -i 's@</head>@<script>window.env = { NEXT_PUBLIC_ENTE_ENDPOINT: window.location.protocol + "//" + window.location.hostname.replace("enteembed.", "ente.") };</script></head>@' {} \;
#rm -rf /usr/local/modules/enteembed
#cp -a apps/embed/out /usr/local/modules/enteembed

#yarn build:share
#find apps/share/out -name "*.js" -exec sed -i 's/[a-zA-Z0-9]\+.env.NEXT_PUBLIC_ENTE_ENDPOINT/window.env.NEXT_PUBLIC_ENTE_ENDPOINT/g' {} \;
#find apps/share/out -name "*.html" -exec sed -i 's@</head>@<script>window.env = { NEXT_PUBLIC_ENTE_ENDPOINT: window.location.protocol + "//" + window.location.hostname.replace("enteshare.", "ente.") };</script></head>@' {} \;
#rm -rf /usr/local/modules/enteshare
#cp -a apps/share/out /usr/local/modules/enteshare

#rm -rf apps

cd ../cli
go mod tidy
go build -o /usr/local/bin/ente main.go
