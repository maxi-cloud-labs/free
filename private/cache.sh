#!/bin/sh

helper() {
echo "*******************************************************"
echo "Usage for cache [-h]"
echo "Makes build/cache.tbz2: the source of every download or clone module and some extra repositories"
echo "by the install scripts at its revision, without .git. Extracted in /home/ai/build/cache during install"
echo "h:	Print this usage and exit"
exit 0
}

while getopts h opt; do
	case "$opt" in
		h) helper;;
	esac
done

if [ "m`id -u`" = "m0" ]; then
	echo "You should not be root"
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
if [ -f $PP/../build/cache.tbz2 ]; then
	echo "Extraction of cache.tbz2"
	tar -I lbzip2 -xpf $PP/../build/cache.tbz2 -C $PP/../build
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

cp /tmp/2/home/ai/build/cache/download/* build/cache/download/ 2> /dev/null
cp /tmp/2/home/ai/build/cache/apt-archives/* build/cache/apt-archives/ 2> /dev/null
cp /tmp/2/var/cache/apt/archives/*.deb build/cache/apt-archives/ 2> /dev/null
cp -a /tmp/2/home/ai/.cache/pip/* build/cache/pip/ 2> /dev/null

mv $PP/../build/cache.tbz2 $PP/../build/cache.tbz2.bak
echo "Creation of cache.tbz2"
tar -I lbzip2 -cpf $PP/../build/cache.tbz2 -C $PP/../build cache
rm -rf $CACHEDIR
ls -l $PP/../build/cache.tbz2

DATEFINISHM=`date +%s`
DELTAM=$((DATEFINISHM - DATESTARTM))
echo "Duration script: $((DELTAM / 60))m $((DELTAM % 60))s"
