#!/bin/sh

if [ "$(id -u)" = "0" ]; then
	echo "You should not be root"
	exit 0
fi

echo "#Reset nginxproxymanager##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
EMAIL="admin@${CLOUDNAME}.maxi.cloud"
PASSWD=$(pwgen -s 14 1)
D=/disk/admin/modules/nginxproxymanager
L=/usr/local/modules/nginxproxymanager
N=/disk/admin/modules/nginx

systemctl stop nginxproxymanager.service
rm -rf $D
# Paths of its prepare script (docker/rootfs/etc/s6-overlay/s6-rc.d/prepare/20-paths.sh)
mkdir -p $D/custom_ssl $D/logs $D/access $D/letsencrypt-acme-challenge
for S in default_host default_www proxy_host redirection_host stream dead_host temp custom; do
	mkdir -p $D/nginx/$S
done
# First admin at the first start (setup.js)
cat > $D/env << EOF
INITIAL_ADMIN_EMAIL=${EMAIL}
INITIAL_ADMIN_PASSWORD=${PASSWD}
EOF
chmod 600 $D/env

# The hosts are served by the nginx module (8080/8443): the includes of its templates (conf.d/include, relative to the
# nginx config) copied there (resolvers.conf written, as 40-dynamic.sh), and its http/stream settings (its nginx.conf)
rm -rf $N/conf.d/include
mkdir -p $N/conf.d
cp -a $L/rootfs/etc/nginx/conf.d/include $N/conf.d/include
echo "resolver $(awk 'BEGIN{ORS=" "} $1=="nameserver" { sub(/%.*$/,"",$2); print ($2 ~ ":")? "["$2"]": $2}' /etc/resolv.conf) valid=10s;" > $N/conf.d/include/resolvers.conf
cat > $N/http.d/nginxproxymanager.conf << EOF
# nginxproxymanager (reset/nginxproxymanager.sh): settings of its nginx.conf, then its hosts
proxy_connect_timeout 90s;
proxy_send_timeout 90s;
proxy_read_timeout 90s;
client_max_body_size 2000m;
server_names_hash_bucket_size 1024;
proxy_http_version 1.1;
proxy_set_header X-Forwarded-Scheme \$scheme;
proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
proxy_set_header Accept-Encoding "";
include conf.d/include/log-proxy.conf;
include conf.d/include/resolvers.conf;
map \$http_x_forwarded_proto \$x_forwarded_proto {
	"http" "http";
	"https" "https";
	default \$scheme;
}
map \$http_x_forwarded_scheme \$x_forwarded_scheme {
	"http" "http";
	"https" "https";
	default \$scheme;
}
# Declares \$server, \$port and \$forward_scheme (log format "proxy", proxy.conf) before any host, as its conf.d/default.conf
server {
	listen 8080;
	listen [::]:8080;
	server_name localhost-nginx-proxy-manager;
	set \$forward_scheme "http";
	set \$server "127.0.0.1";
	set \$port "8080";
	return 404;
}
set_real_ip_from 127.0.0.1;
set_real_ip_from 10.0.0.0/8;
set_real_ip_from 172.16.0.0/12;
set_real_ip_from 192.168.0.0/16;
real_ip_header X-Real-IP;
real_ip_recursive on;
include $D/nginx/custom/http_top[.]conf;
include $D/nginx/default_host/*.conf;
include $D/nginx/proxy_host/*.conf;
include $D/nginx/redirection_host/*.conf;
include $D/nginx/dead_host/*.conf;
include $D/nginx/temp/*.conf;
include $D/nginx/custom/http[.]conf;
EOF
# Streams (TCP/UDP) only with the stream module (libnginx-mod-stream)
rm -f $N/main.d/nginxproxymanager.conf
if ls /etc/nginx/modules-enabled/*stream* > /dev/null 2>&1; then
	cat > $N/main.d/nginxproxymanager.conf << EOF
stream {
	include conf.d/include/log-stream.conf;
	include $D/nginx/stream/*.conf;
	include $D/nginx/custom/stream[.]conf;
}
EOF
fi
systemctl reload nginx.service || echo "nginxproxymanager: nginx reload failed, see $N/logs/error.log"

systemctl reset-failed nginxproxymanager.service 2> /dev/null
systemctl start nginxproxymanager.service
systemctl enable nginxproxymanager.service
for I in $(seq 60); do
	curl -s http://127.0.0.1:8238/api/ | grep -q "OK" && break
	[ $I -eq 60 ] && echo "nginxproxymanager: no answer on 8238"
	sleep 2
done

echo "{\"email\":\"${EMAIL}\", \"password\":\"${PASSWD}\"}" > /disk/admin/modules/_config_/nginxproxymanager.json

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
