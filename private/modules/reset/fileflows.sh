#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset fileflows##################"
D=/disk/admin/modules/fileflows

systemctl stop fileflows.service
rm -rf $D
mkdir -p $D/Data $D/Logs $D/ManuallyAdded $D/Plugins $D/Templates $D/Temp
# server.config of a first start, with the EULA and the initial configuration (plugins, libraries: in the UI) done;
# no FileFlows authentication (Security 0): Apache checks the permissions of the module
cat > $D/Data/server.config << EOF2
{
  "DatabaseConnection": "Data Source=FileFlows.sqlite",
  "DatabaseType": 0,
  "RecreateDatabase": false,
  "DatabaseLogging": false,
  "DatabaseLoggingLevel": 2,
  "EncryptionKey": "$(cat /proc/sys/kernel/random/uuid)",
  "StartMinimized": false,
  "Security": 0,
  "DockerModsOnServer": false,
  "DontBackupOnUpgrade": true,
  "InitialConfigDone": true,
  "EulaAccepted": true,
  "DisableAccessControl": false
}
EOF2
chown -R admin:admin $D
systemctl start fileflows.service
systemctl enable fileflows.service

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
