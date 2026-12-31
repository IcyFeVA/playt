#!/bin/sh
# Generates the sample files once. Usage: make-media.sh <folder>
set -eu
mkdir -p "$1"
cd "$1"
[ -f .done ] && exit 0
ff() { ffmpeg -v error -y "$@"; }

ff -f lavfi -i testsrc2=s=1280x720:r=30:d=10 -f lavfi -i sine=d=10 \
  -c:v libx264 -preset ultrafast -pix_fmt yuv420p -c:a aac clip.mp4
ff -f lavfi -i testsrc2=s=1500x1000 -frames:v 1 -vf scale=3000:2000 photo.png

pids=
bg() { ff "$@" & pids="$pids $!"; }
bg -i clip.mp4 -c:v mpeg4 -c:a mp3 clip.avi
bg -i clip.mp4 -c:v mpeg2video -c:a mp2 clip.mpg
bg -t 2 -i clip.mp4 -c:v libvpx-vp9 -cpu-used 8 -deadline realtime -c:a libopus clip.webm
bg -t 1 -i clip.mp4 -vf scale=320:-1 anim.gif
bg -display_rotation 90 -i clip.mp4 -c copy rotated.mp4
bg -f lavfi -i testsrc2=s=640x360:r=10:d=200 -c:v libx264 -preset ultrafast -pix_fmt yuv420p long.mkv
for type in jpg webp bmp tiff; do bg -i photo.png photo.$type; done
for pid in $pids; do wait "$pid"; done

echo "<svg xmlns='http://www.w3.org/2000/svg' width='300' height='200'><circle cx='150' cy='100' r='80' fill='tomato'/></svg>" > art.svg
head -c 5000 /dev/zero | tr '\0' x > junk.mp4
touch .done
