#!/bin/sh

if [ "$(id -u)" = "0" ]; then
	echo "You should not be root"
	exit 0
fi

echo "#Reset minio##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
PASSWORD=$(pwgen -s -B -c -y -n -r "\"\!\'\`\$@~#%^&*()+={[}]|:;<>?/" 12 1)

systemctl stop minio.service
rm -rf /disk/admin/modules/minio
mkdir /disk/admin/modules/minio
mkdir /disk/admin/modules/minio/data
mkdir /disk/admin/modules/minio/config
cat > /disk/admin/modules/minio/env << EOF
MINIO_ROOT_USER=${CLOUDNAME}
MINIO_ROOT_PASSWORD=${PASSWORD}
MINIO_CONFIG_DIR=/disk/admin/modules/minio/config
MINIO_VOLUMES=/disk/admin/modules/minio/data
# A browser on the S3 API (minios3) is sent to the console (minio), not to its local port
MINIO_BROWSER_REDIRECT_URL=https://minio.${CLOUDNAME}.maxi.cloud
EOF

echo "{\"accessKey\":\"${CLOUDNAME}\", \"secretKey\":\"${PASSWORD}\"}" > /disk/admin/modules/_config_/minio.json

systemctl start minio.service
systemctl enable minio.service

if [ -z $RESET_SYNC ]; then
	/usr/local/modules/_core_/reset/minio-user.sh &
else
	/usr/local/modules/_core_/reset/minio-user.sh
fi
