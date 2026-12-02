#!/usr/bin/env bash
# Software power switch for gpu-extension units (see builds/gpu-extension.json,
# integration_notes "SOFTWARE POWER SWITCH").
#
# Usage: sudo scripts/extension_power.sh {on|off|status} <unit>
#
# Hardware: each unit's PSU PS_ON short (from the add2psu) runs through the NC
# contact of one USB HID relay channel. Relay de-energized = unit follows the
# host (on). Relay energized = unit PSU off.
#
# Config: /etc/gpu-extension-units.conf (bash), one entry per unit, e.g.
#   # the 4 PEX88096 downstream ports cabled to unit 1's GPUs (lspci -tv);
#   # two units share one switch card, so units are identified by these ports
#   DOWNSTREAM[1]="0000:42:00.0 0000:42:01.0 0000:42:02.0 0000:42:03.0"
#   RELAY[1]=6QMBS_1           # usbrelay channel for unit 1 (run `usbrelay`)
#   EXPECTED_GPUS=4
#   POWER_LIMIT_W=250
#   SETTLE_S=8
#
# Units must be powered at host boot so the BIOS sizes the PLX bridge windows
# for the V100 BARs; this script only cycles units after boot. If a GPU does
# not come back after "on", reboot the host (units power up with it).
set -euo pipefail

CONF=${GPU_EXT_CONF:-/etc/gpu-extension-units.conf}
EXPECTED_GPUS=4
POWER_LIMIT_W=250
SETTLE_S=8
declare -A DOWNSTREAM RELAY
# shellcheck source=/dev/null
source "$CONF"

die() { echo "error: $*" >&2; exit 1; }

[[ $# -eq 2 ]] || die "usage: $0 {on|off|status} <unit>"
cmd=$1 unit=$2
ports_cfg=${DOWNSTREAM[$unit]:-} relay=${RELAY[$unit]:-}
[[ -n $ports_cfg && -n $relay ]] || die "unit $unit not configured in $CONF"
for p in $ports_cfg; do
    [[ -d /sys/bus/pci/devices/$p ]] || die "downstream port $p not found"
    [[ $(<"/sys/bus/pci/devices/$p/class") == 0x0604* ]] || die "$p is not a PCI bridge"
done
[[ $cmd == status || $EUID -eq 0 ]] || die "must run as root"

# The unit's switch downstream ports (from config; the switch's other unit is untouched).
downstream_ports() { printf '%s\n' $ports_cfg; }

# NVIDIA endpoints below the downstream ports.
unit_gpus() {
    local p d
    for p in $(downstream_ports); do
        for d in /sys/bus/pci/devices/"$p"/0000:*; do
            [[ -e $d/vendor && $(<"$d/vendor") == 0x10de ]] && basename "$d"
        done
    done
}

smi_id() { echo "0000${1}"; }   # 0000:41:00.0 -> 00000000:41:00.0 (nvidia-smi form)

# PCIe Link Control (CAP_EXP+0x10) bit 4 = Link Disable.
link_disable() { setpci -s "$1" CAP_EXP+10.w=0010:0010; }
link_enable()  { setpci -s "$1" CAP_EXP+10.w=0000:0010; }

do_off() {
    local gpus ports g p busy
    mapfile -t gpus < <(unit_gpus)
    mapfile -t ports < <(downstream_ports)
    [[ ${#ports[@]} -gt 0 ]] || die "no downstream ports configured"

    if [[ ${#gpus[@]} -gt 0 ]]; then
        busy=$(nvidia-smi --query-compute-apps=gpu_bus_id,pid --format=csv,noheader 2>/dev/null || true)
        for g in "${gpus[@]}"; do
            if grep -qi "$(smi_id "$g")" <<<"$busy"; then
                die "GPU $g has running compute processes - stop them first"
            fi
        done
        for g in "${gpus[@]}"; do
            nvidia-smi -i "$(smi_id "$g")" -pm 0 >/dev/null || true
        done
        for g in "${gpus[@]}"; do
            echo "removing $g"
            echo 1 > /sys/bus/pci/devices/"$g"/remove
        done
    fi
    # Take the links down cleanly so the power cut isn't a surprise link-down (AER fatal).
    for p in "${ports[@]}"; do link_disable "$p"; done
    sleep 1
    usbrelay "$relay=1" >/dev/null
    echo "unit $unit: off"
}

do_on() {
    local gpus ports g p
    mapfile -t ports < <(downstream_ports)
    usbrelay "$relay=0" >/dev/null
    echo "unit $unit: PSU on, waiting ${SETTLE_S}s for power-good / board MCU"
    sleep "$SETTLE_S"
    for p in "${ports[@]}"; do link_enable "$p"; done
    sleep 2
    for p in "${ports[@]}"; do echo 1 > /sys/bus/pci/devices/"$p"/rescan; done
    sleep 2
    mapfile -t gpus < <(unit_gpus)
    for g in "${gpus[@]}"; do
        nvidia-smi -i "$(smi_id "$g")" -pm 1 >/dev/null
        nvidia-smi -i "$(smi_id "$g")" -pl "$POWER_LIMIT_W" >/dev/null
    done
    echo "unit $unit: ${#gpus[@]}/$EXPECTED_GPUS GPUs present"
    [[ ${#gpus[@]} -eq $EXPECTED_GPUS ]] || die "missing GPUs - check dmesg (BAR assignment); reboot the host if they don't appear"
}

do_status() {
    local gpus state
    mapfile -t gpus < <(unit_gpus)
    state=$(usbrelay 2>/dev/null | grep "^$relay=" | cut -d= -f2 || true)
    case $state in
        0) state="relay off (PSU follows host)" ;;
        1) state="relay on (PSU forced off)" ;;
        *) state="relay not found" ;;
    esac
    echo "unit $unit: $state; ${#gpus[@]}/$EXPECTED_GPUS GPUs enumerated"
    for g in "${gpus[@]}"; do echo "  $g"; done
}

case $cmd in
    on) do_on ;;
    off) do_off ;;
    status) do_status ;;
    *) die "unknown command $cmd" ;;
esac
