#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# As dockerfiles/all-in-one/Dockerfile of the project: the rust core in wasm (wasm-pack), the web client (vite), the .NET 10 services
# (api, admin, smtp, taskrunner, installcli for the admin password hash) with the asp.net runtime in $DIR/dotnet. The web client
# is static (served by Apache from $DIR/client, its appsettings.json written by the reset), /api and /admin go to the services.
FILE=aliasvault-${VERSION}.tar.gz
B=/home/ai/build/$MODULE
cd /home/ai/build
WGET https://github.com/aliasvault/aliasvault/archive/refs/tags/${VERSION}.tar.gz $FILE
WGET https://dot.net/v1/dotnet-install.sh
rm -rf $B
mkdir $B
tar -xzf $FILE -C $B --strip-components=1
apt-get -y install build-essential clang llvm libkrb5-3 libgssapi-krb5-2

# Rust core → wasm for the web client
export RUSTUP_HOME=/home/ai/build/cache/rustup CARGO_HOME=/home/ai/build/cache/cargo
if [ ! -x $CARGO_HOME/bin/rustup ]; then
	curl -sSf https://sh.rustup.rs | sh -s -- -y --profile minimal --default-toolchain none --no-modify-path || exit 1
fi
export PATH=$CARGO_HOME/bin:/usr/local/bin:/usr/bin:/bin
rustup toolchain install stable --profile minimal || exit 1
rustup default stable
rustup target add wasm32-unknown-unknown || exit 1
[ -x $CARGO_HOME/bin/wasm-pack ] || cargo install wasm-pack --locked || exit 1
cd $B/core
bash ./build-and-distribute.sh --web || exit 1
cd $B/apps/web
npm ci --no-audit --no-fund || exit 1
npm run build || exit 1

# .NET services (SDK in the build cache, runtime in $DIR)
DN=/home/ai/build/cache/dotnet
bash /home/ai/build/dotnet-install.sh --channel 10.0 --install-dir $DN || exit 1
export DOTNET_ROOT=$DN DOTNET_CLI_TELEMETRY_OPTOUT=1 DOTNET_NOLOGO=1 PATH=$DN:$PATH
cd $B/apps/server
# The SMTP service listens on 25/587 hardcoded (postfix has them): 8204/8205 on 127.0.0.1, postfix relays the alias domains to it
sed -i 's|\.Port(25, false)|.Port(8204, false)|; s|\.Port(587, false)|.Port(8205, false)|' AliasVault.SmtpService/Program.cs
grep -q "Port(8204, false)" AliasVault.SmtpService/Program.cs || exit 1
rm -rf $DIR
mkdir -p $DIR
for P in AliasVault.Api:api AliasVault.Admin:admin AliasVault.SmtpService:smtp AliasVault.TaskRunner:taskrunner Utilities/AliasVault.InstallCli:installcli; do
	dotnet publish ${P%%:*}/$(basename ${P%%:*}).csproj -c Release -o $DIR/${P##*:} || exit 1
done
find $DIR -name "*.pdb" -delete
find $DIR -name "*.xml" -not -name "*.deps.json" -delete
find $DIR -name "*.Development.json" -delete
find $DIR -name "web.config" -delete
bash /home/ai/build/dotnet-install.sh --channel 10.0 --runtime aspnetcore --install-dir $DIR/dotnet || exit 1
cp -a $B/apps/web/dist $DIR/client
ln -sfn /disk/admin/modules/aliasvault/appsettings.json $DIR/client/appsettings.json
