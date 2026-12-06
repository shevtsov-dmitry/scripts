#!/usr/bin/env bash

set -o pipefail

SCRIPT_DIR="/home/shd/scripts/request-to-ai"
MAIN="$SCRIPT_DIR/main.py"

if [[ ! -f "$MAIN" ]]; then
  echo "Error: main.py not found next to ai-req: $MAIN" >&2
  exit 1
fi

if [[ -x "$SCRIPT_DIR/bin/python" ]]; then
  PYTHON="$SCRIPT_DIR/bin/python"
else
  PYTHON="${PYTHON:-python3}"
fi

if [[ ! -t 0 || ! -t 1 ]] || [[ ! -r /dev/tty ]]; then
  echo "Error: ai-req needs to be run from an interactive terminal." >&2
  exit 1
fi

# Use VISUAL or EDITOR if set; otherwise prefer Neovim, then Vim.
editor="${VISUAL:-${EDITOR:-}}"
if [[ -z "$editor" ]]; then
  if command -v nvim >/dev/null 2>&1; then
    editor="nvim"
  elif command -v vim >/dev/null 2>&1; then
    editor="vim"
  elif command -v vim >/dev/null 2>&1; then
    editor="vi"
  else
    echo "Error: neither nvim nor vim was found. Set EDITOR to your editor." >&2
    exit 1
  fi
fi

# Supports editor commands such as: EDITOR="nvim -u NONE"
read -r -a editor_cmd <<<"$editor"
if [[ ${#editor_cmd[@]} -eq 0 ]] || ! command -v "${editor_cmd[0]}" >/dev/null 2>&1; then
  echo "Error: editor command not found: $editor" >&2
  exit 1
fi

# The prompt file starts nonexistent, so it exists only if the editor saved it.
tmpdir="$(mktemp -d "${TMPDIR:-/tmp}/ai-req.XXXXXX")" || exit 1
prompt_file="$tmpdir/request.txt"
trap 'rm -rf -- "$tmpdir"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

echo "Enter your request. Save the file to continue; quit without saving to stop."
if ! "${editor_cmd[@]}" "$prompt_file"; then
  echo "Editor exited with an error; stopping." >&2
  exit 1
fi

if [[ ! -f "$prompt_file" ]]; then
  echo "Request was not saved; stopping."
  exit 0
fi

# Get available models from main.py.
if ! model_data="$("$PYTHON" "$MAIN" --list-models)"; then
  echo "Error: could not load models from main.py." >&2
  exit 1
fi

models=()
categories=()
while IFS=$'\t' read -r model category; do
  [[ -z "$model" ]] && continue
  models+=("$model")
  categories+=("$category")
done <<<"$model_data"

if [[ ${#models[@]} -eq 0 ]]; then
  echo "Error: no models are configured in main.py." >&2
  exit 1
fi

options=()
for i in "${!models[@]}"; do
  options+=("${models[$i]} (${categories[$i]})")
done
options+=("Cancel")

# Interactive menu: arrow keys move, number keys select, Enter confirms.
menu_select() {
  local title="$1"
  shift
  local -a items=("$@")
  local selected=0
  local key sequence i

  while true; do
    printf '\033[2J\033[H' >/dev/tty
    printf '%s\n\n' "$title" >/dev/tty

    for i in "${!items[@]}"; do
      if ((i == selected)); then
        printf '  \033[7m %d) %s \033[0m\n' "$((i + 1))" "${items[$i]}" >/dev/tty
      else
        printf '   %d) %s\n' "$((i + 1))" "${items[$i]}" >/dev/tty
      fi
    done

    printf '\nUse ↑/↓ or number keys; Enter selects.\n' >/dev/tty
    IFS= read -rsn1 key </dev/tty

    case "$key" in
    $'\x1b')
      sequence=""
      IFS= read -rsn2 -t 0.1 sequence </dev/tty || true
      case "$sequence" in
      '[A') ((selected > 0)) && ((selected--)) ;;
      '[B') ((selected < ${#items[@]} - 1)) && ((selected++)) ;;
      esac
      ;;
    "")
      REPLY="$selected"
      return 0
      ;;
    [1-9])
      i=$((10#$key - 1))
      if ((i < ${#items[@]})); then
        REPLY="$i"
        return 0
      fi
      ;;
    esac
  done
}

while true; do
  menu_select "Select an AI model" "${options[@]}"
  choice="$REPLY"

  # The final option is Cancel; ask for confirmation only for cancellation.
  if ((choice == ${#models[@]})); then
    printf 'Cancel this request? [y/N] ' >/dev/tty
    IFS= read -r answer </dev/tty
    case "$answer" in
    y | Y | yes | YES)
      echo "Cancelled."
      exit 0
      ;;
    *)
      continue
      ;;
    esac
  fi

  selected_model="${models[$choice]}"
  break
done

if ! command -v glow >/dev/null 2>&1; then
  echo "Error: glow was not found in PATH." >&2
  exit 1
fi

if ! PYTHON_MAIN_SCRIPT_OUTPUT="$("$PYTHON" "$MAIN" "$prompt_file" "$selected_model")"; then
  echo "Error: AI request failed." >&2
  exit 1
fi

echo
printf '\033[90m%s\033[0m\n' "$PYTHON_MAIN_SCRIPT_OUTPUT"
printf '\n\033[90m%*s\033[90m\n' "${COLUMNS:-$(tput cols)}" '' | tr ' ' -
printf '%s\n' "$PYTHON_MAIN_SCRIPT_OUTPUT" | glow -
