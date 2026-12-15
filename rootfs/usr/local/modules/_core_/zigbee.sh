#!/bin/sh
# Detection of the CC2652R (Z-Stack coordinator firmware) on /dev/tty_zigbee: exit 0 when it answers SYS_PING.
# ExecCondition of zigbee2mqtt.service: no chip, the service is skipped (not failed) and /run/zigbee-absent tells Apache2 to
# answer its 503 with a short message (zigbee2mqtt.json). Read-only: the byte 0xEF of zigbee-herdsman
# (leaves the serial bootloader, ignored by Z-Stack) and SYS_PING; no bootloader command, never a flash

helper() {
echo "*******************************************************"
echo "Usage for zigbee [-h]"
echo "h:	Print this usage and exit"
exit 0
}

DEV=/dev/tty_zigbee
ABSENT=/run/zigbee-absent

noChip() {
	echo "zigbee.sh: $1"
	touch $ABSENT
	exit 1
}
while getopts h opt
do
	case "$opt" in
		h) helper;;
	esac
done

if [ "m`id -u`" != "m0" ]; then
	echo "You need to be root"
	exit 0
fi

# The link of udev (10-hardware.rules) exists on any board with the UART: not a proof of the chip
[ -c "$DEV" ] || noChip "no $DEV"
# zigbee2mqtt has the port (manual run): it would read our answer
if systemctl is-active --quiet zigbee2mqtt.service; then
	echo "zigbee.sh: zigbee2mqtt is running"
	exit 0
fi
stty -F "$DEV" 115200 raw -echo -crtscts 2> /dev/null || noChip "$DEV not readable"
OUT=$(mktemp) || exit 1
for TRY in 1 2; do
	timeout 1.5 cat "$DEV" > "$OUT" &
	PID=$!
	sleep 0.1
	printf '\357' > "$DEV"
	sleep 0.3
	# SOF, length 0, SREQ SYS (0x21), SYS_PING (0x01), FCS (0x20)
	printf '\376\000\041\001\040' > "$DEV"
	wait $PID
	# SRSP: FE 02 61 01 <capabilities>
	if od -An -tx1 "$OUT" | tr -d " \n" | grep -q "fe026101"; then
		rm -f "$OUT" $ABSENT
		echo "zigbee.sh: CC2652R detected"
		exit 0
	fi
done
rm -f "$OUT"
noChip "no answer of a CC2652R on $DEV"
