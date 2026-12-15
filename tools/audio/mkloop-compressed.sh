#!/bin/bash
# mkloop.sh <in> <out.m4a> [xfade_sec=2] [target_lufs=-23]
# Seamless loop: out = crossfade(tail, head) + body ; normalized loudness; AAC-LC 160k 44.1k stereo
set -e
F=${FFMPEG:-ffmpeg}
IN="$1"; OUT="$2"; X="${3:-2}"; T="${4:--23}"
TMP=$(mktemp -d); trap 'rm -rf $TMP' EXIT
$F -nostdin -v error -y -i "$IN" -ac 2 -ar 44100 -c:a pcm_f32le "$TMP/a.wav"
L=$($F -nostdin -hide_banner -i "$TMP/a.wav" 2>&1 | grep -oE "Duration: [0-9:.]+" | cut -d' ' -f2 | awk -F: '{print $1*3600+$2*60+$3}')
E=$(echo "$L - $X" | bc -l)
$F -nostdin -v error -y -i "$TMP/a.wav" -filter_complex \
 "[0]asplit=3[a][b][c];[a]atrim=start=$E,asetpts=PTS-STARTPTS[tail];[b]atrim=end=$X,asetpts=PTS-STARTPTS[head];[c]atrim=start=$X:end=$E,asetpts=PTS-STARTPTS[body];[tail][head]acrossfade=d=$X:c1=qsin:c2=qsin[x];[x][body]concat=n=2:v=0:a=1[o]" \
 -map "[o]" -c:a pcm_f32le "$TMP/l.wav"
I=$($F -nostdin -nostats -hide_banner -i "$TMP/l.wav" -af ebur128=peak=true -f null - 2>&1 | grep -E "^\s+I:" | tail -1 | awk '{print $2}')
P=$($F -nostdin -nostats -hide_banner -i "$TMP/l.wav" -af ebur128=peak=true -f null - 2>&1 | grep -E "^\s+Peak:" | tail -1 | awk '{print $2}')
G=$(echo "$T - ($I)" | bc -l)
# keep true peak <= -1 dBTP
MAXG=$(echo "-1 - ($P)" | bc -l)
# peak handled by limiter
$F -nostdin -v error -y -i "$TMP/l.wav" -af "volume=${G}dB,acompressor=threshold=-24dB:ratio=3:attack=2:release=120:makeup=1,alimiter=limit=0.85:attack=3:release=60:level=disabled" -c:a aac -b:a 160k -ar 44100 -movflags +faststart "$OUT"
printf "%-28s len=%6.1fs  I_in=%6s  peak_in=%6s  gain=%+6.1fdB\n" "$(basename $OUT)" "$(echo "$L - $X" | bc -l)" "$I" "$P" "$G"
