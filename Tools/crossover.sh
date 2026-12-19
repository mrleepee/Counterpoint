#!/bin/bash
# Standalone arrangement for the specific London Philharmonic, Shout and 3Q files.
set -eu
danube="${1:?Pass the London Philharmonic FLAC, Shout MP3, 3Q loop and output path}"
shout="$2"
drums="$3"
out="$4"
# One 128 bpm bar = 90000 samples. Stretch the 16-measure opening to 30s.
# Lower D major by four semitones to the relative major of G minor.
ffmpeg -v error -nostdin -i "$danube" -i "$shout" -i "$drums" -filter_complex "
[0:a]atrim=start=1.10:end=16.32,asetpts=PTS-STARTPTS,aresample=48000,asetrate=38098,aresample=48000,atempo=0.6392,apad,atrim=end_sample=1440000,afade=t=in:d=0.12,afade=t=out:st=29:d=1,aloop=loop=1:size=1440000,atrim=duration=60,highpass=f=145,volume='if(lt(t,7.5),1,if(lt(t,15),1-0.055*(t-7.5),if(lt(t,30),0.48,if(lt(t,45),0.25,0.77))))':eval=frame,afade=t=out:st=56.25:d=3.75[w];
[1:a]atrim=start=0.103,asetpts=PTS-STARTPTS,aresample=48000,atempo=1.30759,atrim=duration=45,afade=t=in:d=4,afade=t=out:st=37.5:d=7.5,volume=0.85,adelay=7500:all=1[v];
[2:a]aresample=48000,aloop=loop=7:size=360000,atrim=duration=52.5,afade=t=in:d=7.5,afade=t=out:st=45:d=7.5,volume=0.63,adelay=3750:all=1[d];
[w][v][d]amix=inputs=3:normalize=0:duration=first,alimiter=limit=0.86:level=false:latency=true[m]" -map '[m]' -metadata title="Counterpoint • Danube / Shout / 3Q" -b:a 256k "$out"
