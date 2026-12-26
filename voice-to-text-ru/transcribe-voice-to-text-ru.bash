#!/usr/bin/env bash
set -euo pipefail

OUT="$HOME/tmp/voice.wav"
TRANSCRIBER="$HOME/scripts/voice-to-text-ru/main.py"
VENV="$HOME/scripts/voice-to-text-ru/bin/activate"

mkdir -p "$HOME/tmp"
rm -f "$OUT"

FFMPEG_PID=""

echo "Recording... Press Ctrl+C to stop." >&2

cleanup() {
  trap - INT TERM

  echo "Stopping recording..." >&2

  if [[ -n "$FFMPEG_PID" ]] && kill -0 "$FFMPEG_PID" 2>/dev/null; then
    # FFmpeg is in its own session, so Ctrl+C did not reach it.
    # Send it one graceful SIGINT now.
    kill -INT "$FFMPEG_PID" 2>/dev/null || true

    # Wait until FFmpeg has completely finalized the WAV.
    wait "$FFMPEG_PID" 2>/dev/null || true
  fi

  FFMPEG_PID=""

  if [[ ! -s "$OUT" ]]; then
    echo "ERROR: Recording file was not created." >&2
    exit 1
  fi

  echo "Transcribing..." >&2

  PYTHON="$HOME/scripts/voice-to-text-ru/bin/python"
  TEXT="$("$PYTHON" "$TRANSCRIBER" "$OUT")"

  printf '%s\n' "$TEXT"
  # TODO adapt to wl-copy and xclip
  printf '%s' "$TEXT" | xclip -selection clipboard
  # printf '%s' "$TEXT" | wl-copy

  echo "Text copied to clipboard." >&2
}

trap cleanup INT TERM

setsid ffmpeg \
  -hide_banner \
  -loglevel error \
  -f pulse \
  -i default \
  -ac 1 \
  -ar 16000 \
  -af "highpass=f=70,lowpass=f=7600" \
  -c:a pcm_s16le \
  "$OUT" &

FFMPEG_PID=$!

wait "$FFMPEG_PID"
