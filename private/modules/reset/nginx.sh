#!/bin/sh

if [ "$(id -u)" = "0" ]; then
	echo "You should not be root"
	exit 0
fi

echo "#Reset nginx##################"
D=/disk/admin/modules/nginx

systemctl stop nginx.service
# http.d, main.d and conf.d kept: the files of nginxproxymanager (its reset writes them)
rm -rf $D/www $D/logs $D/tmp $D/nginx.conf $D/nginx.pid
mkdir -p $D/www $D/logs $D/tmp $D/http.d $D/main.d $D/conf.d
cat > $D/www/index.html << EOF
<html>
<body>
NGINX is working. You can edit this home page in the folder: $D/www<br><br>
Configuration: $D/nginx.conf, other sites in $D/http.d/*.conf (nginxproxymanager writes its hosts there).<br><br>
Go to your <a href="/m/">apps portal</a>.
</body>
</html>
EOF
# Apache2 has 80/443: 8080 (http) here, 8443 for the TLS sites of nginxproxymanager. Run as admin (no user directive),
# pid, logs and temp files in $D. Relative includes (conf.d/...) are relative to $D
cat > $D/nginx.conf << EOF
pid $D/nginx.pid;
error_log $D/logs/error.log warn;
worker_processes auto;
pcre_jit on;
include /etc/nginx/modules-enabled/*.conf;

events {
	worker_connections 512;
}

http {
	include /etc/nginx/mime.types;
	default_type application/octet-stream;
	sendfile on;
	tcp_nopush on;
	server_tokens off;
	access_log $D/logs/access.log;
	client_body_temp_path $D/tmp/body;
	proxy_temp_path $D/tmp/proxy;
	fastcgi_temp_path $D/tmp/fastcgi;
	uwsgi_temp_path $D/tmp/uwsgi;
	scgi_temp_path $D/tmp/scgi;

	# Test page (Apache2 proxies https://nginx.<domain> here)
	server {
		listen 8080 default_server;
		listen [::]:8080 default_server;
		server_name _;
		root $D/www;
		index index.html;
	}

	include $D/http.d/*.conf;
}

include $D/main.d/*.conf;
EOF
chmod -R g+w $D
systemctl reset-failed nginx.service 2> /dev/null
systemctl start nginx.service
systemctl enable nginx.service
for I in $(seq 15); do
	curl -s http://127.0.0.1:8080/ | grep -q "NGINX is working" && break
	[ $I -eq 15 ] && echo "nginx: no answer on 8080"
	sleep 1
done

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
