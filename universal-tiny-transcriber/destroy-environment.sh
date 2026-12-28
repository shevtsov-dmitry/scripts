#!/usr/bin/env bash
set -euo pipefail

# Target directory
TARGET_DIR="."

# Files and directories to keep
KEEP_FILES=(
  "init-environment.sh"
  "destroy-environment.sh"
  ".gitignore"
  "main.py"
  "README.md"
  "requirements.txt"
)

# Resolve target directory
cd "$TARGET_DIR" || exit 1

# Safety check
if [[ "$PWD" == "/" || "$PWD" == "$HOME" ]]; then
  echo "ERROR: Dangerous target directory: $PWD"
  exit 1
fi

# Enable extended globbing
shopt -s extglob dotglob nullglob

# Build exclusion pattern
PATTERN=$(
  IFS='|'
  echo "${KEEP_FILES[*]}"
)

# Preview what will be deleted
echo "Target: $PWD"
echo "The following items will be deleted:"

for item in !($PATTERN); do
  printf '  %s\n' "$item"
done

# Delete everything except the specified files
rm -rfv -- !($PATTERN)

echo "Cleanup complete."
