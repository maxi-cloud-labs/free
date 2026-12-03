#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset comfyui##################"
systemctl stop comfyui.service
# models/, input/, output/, user/ and custom_nodes/ of ComfyUI
rm -rf /disk/admin/modules/comfyui
mkdir -p /disk/admin/modules/comfyui
cp -a /usr/local/modules/comfyui/models /usr/local/modules/comfyui/input /usr/local/modules/comfyui/output /usr/local/modules/comfyui/custom_nodes /disk/admin/modules/comfyui/
mkdir -p /disk/admin/modules/comfyui/user
chown -R admin:admin /disk/admin/modules/comfyui
systemctl start comfyui.service
systemctl enable comfyui.service

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
