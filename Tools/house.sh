#!/bin/bash
# Two repeatable 48-bar arrangements with a known 8-bar drum break.
set -eu
root="${1:?Path to the 3Q London Minimal Deep Tech Vol 2 Lite folder}"
dest="${2:-build/House}"
mkdir -p "$dest"
for bpm in 128 126; do
  drum=07; bass=04_C; chord=11_D; shift=39289; title="Lime Static"
  if [[ "$bpm" == 126 ]]; then
    drum=09; bass=01_A; chord=10_G; shift=49501; title="Blue Hour"
  fi
  ffmpeg -v error -nostdin -y -stream_loop -1 -i "$root"/*WAV*/*FULL*/*_${drum}.wav \
   -stream_loop -1 -i "$root"/*WAV*/*BASS*/*_${bass}.wav -stream_loop -1 -i "$root"/*CHORD*/*_${chord}.wav \
   -filter_complex "[0]atrim=duration=90,volume='if(between(t,30,45),0,0.78)':eval=frame[d];
[1]atrim=duration=90,volume='if(between(t,15,29.99)+between(t,45,74.99),0.50,0)':eval=frame[b];
[2]atrim=duration=91,asetrate=${shift},aresample=44100,atempo=44100/${shift},volume='if(between(t,7.5,75),0.35,0)':eval=frame[c];
[d][b][c]amix=inputs=3:duration=first:normalize=0,alimiter=limit=0.83:level=false:latency=true,asetrate=44100*${bpm}/128,aresample=44100,afade=t=in:d=0.04,afade=t=out:st=89:d=1[out]" \
   -map '[out]' -b:a 256k "$dest/Counterpoint - $title.mp3"
done
