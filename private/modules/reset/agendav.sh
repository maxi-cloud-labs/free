#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset agendav##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
SECRET=$(tr -dc 'a-f0-9' < /dev/urandom | head -c 32)

rm -rf /disk/admin/modules/agendav
mkdir -p /disk/admin/modules/agendav/var/cache /disk/admin/modules/agendav/var/log
# AgenDAV is a CalDAV client: caldav.baseurl must point to a CalDAV server (none among the modules yet)
cat > /disk/admin/modules/agendav/settings.php << EOF
<?php
\$app['site.title'] = 'Calendar of ${CLOUDNAME}';
\$app['db.options'] = [
	'path' => '/disk/admin/modules/agendav/agendav.sqlite',
	'driver' => 'pdo_sqlite'
];
\$app['csrf.secret'] = '${SECRET}';
\$app['caldav.baseurl'] = 'http://localhost/';
\$app['caldav.publicurls'] = false;
\$app['defaults.timezone'] = 'UTC';
EOF
chown -R www-data:admin /disk/admin/modules/agendav
cd /usr/local/modules/agendav
sudo -u www-data php agendavcli migrations:migrate --no-interaction > /tmp/reset-agendav-$(date +%s).log 2>&1

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
