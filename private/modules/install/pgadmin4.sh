#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

apt-get -y install libpq-dev
cd /home/ai
/home/ai/rootfs/usr/local/modules/_core_/pip.sh -f $DIR -s
$DIR/bin/pip install pgadmin4==$VERSION gunicorn
# The data (sqlite, sessions, storage, logs) lives in /disk/admin/modules/pgadmin4
APP=$($DIR/bin/python -c "import sysconfig; print(sysconfig.get_paths()['purelib'])")/pgadmin4
ln -sfn $APP $DIR/app
cat > $APP/config_local.py << EOF
SERVER_MODE = True
DATA_DIR = "/disk/admin/modules/pgadmin4"
LOG_FILE = "/disk/admin/modules/pgadmin4/pgadmin4.log"
SQLITE_PATH = "/disk/admin/modules/pgadmin4/pgadmin4.db"
SESSION_DB_PATH = "/disk/admin/modules/pgadmin4/sessions"
STORAGE_DIR = "/disk/admin/modules/pgadmin4/storage"
AZURE_CREDENTIAL_CACHE_DIR = "/disk/admin/modules/pgadmin4/azurecredentialcache"
KERBEROS_CCACHE_DIR = "/disk/admin/modules/pgadmin4/kerberoscache"
UPGRADE_CHECK_ENABLED = False
EOF
