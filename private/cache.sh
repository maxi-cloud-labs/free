#!/bin/sh

helper() {
echo "*******************************************************"
echo "Usage for cache [-h]"
echo "Makes cache.tbz2: the source of every download or clone module and some extra repositories"
echo "by the install scripts at its revision, without .git. Extracted in /home/ai/build/cache during install"
echo "h:	Print this usage and exit"
exit 0
}

FILE=/tmp/1/cache.tbz2
DISK=/tmp/2
while getopts h opt; do
	case "$opt" in
		h) helper;;
	esac
done

if [ "m`id -u`" = "m0" ]; then
	echo "You need to be root"
	exit 0
fi

DATESTARTM=`date +%s`

cd `dirname $0`
echo "Current directory is now `pwd`"
PP=`pwd`

. $PP/modules-install-helper.sh > /dev/null
CACHEDIR=$PP/../build/cache
export CLONEDIR=$PP/../build/cache/clone

# Start from the previous archive: CLONE only fetches the trees that are missing or at another revision
rm -rf $CACHEDIR
mkdir -p $CACHEDIR
if [ -f $FILE ]; then
	echo "Extraction of cache.tbz2"
	tar -I lbzip2 -xpf $FILE -C $PP/../build
fi

ERROR=0
KEEP=""
for F in $PP/modules/*.json; do
	[ "$(jq -r .installMethod "$F")" = "clone" ] || continue
	NAME=$(basename "$F" .json)
	echo "Clone $NAME"
	CLONE "$(jq -r .github "$F")" "$(jq -r .version "$F")" "$NAME" || { echo "ERROR: $NAME"; ERROR=1; }
	KEEP="$KEEP $NAME"
done
# CLONE lines of the install scripts with literal arguments (CLONE owner/repo revision [name])
for L in $(sed -n '/\$/!s/^CLONE \([^|]*[^| ]\).*$/\1/p' $PP/modules/install/*.sh | tr ' ' ':'); do
	set -- $(echo "$L" | tr ':' ' ')
	NAME=${3:-$(basename "$1")}
	echo "Clone $NAME"
	CLONE "$1" "$2" "$NAME" || { echo "ERROR: $NAME"; ERROR=1; }
	KEEP="$KEEP $NAME"
done
# Trees of modules that are no longer cloned
for D in $(ls $CLONEDIR); do
	case " $KEEP " in
		*" $D "*) ;;
		*) echo "Remove $D"; rm -rf "$CLONEDIR/$D";;
	esac
done

if [ "$ERROR" = "1" ]; then
	echo "Some clones failed: build/clone.tbz2 not updated"
	exit 1
fi

HOMEAI=$DISK/home/ai
if [ -d $HOMEAI ]; then
	echo "################################"
	echo "Cache pip: `du -sh $PP/../build/cache/pip`"
	echo "Disk pip: `du -sh $HOMEAI/.cache/pip`"
	echo " rm -rf $PP/../build/cache/pip"
	echo " cp -a $HOMEAI/.cache/pip $PP/../build/cache"
	echo "################################"
	echo "Cache npm: `du -sh $PP/../build/cache/npm`"
	echo "Disk npm: `du -sh $HOMEAI/.npm`"
	echo " rm -rf $PP/../build/cache/npm"
	echo " cp -a $HOMEAI/.npm $PP/../build/cache/npm"
	echo "################################"
	echo "Cache go: `du -sh $PP/../build/cache/go`"
	echo "Disk go: `du -sh $HOMEAI/go`"
	echo " rm -rf $PP/../build/cache/go"
	echo " cp -a $HOMEAI/go $PP/../build/cache"
	echo "################################"
	echo "Need copy download:"
	while read F; do
		echo " cp $HOMEAI/build/cache/download/$F $PP/../build/cache/download/"
	done < $HOMEAI/build/cache/download/.wget-downloaded
	echo "################################"
	ls $PP/../build/cache/download > /tmp/a
	echo "Not needed anymore download:"
	for F in `grep -Fxvf $HOMEAI/build/cache/download/.wget-used /tmp/a | xargs`; do echo " rm $PP/../build/cache/download/$F"; done
	rm -f /tmp/a
	echo "################################"
	echo "Need copy apt:"
	ls $PP/../build/cache/apt-archives/ > /tmp/a
	ls $DISK/var/cache/apt/archives/ > /tmp/b
	for F in `grep -Fxvf /tmp/a /tmp/b | xargs`; do if [ "$F" != "partial" ]; then echo " cp $DISK/home/ai/var/cache/apt/archives/$F $PP/../build/cache/apt-archives/"; fi; done
	rm -f /tmp/a /tmp/b
fi
echo "\nDeal manually with download, apt-archives, pip, npm and go if needed. Type No to exit"
read answer
if [ "$answer" = "No" -o "$answer" = "no" ]; then
	exit
fi
rm -f $FILE
echo "Creation of cache.tbz2"
tar -I lbzip2 -cpf $FILE -C $PP/../build cache
sync
read again
echo "\n$FILE created ; cleaning up now. Type No to exit"
read answer
if [ "$answer" = "No" -o "$answer" = "no" ]; then
	exit
fi
rm -rf $CACHEDIR
ls -l $FILE

DATEFINISHM=`date +%s`
DELTAM=$((DATEFINISHM - DATESTARTM))
echo "Duration script: $((DELTAM / 60))m $((DELTAM % 60))s"
