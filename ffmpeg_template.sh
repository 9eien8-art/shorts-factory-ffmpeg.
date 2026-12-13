#!/usr/bin/env bash
# Shorts Factory: 7-scene vertical video builder
# Usage: bash ffmpeg_template.sh [project_folder]
set -euo pipefail

PROJECT_DIR="${1:-.}"
CLIPS_DIR="$PROJECT_DIR/clips"
VOICE="$PROJECT_DIR/voice.mp3"
MUSIC="$PROJECT_DIR/music.mp3"
SUBS="$PROJECT_DIR/subtitles.srt"
OUTPUT="$PROJECT_DIR/shorts_output.mp4"

command -v ffmpeg >/dev/null 2>&1 || {
  echo "ERROR: FFmpeg is not installed or not on PATH."
  exit 1
}

inputs=()
for i in {1..7}; do
  file="$CLIPS_DIR/scene${i}.mp4"
  if [[ ! -f "$file" ]]; then
    echo "ERROR: Missing $file"
    echo "Add scene1.mp4 through scene7.mp4 inside the clips folder."
    exit 1
  fi
  inputs+=("$file")
done

filter=""
for i in {0..6}; do
  filter+="[${i}:v]scale=1080:1920:force_original_aspect_ratio=increase,crop=1080:1920,fps=30,setsar=1,format=yuv420p[v${i}];"
done
filter+="[v0][v1][v2][v3][v4][v5][v6]concat=n=7:v=1:a=0[vbase]"
cmd=(ffmpeg -y)
for file in "${inputs[@]}"; do cmd+=(-i "$file"); done

video_map="[vbase]"
if [[ -f "$SUBS" ]]; then
  escaped_subs="${SUBS//\\/\\\\}"
  escaped_subs="${escaped_subs//:/\\:}"
  escaped_subs="${escaped_subs//\'/\\\'}"
  filter+=";[vbase]subtitles='${escaped_subs}'[vout]"
  video_map="[vout]"
fi

audio_map=()
if [[ -f "$VOICE" ]]; then
  cmd+=(-i "$VOICE")
  audio_filter="[7:a]volume=1.0[voice]"
  if [[ -f "$MUSIC" ]]; then
    cmd+=(-i "$MUSIC")
    audio_filter+=";[8:a]volume=0.12[music];[voice][music]amix=inputs=2:duration=first:dropout_transition=2[aout]"
  else
    audio_filter+=";[voice]anull[aout]"
  fi
  filter+=";${audio_filter}"
  audio_map=(-map "[aout]" -c:a aac -b:a 192k)
elif [[ -f "$MUSIC" ]]; then
  cmd+=(-i "$MUSIC")
  filter+=";[7:a]volume=0.18[aout]"
  audio_map=(-map "[aout]" -c:a aac -b:a 192k)
fi

cmd+=(-filter_complex "$filter" -map "$video_map" "${audio_map[@]}"
      -c:v libx264 -preset veryfast -crf 20 -pix_fmt yuv420p
      -r 30 -movflags +faststart "$OUTPUT")
"${cmd[@]}"
echo "Done: $OUTPUT"
