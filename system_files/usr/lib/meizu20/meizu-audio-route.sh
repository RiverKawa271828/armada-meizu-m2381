#!/bin/bash
# Nura device r124 mixer map and calibration, adapted for Fedora ALSA.
# No pmOS user, PulseAudio sink, card index or unprotected fallback.
set -euo pipefail
export LC_ALL=C
set_ctl() { amixer -q -c MEIZU20 cset "name=$1" "$2"; }
mute() {
    for amp in SPK RCV; do
        set_ctl "$amp AMP Enable Switch" off || true
    done
}
trap mute EXIT
for amp in SPK RCV; do
    set_ctl "$amp AMP Enable Switch" off
    set_ctl "$amp DSP1 Preload Switch" 0
    set_ctl "$amp DACPCM Source" DSP_TX1
    cal=9599
    if [[ $amp == RCV ]]; then cal=8626; fi
    set_ctl "$amp DSP Set CAL_AMBIENT" 30
    set_ctl "$amp DSP Set CAL_R" "$cal"
    set_ctl "$amp DSP Set CAL_STATUS" 1
    set_ctl "$amp DSP Set CAL_CHECKSUM" "$((cal+1))"
done
for c in \
	'SECONDARY_MI2S_RX Audio Mixer MultiMedia1:on,off' \
	'stream0.vol_ctrl0 MultiMedia1 Playback Volu:12740' \
	'SPK Digital PCM Volume:409' \
	'RCV Digital PCM Volume:375' \
	'SPK Analog PCM Volume:3' \
	'RCV Analog PCM Volume:3' \
	'SPK DSP1 Firmware:Protection' \
	'RCV DSP1 Firmware:Protection' \
	'SPK DACPCM Source:DSP_TX1' \
	'RCV DACPCM Source:DSP_TX1' \
	'SPK DSP_RX1 Source:ASP_RX1' \
	'SPK DSP_RX2 Source:ASP_RX2' \
	'SPK DSP_RX3 Source:VMON' \
	'SPK DSP_RX4 Source:IMON' \
	'SPK DSP_RX5 Source:VDD_BATTMON' \
	'SPK DSP_RX6 Source:VDD_BSTMON' \
	'SPK DSP_RX7 Source:CLASSH_TGT' \
	'SPK DSP_RX8 Source:VDD_BATTMON' \
	'RCV DSP_RX1 Source:ASP_RX1' \
	'RCV DSP_RX2 Source:ASP_RX2' \
	'RCV DSP_RX3 Source:VMON' \
	'RCV DSP_RX4 Source:IMON' \
	'RCV DSP_RX5 Source:VDD_BATTMON' \
	'RCV DSP_RX6 Source:VDD_BSTMON' \
	'RCV DSP_RX7 Source:CLASSH_TGT' \
	'RCV DSP_RX8 Source:VDD_BATTMON' \
	'SPK ASP_TX1 Source:DSP_TX2' \
	'MultiMedia3 Mixer TX_CODEC_DMA_TX_3:on,off' \
	'VA_AIF1_CAP Mixer DEC0:on' \
	'VA DMIC MUX0:2' \
	'VA DEC0 MUX:0'
do
    set_ctl "${c%%:*}" "${c#*:}"
done
check_ctl() {
    amixer -c MEIZU20 cget "name=$1" | grep -F ": values=$2" >/dev/null
}
for amp in SPK RCV; do
    check_ctl "$amp DACPCM Source" 3
    set_ctl "$amp DSP1 Preload Switch" 1
done
verified() {
    check_ctl "SPK DSP1 Protection cd CSPL_STATE" 0x00,0x00,0x00,0x00 &&
    check_ctl "RCV DSP1 Protection cd CSPL_STATE" 0x00,0x00,0x00,0x00 &&
    check_ctl "SPK DSP1 Protection cd CAL_R_SELECTED" 0x00,0x00,0x25,0x7f &&
    check_ctl "RCV DSP1 Protection cd CAL_R_SELECTED" 0x00,0x00,0x21,0xb2
}
# Only digital silence while the DSP measures the load. On failure the
# EXIT trap disables both amps. UCM cannot turn them back on.
for amp in SPK RCV; do set_ctl "$amp AMP Enable Switch" on; done
for attempt in 1 2 3; do
    aplay -q -D hw:MEIZU20,0 -t raw -f S16_LE -r 48000 -c 2 -d 3 /dev/zero || continue
    if verified; then
        touch /run/meizu-audio/verified
        trap - EXIT
        echo "CSPL protection RUNNING (SPK and RCV)"
        exit 0
    fi
done
echo "CSPL verification failed; disabling both amps" >&2
exit 1
