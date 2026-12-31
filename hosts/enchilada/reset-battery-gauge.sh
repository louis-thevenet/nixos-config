if [[ $EUID -ne 0 ]]; then
  echo "Run with sudo: sudo reset-battery-gauge" >&2
  exit 1
fi

auto=false
case "${1:-}" in
  --automatic) auto=true ;;
  "") ;;
  *) echo "Usage: reset-battery-gauge [--automatic]" >&2; exit 1 ;;
esac

battery=/sys/class/power_supply/bq27411-0
driver=/sys/bus/i2c/drivers/bq27xxx-battery
device=10-0055
state=/run/battery-gauge-recovery
umask 077
mkdir -p "$state"
exec 9>"$state/lock"
flock -w 5 9

suspect_reading() {
  read -r capacity < "$battery/capacity" || return 1
  read -r voltage < "$battery/voltage_now" || return 1
  read -r current < "$battery/current_now" || return 1
  read -r temperature < "$battery/temp" || return 1
  [[ "$capacity" =~ ^[0-9]+$ && "$voltage" =~ ^[0-9]+$ &&
     "$current" =~ ^-?[0-9]+$ && "$temperature" =~ ^-?[0-9]+$ ]] || return 1
  (( capacity <= 5 && temperature >= 0 && temperature <= 450 )) || return 1
  # Only recover a nearly empty reading at ample cell voltage and light load.
  # Charging raises terminal voltage, so require a higher voltage in that case.
  if (( current > 0 )); then
    (( voltage >= 3800000 && voltage <= 4400000 ))
  else
    (( current >= -500000 && voltage >= 3650000 && voltage <= 4400000 ))
  fi
}

if "$auto"; then
  [[ -d "$driver/$device" && -r "$battery/capacity" ]] || exit 0
  suspect_reading || exit 0
  sleep 1
  suspect_reading || exit 0

  # Limit automatic resets to one every 30 minutes per boot. If the gauge
  # remains low after recovery, normal critical-battery actions still apply.
  read -r uptime _ < /proc/uptime
  now="${uptime%%.*}"
  last=0
  if [[ -f "$state/last-attempt" ]]; then
    read -r last < "$state/last-attempt"
    (( now - last >= 1800 )) || exit 0
  fi
  echo "$now" > "$state/last-attempt"
  echo "Recovering suspicious gauge reading: $capacity%, $voltage uV, $current uA"
fi

modprobe i2c-dev
echo "$device" > "$driver/unbind"
trap 'echo "$device" > "$driver/bind"' EXIT

# Unseal the BQ27411 and restore its volatile configuration from ROM.
i2cset -y 10 0x55 0x00 0x8000 w
i2cset -y 10 0x55 0x00 0x8000 w
i2cset -y 10 0x55 0x00 0x0041 w
sleep 3
echo "$device" > "$driver/bind"
trap - EXIT
if [[ -r "$battery/capacity" ]]; then
  read -r capacity < "$battery/capacity"
  read -r voltage < "$battery/voltage_now"
  echo "Fuel gauge after reset: $capacity%, $voltage uV"
fi
