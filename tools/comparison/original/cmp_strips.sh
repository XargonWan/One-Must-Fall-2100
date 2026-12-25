#!/bin/bash
# cmp.sh name orig_t0 ours_t0 dur fps cols  [origcrop oursc] -> p4/cmp_<name>.png (orig row on top, ours below)
N=$1; O0=$2; U0=$3; D=$4; F=$5; C=$6
OC=${7:-"280:200:100:190"}; UC=${8:-"620:500:150:220"}
P=${OMF_P4:-$HOME/.hermes/cache/scratch/p4}
ORIG=${ORIGV:?set ORIGV=original capture video}; OURS=${OURSV:?set OURSV=our movie}
n=$(echo "$D*$F" | bc | cut -d. -f1); rows=$(( (n + C - 1) / C ))
ffmpeg -y -loglevel error -ss $O0 -t $D -i $ORIG -vf "fps=$F,crop=$OC,scale=-2:${H:-300}:flags=lanczos,tile=${C}x${rows}:padding=2" -frames:v 1 $P/_o.png
ffmpeg -y -loglevel error -ss $U0 -t $D -i $OURS -vf "fps=$F,crop=$UC,scale=-2:${H:-300}:flags=lanczos,tile=${C}x${rows}:padding=2" -frames:v 1 $P/_u.png
ffmpeg -y -loglevel error -i $P/_o.png -i $P/_u.png -filter_complex "[0]pad=${W:-3600}:ih:0:0[a];[1]pad=${W:-3600}:ih:0:0[b];[a][b]vstack" $P/cmp_$N.png
