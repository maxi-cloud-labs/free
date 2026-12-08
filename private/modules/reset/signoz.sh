#!/bin/sh

if [ "$(id -u)" = "0" ]; then
	echo "You should not be root"
	exit 0
fi

echo "#Reset signoz##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
EMAIL="admin@${CLOUDNAME}.maxi.cloud"
PRIMARY="$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json).maxi.cloud"
PASSWD=$(pwgen -s -B -c -y -n -r "\"\!\'\`\$@~#%^&*()+={[}]|:;<>?/" 12 1)

systemctl stop signoz.service
rm -rf /disk/admin/modules/signoz
mkdir /disk/admin/modules/signoz
cat > /disk/admin/modules/signoz/config.yaml << EOF
instrumentation:
  logs:
    level: info
  traces:
    enabled: false
    processors:
      batch:
        exporter:
          otlp:
            endpoint: localhost:4317
  metrics:
    enabled: false

pprof:
  enabled: false

# The port of the module (8113 was the prometheus exporter of the metrics, the UI on the default 0.0.0.0:8080)
apiserver:
  address: 127.0.0.1:8113

web:
  enabled: true
  prefix: /
  directory: /usr/local/modules/signoz/web

sqlstore:
  provider: sqlite
  max_open_conns: 100
  sqlite:
    path: /disk/admin/modules/signoz/signoz.db
    mode: delete
    busy_timeout: 10s

alertmanager:
  signoz:
    external_url: https://${PRIMARY}
    global:
      smtp_from: ${EMAIL}
      smtp_smarthost: localhost:465
      smtp_require_tls: false
      smtp_tls_config:
        insecure_skip_verify: true

EOF
systemctl start signoz.service
systemctl enable signoz.service
# First user (admin of a new organization), as the signup page does
for I in $(seq 60); do
	curl -sf -o /dev/null http://127.0.0.1:8113/api/v1/health && break
	sleep 5
done
curl -s -o /dev/null -w "signoz register %{http_code}\n" -X POST -H "Content-Type: application/json" -d "{\"name\":\"${CLOUDNAME}\",\"orgDisplayName\":\"${CLOUDNAME}\",\"email\":\"${EMAIL}\",\"password\":\"${PASSWD}\"}" http://127.0.0.1:8113/api/v1/register
echo "{\"email\":\"${EMAIL}\", \"password\":\"${PASSWD}\"}" > /disk/admin/modules/_config_/signoz.json

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
