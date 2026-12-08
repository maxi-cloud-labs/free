#!/bin/sh

. "$(dirname "$0")/../../modules-install-helper.sh"

apt-get -y install libcgi-pm-perl libemail-mime-perl libemail-sender-perl libemail-address-perl libmath-random-isaac-perl liblist-moreutils-perl libjson-xs-perl libdatetime-timezone-perl libdbi-perl libtest-taint-perl libdbd-sqlite3-perl libencode-detect-perl libio-stringy-perl libxml-twig-perl libwww-perl libtext-multimarkdown-perl liburi-db-perl libfile-copy-recursive-perl libfile-which-perl libpod-pom-view-restructured-perl libhtml-scrubber-perl libemail-reply-perl libhtml-formattext-withlinks-perl libjson-rpc-perl libcache-memcached-fast-perl libchart-perl libgd-perl libgd-graph-perl libgd-text-perl libtemplate-plugin-gd-perl libmoox-strictconstructor-perl libtype-tiny-perl libdaemon-generic-perl libtheschwartz-perl libapache2-mod-perl2 libdbd-pg-perl libfile-mimeinfo-perl libsoap-lite-perl libxmlrpc-lite-perl
rm -rf $DIR
mkdir -p $DIR
rsync -a --exclude .git --exclude t /home/ai/build/cache/clone/bugzilla/ $DIR/
# checksetup.pl of the reset creates the missing .htaccess of t/ and xt/ (HT_DEFAULT_DENY): it dies on the read-only tree
for D in t xt; do
	mkdir -p $DIR/$D
	printf "# nothing in this directory is retrievable unless overridden by an .htaccess\n# in a subdirectory\n<IfModule mod_version.c>\n  <IfVersion < 2.4>\n    Deny from all\n  </IfVersion>\n  <IfVersion >= 2.4>\n    Require all denied\n  </IfVersion>\n</IfModule>\n<IfModule !mod_version.c>\n    Deny from all\n</IfModule>\n" > $DIR/$D/.htaccess
done
cd $DIR
ln -sf /disk/admin/modules/bugzilla/data
ln -sf /disk/admin/modules/bugzilla/localconfig
cd /home/ai/build
WGET https://cpan.metacpan.org/authors/id/A/AB/ABW/Template-Toolkit-3.101.tar.gz
tar -xzf Template-Toolkit-3.101.tar.gz
cd Template-Toolkit-3.101
yes | perl Makefile.PL
make
make install
