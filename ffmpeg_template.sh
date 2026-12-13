#!/usr/bin/env bash
# Shorts Factory: 40-second vertical video from three source clips.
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

for file in "$CLIPS_DIR/scene1.mp4" "$CLIPS_DIR/scene2.mp4" "$CLIPS_DIR/scene3.mp4"; do
  if [[ ! -f "$file" ]]; then
    echo "ERROR: Missing $file"
    exit 1
  fi
done

# Four 10-second sections: scene1, scene2, scene3, then scene1 again.
# Each section is cropped to vertical 1080x1920; short clips are held on their last frame.
inputs=("$CLIPS_DIR/scene1.mp4" "$CLIPS_DIR/scene2.mp4" "$CLIPS_DIR/scene3.mp4" "$CLIPS_DIR/scene1.mp4")
cmd=(ffmpeg -y)
for file in "${inputs[@]}"; do cmd+=(-i "$file"); done

filter=""
for i in {0..3}; do
  filter+="[$i:v]scale=1080:1920:force_original_aspect_ratio=increase,crop=1080:1920,fps=30,setsar=1,trim=duration=10,setpts=PTS-STARTPTS,tpad=stop_mode=clone:stop_duration=10,format=yuv420p[v$i];"
done
filter+="[v0][v1][v2][v3]concat=n=4:v=1:a=0[vbase]"

video_map="[vbase]"
if [[ -f "$SUBS" ]]; then
  escaped_subs="${SUBS//\\/\\\\}"
  escaped_subs="${escaped_subs//:/\\:}"
  escaped_subs="${escaped_subs//\'/\\\'}"
  filter+=";[vbase]subtitles='$escaped_subs'[vout]"
  video_map="[vout]"
fi

audio_map=()
next_input=4
if [[ -f "$VOICE" ]]; then
  cmd+=(-i "$VOICE")
  audio_filter="[$next_input:a]volume=1.0[voice]"
  next_input=$((next_input + 1))
  if [[ -f "$MUSIC" ]]; then
    cmd+=(-i "$MUSIC")
    audio_filter+=";[$next_input:a]volume=0.10[music];[voice][music]amix=inputs=2:duration=first:dropout_transition=2[aout]"
  else
    audio_filter+=";[voice]anull[aout]"
  fi
  filter+=";$audio_filter"
  audio_map=(-map "[aout]" -c:a aac -b:a 192k)
elif [[ -f "$MUSIC" ]]; then
  cmd+=(-i "$MUSIC")
  filter+=";[$next_input:a]volume=0.12,atrim=duration=40[aout]"
  audio_map=(-map "[aout]" -c:a aac -b:a 192k)
fi

cmd+=(-filter_complex "$filter" -map "$video_map" "${audio_map[@]}"
      -c:v libx264 -preset veryfast -crf 21 -pix_fmt yuv420p
      -r 30 -t 40 -movflags +faststart "$OUTPUT")
"${cmd[@]}"
echo "Done: $OUTPUT"
