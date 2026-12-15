#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset prometheus##################"
D=/disk/admin/modules/prometheus
PORT=8232

systemctl stop prometheus.service
rm -rf $D
mkdir -p $D/data
chown -R prometheus:prometheus $D
# 9090 (its default) is cockpit's: 127.0.0.1:8232 behind Apache, the metrics on /disk. Its own scrape job follows the port
echo "ARGS=\"--web.listen-address=127.0.0.1:${PORT} --storage.tsdb.path=$D/data\"" > /etc/default/prometheus
sed -i "s|- targets: \['localhost:9090'\]|- targets: ['localhost:${PORT}']|" /etc/prometheus/prometheus.yml
systemctl start prometheus.service
systemctl enable prometheus.service

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
