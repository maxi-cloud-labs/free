#!/bin/sh

helper() {
echo "*******************************************************"
echo "Usage for hardware-pi5-debug [-h] [-w seconds]"
echo "h:	Print this usage and exit"
echo "w:	Watch mode: print input voltage, power, throttling and temperature every N seconds"
exit 0
}

WATCH=""
while getopts hw: opt; do
	case "$opt" in
		h) helper;;
		w) WATCH="$OPTARG";;
		*) helper;;
	esac
done

if [ "$(id -u)" != "0" ]; then
	echo "You need to be root"
	exit 1
fi

if ! command -v vcgencmd >/dev/null 2>&1; then
	echo "vcgencmd not found, not a Raspberry Pi?"
	exit 1
fi

# Device tree values are big-endian u32 cells; print each cell as hex and decimal
dtValue() {
	[ -f "$1" ] || { echo "n/a"; return; }
	od -An -tu4 --endian=big "$1" | xargs -n1 2>/dev/null | while read -r V; do
		printf "0x%08x (%u) " "$V" "$V"
	done
	echo
}

dtDump() {
	[ -d "$1" ] || { echo "$1 missing"; return; }
	for F in "$1"/*; do
		[ -f "$F" ] || continue
		N=$(basename "$F")
		[ "$N" = "name" ] && continue
		printf "  %-28s %s\n" "$N" "$(dtValue "$F")"
	done
}

# Pair XXX_A currents with XXX_V voltages from the PMIC to estimate board power
adcPower() {
	vcgencmd pmic_read_adc | awk '
		{
			split($2, kv, "=")
			v = kv[2] + 0
			name = $1
			base = substr(name, 1, length(name) - 2)
			if (name ~ /_A$/) amp[base] = v
			else if (name ~ /_V$/) volt[base] = v
			if (name == "EXT5V_V") ext = v
		}
		END {
			for (b in amp)
				if (b in volt) total += amp[b] * volt[b]
			printf "%.3f %.2f\n", ext, total
		}'
}

throttleDecode() {
	T=$(vcgencmd get_throttled | cut -d= -f2)
	T=$((T))
	MSG=""
	[ $((T & 0x1)) -ne 0 ] && MSG="$MSG under-voltage-now"
	[ $((T & 0x2)) -ne 0 ] && MSG="$MSG arm-freq-capped-now"
	[ $((T & 0x4)) -ne 0 ] && MSG="$MSG throttled-now"
	[ $((T & 0x8)) -ne 0 ] && MSG="$MSG soft-temp-limit-now"
	[ $((T & 0x10000)) -ne 0 ] && MSG="$MSG under-voltage-occurred"
	[ $((T & 0x20000)) -ne 0 ] && MSG="$MSG arm-freq-capped-occurred"
	[ $((T & 0x40000)) -ne 0 ] && MSG="$MSG throttled-occurred"
	[ $((T & 0x80000)) -ne 0 ] && MSG="$MSG soft-temp-limit-occurred"
	printf "0x%x%s\n" "$T" "${MSG:- ok}"
}

if [ -n "$WATCH" ]; then
	case "$WATCH" in
		''|*[!0-9]*) echo "Invalid interval: $WATCH"; exit 1;;
	esac
	echo "time       ext5v(V) power(W) temp     throttled"
	while true; do
		set -- $(adcPower)
		TEMP=$(vcgencmd measure_temp | cut -d= -f2)
		printf "%s %-8s %-8s %-8s %s\n" "$(date +%H:%M:%S)" "$1" "$2" "$TEMP" "$(throttleDecode)"
		sleep "$WATCH"
	done
fi

echo "=== Board"
tr -d '\0' < /proc/device-tree/model; echo
vcgencmd version | head -n1
echo

echo "=== Bootloader"
if command -v rpi-eeprom-update >/dev/null 2>&1; then
	rpi-eeprom-update 2>/dev/null | grep -E "BOOTLOADER|CURRENT|LATEST"
fi
if command -v rpi-eeprom-config >/dev/null 2>&1; then
	echo "EEPROM config:"
	rpi-eeprom-config 2>/dev/null | grep -v '^\[' | sed 's/^/  /'
fi
echo

echo "=== PMIC ADC"
vcgencmd pmic_read_adc
set -- $(adcPower)
echo "EXT5V input: ${1}V, estimated PMIC rails power: ${2}W (excludes USB/peripherals on 5V)"
echo

echo "=== USB PD (vclog)"
echo "usb_pd_init status 1: type-A cable / no PD, 3: type-C PD negotiation, 5: overridden"
if command -v vclog >/dev/null 2>&1; then
	vclog -m | grep -iE "usb_pd|PDO|Current|Voltage"
else
	echo "vclog not found"
fi
echo

echo "=== Device tree chosen/power"
dtDump /proc/device-tree/chosen/power
echo

echo "=== Device tree chosen/bootloader"
dtDump /proc/device-tree/chosen/bootloader
echo

echo "=== Type-C ports"
if [ -d /sys/class/typec ] && [ -n "$(ls /sys/class/typec 2>/dev/null)" ]; then
	for P in /sys/class/typec/*; do
		echo "$(basename "$P"): $(cat "$P/power_role" "$P/data_role" "$P/power_operation_mode" 2>/dev/null | tr '\n' ' ')"
	done
else
	echo "none"
fi
echo

echo "=== Status"
echo "Throttled: $(throttleDecode)"
echo "Temp: $(vcgencmd measure_temp | cut -d= -f2)"
echo "Core: $(vcgencmd measure_volts core | cut -d= -f2), ARM clock: $(($(vcgencmd measure_clock arm | cut -d= -f2) / 1000000)) MHz"
echo

echo "=== Kernel power messages"
dmesg | grep -iE "undervoltage|under-voltage|over-current|overcurrent|rpi_power|usb_pd" | tail -n 20
