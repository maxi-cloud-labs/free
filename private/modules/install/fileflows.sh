#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# The release archive of fileflows.com (server and node, .NET dlls, no version in the URL: downloaded each time, not cached
# by WGET) with the ASP.NET Core 10 runtime in $DIR/dotnet, as aliasvault. FFmpeg for the video plugin.
# What the server creates next to itself (Data with the config and sqlite, Logs, Plugins, Templates, Temp, ManuallyAdded) goes to
# /disk/admin/modules/fileflows. It listens on 0.0.0.0:19200 by default
apt-get -y install ffmpeg
cd /home/ai/build
wget -nv -O FileFlows.tar.xz https://fileflows.com/downloads/tarxz
wget https://dot.net/v1/dotnet-install.sh
rm -rf $DIR
mkdir -p $DIR
tar -xJf FileFlows.tar.xz -C $DIR || exit 1
bash /home/ai/build/dotnet-install.sh --channel 10.0 --runtime aspnetcore --install-dir $DIR/dotnet || exit 1
cd $DIR
for D in Data Logs Plugins Templates Temp ManuallyAdded; do
	rm -rf $D
	ln -sf /disk/admin/modules/fileflows/$D $D
done
# The server deletes the upgrade scripts at each start (read-only here): not shipped
rm -f server-upgrade.bat server-upgrade.sh run-agent.bat run-server.bat
[ -f $DIR/Server/FileFlows.Server.dll ] && [ -x $DIR/dotnet/dotnet ] || exit 1
