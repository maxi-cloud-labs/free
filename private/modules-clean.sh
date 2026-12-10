#!/bin/sh

helper() {
echo "*******************************************************"
echo "Usage for modules-clean [-h] [-n] dir..."
echo "Removes what a module doesn't need to run from its folder(s): source maps, node_modules docs/tests, native"
echo "binaries of other platforms, ruby gem archives and build objects, venv headers, object files"
echo "n:	Dry run: print the size that would be removed"
echo "h:	Print this usage and exit"
exit 0
}

DRY=0
while getopts hn opt; do
	case "$opt" in
		h) helper;;
		n) DRY=1;;
	esac
done
shift $((OPTIND - 1))

# Deletes (or measures with -n) the paths found by find "$@" -print0
clean() {
	if [ $DRY = 1 ]; then
		find "$@" -print0 | du -cb --files0-from=- 2> /dev/null | tail -n 1 | cut -f 1
	else
		find "$@" -print0 | xargs -0 -r rm -rf
		echo 0
	fi
}

TOTAL=0
for D in "$@"; do
	echo "Cleaning $D"
	# Never through a symlink (writable data on /disk), never _core_
	[ -d "$D" ] && [ ! -L "$D" ] || continue
	[ "$(basename "$D")" = "_core_" ] && continue
	S=0
	# Source maps (but the Meteor server bundles, which load theirs at start: rocketchat) and node_modules documentation, tests, CI files
	S=$((S + $(clean "$D" -type f -name "*.map" ! -path "*/programs/server/*")))
	# CHANGELOG/HISTORY only as documents: HISTORY* also matched code (history.js of the history package, blueprintjs icons)
	S=$((S + $(clean "$D" -type f -path "*/node_modules/*" \( -iname "*.md" -o -iname "*.markdown" -o -iname "CHANGELOG" -o -iname "CHANGELOG.txt" -o -iname "HISTORY" -o -iname "HISTORY.txt" -o -iname "HISTORY.rst" \))))
	S=$((S + $(clean "$D" -type d -path "*/node_modules/*" \( -name __tests__ -o -name .github -o -name coverage \) -prune)))
	# Native addons of other platforms (prebuilds/<platform>, esbuild/swc/... platform packages)
	S=$((S + $(clean "$D" -type d -path "*/node_modules/*/prebuilds/*" ! -name "linux-arm64*" -prune)))
	S=$((S + $(clean "$D" -type d -path "*/node_modules/*" \( -name "*-darwin-*" -o -name "*-win32-*" -o -name "*-linux-x64*" -o -name "*-linux-arm-*" -o -name "*-musl*" -o -name "*-freebsd-*" -o -name "*-android-*" \) -prune)))
	# C/C++ sources and objects of node-gyp builds (the .node is in build/Release)
	S=$((S + $(clean "$D" -type d -path "*/node_modules/*/build/Release/obj*" -prune)))
	S=$((S + $(clean "$D" -type d -path "*/node_modules/*/build/Release/.deps" -prune)))
	# Ruby: gem archives (installed copies are in gems/), build trees of the native extensions
	# Only vendor/bundle/ruby/<version>/cache: in -path, * also matches "/", which removed the lib/**/cache folders of the gems
	# (sprockets/cache, active_support/cache: discourse, huginn, maybe broken)
	S=$((S + $(clean "$D" -type d -regex ".*/vendor/bundle/ruby/[^/]*/cache" -prune)))
	S=$((S + $(clean "$D" -type f -path "*/vendor/bundle/ruby/*/gems/*/ext/*" \( -name "*.o" -o -name "Makefile" -o -name "mkmf.log" \))))
	# Python venv headers (pip only needs them to build)
	[ -f "$D/pyvenv.cfg" ] && [ -d "$D/include" ] && S=$((S + $(clean "$D/include" -maxdepth 0)))
	# Objects and static libraries
	S=$((S + $(clean "$D" -type f \( -name "*.o" -o -name "*.a" -o -name "*.la" \))))
	[ $DRY = 1 ] && printf "%-24s %6s MB\n" "$(basename "$D")" $((S / 1048576))
	TOTAL=$((TOTAL + S))
done
[ $DRY = 1 ] && echo "Total: $((TOTAL / 1048576)) MB"
exit 0
