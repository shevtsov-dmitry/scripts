#!/usr/bin/env bash
set -euo pipefail

PROJECT_DIR="/home/shd/scripts/translator-ru-to-en"
OUT="$HOME/tmp/voice.wav"
TRANSLATOR="$PROJECT_DIR/main.py"
VENV="$PROJECT_DIR/bin/activate"
TRANSLATED="$HOME/tmp/voice(EN).txt"

mkdir -p "$HOME/tmp"
rm -f "$OUT" "$TRANSLATED"

FFMPEG_PID=""

echo "Recording... Press Ctrl+C to stop." >&2

cleanup() {
  trap - INT TERM

  echo "Stopping recording..." >&2

  if [[ -n "$FFMPEG_PID" ]] && kill -0 "$FFMPEG_PID" 2>/dev/null; then
    # Gracefully stop FFmpeg and finalize the WAV.
    kill -INT "$FFMPEG_PID" 2>/dev/null || true
    wait "$FFMPEG_PID" 2>/dev/null || true
  fi

  FFMPEG_PID=""

  if [[ ! -s "$OUT" ]]; then
    echo "ERROR: Recording file was not created." >&2
    exit 1
  fi

  echo "Transcribing and translating..." >&2

  source "$VENV"

  python3 "$TRANSLATOR" "$OUT"
  deactivate

  if [[ ! -s "$TRANSLATED" ]]; then
    echo "ERROR: Translation output was not created." >&2
    exit 1
  fi

  echo
  cat "$TRANSLATED"
  wl-copy <"$TRANSLATED"

  # echo "English translation copied to clipboard." >&2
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
