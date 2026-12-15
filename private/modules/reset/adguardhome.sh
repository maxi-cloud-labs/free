#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset adguardhome##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
PASSWD=$(pwgen -s -B -c -y -n -r "\"\!\'\`\$@~#%^&*()+={[}]|:;<>?/" 12 1)
HASH=$(htpasswd -nbB -C 10 x "${PASSWD}" | cut -d: -f2)

systemctl stop adguardhome.service
rm -rf /disk/admin/modules/adguardhome
mkdir -p /disk/admin/modules/adguardhome
# DNS on 127.0.0.1:5335, moved to <LAN IP>:53 by dns.sh when it is the DNS filter (Settings), the rest are AdGuard Home defaults
cat > /disk/admin/modules/adguardhome/AdGuardHome.yaml << EOF
http:
  address: 127.0.0.1:8157
users:
  - name: ${CLOUDNAME}
    password: ${HASH}
dns:
  bind_hosts:
    - 127.0.0.1
  port: 5335
  upstream_dns:
    - https://dns10.quad9.net/dns-query
schema_version: 34
EOF
chmod 600 /disk/admin/modules/adguardhome/AdGuardHome.yaml
echo "{\"username\":\"${CLOUDNAME}\", \"password\":\"${PASSWD}\"}" > /disk/admin/modules/_config_/adguardhome.json
chown admin:admin /disk/admin/modules/_config_/adguardhome.json
chown -R admin:admin /disk/admin/modules/adguardhome
systemctl start adguardhome.service
systemctl enable adguardhome.service
# Port 53 when it is the chosen filter
/usr/local/modules/_core_/dns.sh

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
