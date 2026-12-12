#!/bin/sh

helper() {
echo "*******************************************************"
echo "Usage for leds [b backlight -h -l mode]"
echo "b:		Turn on off screen backlight"
echo "h:		Print this usage and exit"
echo "l:		Set mode for leds"
echo "		normal: G:heartbeat R:off"
echo "		warning: G:flash R:flash"
echo "		warning-fast: G:flash-fast R:flash-fast"
echo "		error: G:off R:flash"
echo "		error-fast: G:off R:flash-fast"
echo "		off: G:off R:off"
exit 0
}

LEDS="normal"
BACKLIGHT=1
while getopts b:hl: opt
do
	case "$opt" in
		b) BACKLIGHT=${OPTARG};;
		h) helper;;
		l) LEDS=${OPTARG};;
	esac
done

# Solid state: default-on trigger, same as timer with delay_off=0 but only writes trigger
setSolid() {
	echo default-on > "/sys/class/leds/$1/trigger"
}

# Blink: the timer trigger recreates delay_on/delay_off as root 0644, and udev
# chmods them asynchronously (change rule), so wait before writing as non-root
setBlink() {
	echo timer > "/sys/class/leds/$1/trigger"
	I=0
	while [ ! -w "/sys/class/leds/$1/delay_on" ] && [ $I -lt 20 ]; do
		sleep 0.05
		I=$((I + 1))
	done
	echo "$2" > "/sys/class/leds/$1/delay_off"
	echo "$2" > "/sys/class/leds/$1/delay_on"
}

if [ "$LEDS" = "normal" ]; then
	echo heartbeat > /sys/class/leds/LED_GREEN/trigger
	setSolid LED_RED
elif [ "$LEDS" = "warning" ]; then
	setBlink LED_GREEN 500
	setBlink LED_RED 500
elif [ "$LEDS" = "warning-fast" ]; then
	setBlink LED_GREEN 50
	setBlink LED_RED 50
elif [ "$LEDS" = "error" ]; then
	setSolid LED_GREEN
	setBlink LED_RED 500
elif [ "$LEDS" = "error-fast" ]; then
	setSolid LED_GREEN
	setBlink LED_RED 50
elif [ "$LEDS" = "off" ]; then
	setSolid LED_GREEN
	setSolid LED_RED
fi

if [ $BACKLIGHT = 0 -o $BACKLIGHT = 1 ]; then
	echo $BACKLIGHT > /dev/dongle_screen/backlight
fi
