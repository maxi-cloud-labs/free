#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

# Kong Gateway OSS (Apache-2.0, last open source series 3.9.x), not kong-enterprise-edition (proprietary). Kong publishes the
# arm64 OSS package for Ubuntu only: it runs on Debian 13, but its control file still depends on libpcre3, removed from trixie
# (OpenResty is built with PCRE2): repacked without it. Installs in /usr/local/{bin,kong,openresty,lib,share/lua}
cd /home/ai/build
WGET https://packages.konghq.com/public/gateway-39/deb/ubuntu/pool/noble/main/k/ko/kong_${VERSION}/kong_${VERSION}_arm64.deb
rm -rf kongdeb
dpkg-deb -R kong_${VERSION}_arm64.deb kongdeb || exit 1
sed -i -e "s/^\(Depends:.*\)libpcre3, /\1/" kongdeb/DEBIAN/control
dpkg-deb -b kongdeb kong-repack.deb || exit 1
dpkg -i kong-repack.deb || exit 1
rm -rf kongdeb kong-repack.deb
[ -x /usr/local/bin/kong ] || exit 1
