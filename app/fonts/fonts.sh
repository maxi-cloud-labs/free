#!/bin/sh
# Regenerate ../lv_font_*.c: Montserrat (Latin-1) with a CJK fallback holding only
# the characters used by i18n/app-ja.json, app-ko.json and app-zh.json.
# Run again whenever these translations change.

helper() {
echo "*******************************************************"
echo "Usage for fonts [-h]"
echo "h:		Print this usage and exit"
exit 0
}

while getopts h opt; do
	case "$opt" in
		h) helper;;
	esac
done

set -e
cd "$(dirname "$0")"

MONTSERRAT=Montserrat-Medium.ttf
CJK=NotoSansCJKsc-Regular.otf
# Covers kana and hangul too, with simplified Chinese forms for han
[ -f "$MONTSERRAT" ] || curl -fsSL -o "$MONTSERRAT" https://github.com/JulietaUla/Montserrat/raw/master/fonts/ttf/Montserrat-Medium.ttf
[ -f "$CJK" ] || curl -fsSL -o "$CJK" https://github.com/notofonts/noto-cjk/raw/main/Sans/OTF/SimplifiedChinese/NotoSansCJKsc-Regular.otf
[ -d node_modules/lv_font_conv ] || npm install

SYMBOLS=$(LC_ALL=C.UTF-8 grep -ho '[^[:cntrl:] -~]' ../i18n/app-ja.json ../i18n/app-ko.json ../i18n/app-zh.json | LC_ALL=C sort -u | tr -d '\n')
echo "$(printf %s "$SYMBOLS" | wc -m) CJK characters"

OPTS="--bpp 8 --no-compress --no-kerning --format lvgl --lv-include lvgl.h"
for SIZE in 10 12 14 16 30; do
	echo "lv_font_montserrat_$SIZE"
	# Size 30 only draws the OTP digits
	if [ "$SIZE" -eq 30 ]; then
		npx lv_font_conv $OPTS --size "$SIZE" --font "$MONTSERRAT" --range 0-255 --lv-font-name "lv_font_montserrat_$SIZE" -o "../lv_font_montserrat_$SIZE.c"
		continue
	fi
	npx lv_font_conv $OPTS --size "$SIZE" --font "$MONTSERRAT" --range 0-255 --lv-font-name "lv_font_montserrat_$SIZE" --lv-fallback "lv_font_cjk_$SIZE" -o "../lv_font_montserrat_$SIZE.c"
	echo "lv_font_cjk_$SIZE"
	npx lv_font_conv $OPTS --size "$SIZE" --font "$CJK" --symbols "$SYMBOLS" --lv-font-name "lv_font_cjk_$SIZE" -o "../lv_font_cjk_$SIZE.c"
done
