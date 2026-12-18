#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"
PATCH="$(dirname "$0")/../../gvisor-systemctl3.patch"

cd /home/ai/build
WGET https://github.com/gvisor/gvisor/releases/download/release-$VERSION/gvisor-aarch64.tar.bz2
mkdir $DIR
tar -xpf gvisor-aarch64.tar.bz2 -C $DIR

# PID 1 and systemctl of a cloud VM on gVisor, and of each app container of scenario hardware (systemctl3.py init <services>):
# systemd cannot run there. Pinned commit, patched as systemd: "$$" is a literal "$" (onyxweb, ragflow, ente units), and a
# failed unit is restarted (Restart=) before the init loop ends for lack of services (rocketchat started before mongodb)
WGET https://raw.githubusercontent.com/gdraheim/docker-systemctl-replacement/15a2509551306789afbba32a47360365355a9bc4/files/docker/systemctl3.py systemctl3.py
cp systemctl3.py systemctl3-patched.py
patch systemctl3-patched.py "$PATCH"
install -m 755 systemctl3-patched.py $DIR/systemctl3.py
