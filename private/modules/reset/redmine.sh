#!/bin/sh

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 0
fi

echo "#Reset redmine##################"
CLOUDNAME=$(jq -r ".info.name" /disk/admin/modules/_config_/_core_.json)
PRIMARY="${CLOUDNAME}.maxi.cloud"
EMAIL="admin@${PRIMARY}"
PASSWD=$(pwgen -s 14 1)
D=/disk/admin/modules/redmine
# The "default" instance of the Debian package (bin/redmine-instances): config in /etc, cache, log and plugins in /var
E=/etc/redmine/default
R="cd /usr/share/redmine && REDMINE_INSTANCE=default RAILS_ENV=production"

systemctl stop redmine.service
rm -rf $D
mkdir -p $D/files
chown -R admin:admin $D

# Database and attachments on /disk (the sqlite of dbconfig stays unused), mails by the local postfix
cat > $E/database.yml << EOF
production:
  adapter: sqlite3
  database: $D/redmine.sqlite3
  pool: 5
  timeout: 5000
EOF
cat > $E/configuration.yml << EOF
default:
  attachments_storage_path: $D/files
  email_delivery:
    delivery_method: :smtp
    smtp_settings:
      address: "127.0.0.1"
      port: 25
      enable_starttls_auto: false
EOF
ruby -rsecurerandom -e 'puts SecureRandom.hex(32)' > $E/secret_key.txt
chown root:admin $E/database.yml $E/configuration.yml $E/secret_key.txt
chmod 640 $E/database.yml $E/configuration.yml $E/secret_key.txt
# The service runs as admin (www-data in the package): its writable files
chown -R admin:admin /var/log/redmine/default /var/cache/redmine/default /var/lib/redmine/default
chown admin:admin /var/lib/redmine/Gemfile.lock

# Tables and default data (as the postinst of the package)
su admin -s /bin/sh -c "$R SCHEMA=/dev/null bundle exec rake db:migrate redmine:plugins:migrate" > $D/setup.log 2>&1 || echo "redmine: migrations failed, see $D/setup.log"
su admin -s /bin/sh -c "$R REDMINE_LANG=en bundle exec rake redmine:load_default_data" >> $D/setup.log 2>&1 || echo "redmine: default data failed, see $D/setup.log"
# The admin/admin account of the migrations: its password (no forced change), mail, and the URL of the mails
# Values in the environment (kept by su), not on the command line
PASSWD="$PASSWD" EMAIL="$EMAIL" HOST="redmine.$PRIMARY" su admin -s /bin/sh -c "$R bundle exec rails runner '
u = User.find_by_login(\"admin\")
u.password = u.password_confirmation = ENV[\"PASSWD\"]
u.must_change_passwd = false
u.mail = ENV[\"EMAIL\"]
u.save!
Setting.host_name = ENV[\"HOST\"]
Setting.protocol = \"https\"
Setting.mail_from = ENV[\"EMAIL\"]
'" >> $D/setup.log 2>&1 || echo "redmine: admin account failed, see $D/setup.log"
chmod 600 $D/setup.log

echo "{\"username\":\"admin\", \"password\":\"${PASSWD}\", \"email\":\"${EMAIL}\"}" > /disk/admin/modules/_config_/redmine.json
chown admin:admin /disk/admin/modules/_config_/redmine.json

systemctl reset-failed redmine.service 2> /dev/null
systemctl start redmine.service
systemctl enable redmine.service
for I in $(seq 60); do
	[ "$(curl -s -o /dev/null -w "%{http_code}" http://127.0.0.1:8246/login)" = "200" ] && break
	[ $I -eq 60 ] && echo "redmine: no answer on 8246"
	sleep 2
done

echo "{ \"a\":\"status\", \"module\":\"$(basename $0 .sh)\", \"state\":\"finish\" }" | websocat -1 ws://localhost:8094
