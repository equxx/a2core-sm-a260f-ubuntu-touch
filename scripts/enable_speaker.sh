#!/bin/sh
# Exynos 7870 (cod3026x) ALSA speaker routing + PulseAudio ALSA backend
amixer -c 0 cset name='AudioMixer AP1 En' 'On' >/dev/null 2>&1 || true
amixer -c 0 cset name='AudioMixer Mixer En' 'On' >/dev/null 2>&1 || true
amixer -c 0 cset name='AudioMixer CH1 Mixer En' 'On' >/dev/null 2>&1 || true
amixer -c 0 cset name='AudioMixer CH2 Mixer En' 'Off' >/dev/null 2>&1 || true
amixer -c 0 cset name='AudioMixer CH3 Mixer En' 'Off' >/dev/null 2>&1 || true
amixer -c 0 cset name='AudioMixer CH4 Mixer En' 'Off' >/dev/null 2>&1 || true
amixer -c 0 cset name='AudioMixer CH1 DOUT Select' 'DMIX_OUT' >/dev/null 2>&1 || true
amixer -c 0 cset name='MonoMix Mode' 'Disable' >/dev/null 2>&1 || true
amixer -c 0 cset name='Chargepump Mode' 'VDD' >/dev/null 2>&1 || true
amixer -c 0 cset name='DNC ZCD Enable' 'On' >/dev/null 2>&1 || true
amixer -c 0 cset name='DNC ZCD Timeout' 1 >/dev/null 2>&1 || true
amixer -c 0 cset name='DNC Max Gain' 12 >/dev/null 2>&1 || true
amixer -c 0 cset name='HP HP On' 0 >/dev/null 2>&1 || true
amixer -c 0 cset name='EP EP On' 0 >/dev/null 2>&1 || true
amixer -c 0 cset name='SPK SPK On' 1 >/dev/null 2>&1 || true
amixer -c 0 cset name='AudioMixer MIX1_LVL' 0 >/dev/null 2>&1 || true
amixer -c 0 cset name='DAC Gain' 127 >/dev/null 2>&1 || true
amixer -c 0 cset name='Speaker Volume' 3 >/dev/null 2>&1 || true

killall -9 pulseaudio 2>/dev/null || true
export XDG_RUNTIME_DIR=/run/user/32011
export HOME=/home/phablet
pulseaudio --system=false --disallow-exit -n --file=/etc/pulse/touch-alsa.pa >/tmp/pa_alsa.log 2>&1 </dev/null &
sleep 3
pactl set-sink-volume speaker 100% >/dev/null 2>&1 || true
