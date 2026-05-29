#!/usr/bin/env bash
#
# Mortensen Skills installer
# Usage:
#   curl -fsSL https://raw.githubusercontent.com/we-are-mortensen/skills/main/install.sh | bash
#   curl -fsSL https://raw.githubusercontent.com/we-are-mortensen/skills/main/install.sh | bash -s <skill-name> [<skill-name>...]
# Interactive picker accepts: "all", indexes "1,3", ranges "1-3", or skill names.
#
set -euo pipefail

REPO_URL="https://github.com/we-are-mortensen/skills.git"
REPO_RAW="https://raw.githubusercontent.com/we-are-mortensen/skills/main"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

# Colours (only if stdout is a TTY)
if [ -t 1 ]; then
  BOLD="$(printf '\033[1m')"; DIM="$(printf '\033[2m')"
  GREEN="$(printf '\033[32m')"; YELLOW="$(printf '\033[33m')"
  BLUE="$(printf '\033[34m')"; RED="$(printf '\033[31m')"
  RESET="$(printf '\033[0m')"
else
  BOLD=""; DIM=""; GREEN=""; YELLOW=""; BLUE=""; RED=""; RESET=""
fi

say()   { printf "%s\n" "$*"; }
info()  { printf "${BLUE}›${RESET} %s\n" "$*"; }
ok()    { printf "${GREEN}✓${RESET} %s\n" "$*"; }
warn()  { printf "${YELLOW}!${RESET} %s\n" "$*"; }
err()   { printf "${RED}✗${RESET} %s\n" "$*" >&2; }

# When the script is piped from curl, stdin is the pipe — we need /dev/tty for prompts.
if [ -t 0 ]; then
  PROMPT_FD="/dev/stdin"
else
  if [ -e /dev/tty ]; then
    PROMPT_FD="/dev/tty"
  else
    err "No interactive terminal available. Pass the skill name as an argument:"
    err "  curl ... | bash -s <skill-name>"
    exit 1
  fi
fi

ask() {
  # ask "prompt" "default"
  local prompt="$1" default="${2:-}" answer
  if [ -n "$default" ]; then
    printf "%s${DIM} [%s]${RESET}: " "$prompt" "$default" > /dev/tty
  else
    printf "%s: " "$prompt" > /dev/tty
  fi
  IFS= read -r answer < "$PROMPT_FD" || answer=""
  printf "%s" "${answer:-$default}"
}

ask_choice() {
  # ask_choice "prompt" "default-index" "opt1" "opt2" ...
  local prompt="$1"; shift
  local default_idx="$1"; shift
  local i=1
  printf "${BOLD}%s${RESET}\n" "$prompt" > /dev/tty
  for opt in "$@"; do
    if [ "$i" = "$default_idx" ]; then
      printf "  ${GREEN}%d)${RESET} %s ${DIM}(default)${RESET}\n" "$i" "$opt" > /dev/tty
    else
      printf "  %d) %s\n" "$i" "$opt" > /dev/tty
    fi
    i=$((i+1))
  done
  local choice
  printf "Choice ${DIM}[%s]${RESET}: " "$default_idx" > /dev/tty
  IFS= read -r choice < "$PROMPT_FD" || choice=""
  choice="${choice:-$default_idx}"
  if ! [[ "$choice" =~ ^[0-9]+$ ]] || [ "$choice" -lt 1 ] || [ "$choice" -gt "$#" ]; then
    err "Invalid choice: $choice"
    exit 1
  fi
  eval "printf '%s' \"\${$choice}\""
}

confirm() {
  # confirm "prompt" "Y|N"
  local prompt="$1" default="${2:-Y}" hint answer
  if [ "$default" = "Y" ]; then hint="Y/n"; else hint="y/N"; fi
  printf "%s ${DIM}[%s]${RESET}: " "$prompt" "$hint" > /dev/tty
  IFS= read -r answer < "$PROMPT_FD" || answer=""
  answer="${answer:-$default}"
  case "$answer" in
    [yY]|[yY][eE][sS]) return 0 ;;
    *) return 1 ;;
  esac
}

# ---------------------------------------------------------------------------
# Banner
# ---------------------------------------------------------------------------
say ""
printf "${BOLD}Mortensen Skills${RESET} installer\n"
printf "${DIM}https://github.com/we-are-mortensen/skills${RESET}\n"
say ""

# ---------------------------------------------------------------------------
# 1. Clone repo (shallow) so we can list skills and copy them
# ---------------------------------------------------------------------------
info "Fetching skill index…"
if ! git clone --depth 1 --quiet "$REPO_URL" "$TMP_DIR/repo" 2>/dev/null; then
  err "Could not clone $REPO_URL"
  exit 1
fi

# Discover skills: any top-level directory containing a SKILL.md
# (portable replacement for `mapfile`, which doesn't exist in bash 3.2 / macOS)
AVAILABLE=()
while IFS= read -r line; do
  [ -n "$line" ] && AVAILABLE+=("$line")
done < <(
  find "$TMP_DIR/repo" -mindepth 2 -maxdepth 2 -name SKILL.md -print0 \
    | xargs -0 -n1 dirname \
    | xargs -n1 basename \
    | sort
)

if [ "${#AVAILABLE[@]}" -eq 0 ]; then
  err "No skills found in the repository."
  exit 1
fi

# ---------------------------------------------------------------------------
# 2. Pick the skill(s)
# ---------------------------------------------------------------------------
# Supports:
#   - one or more skill names as positional args: bash install.sh basics-blocks basics-acf
#   - interactive picker accepting:
#       * "all"                  → install every available skill
#       * "1,3,5" or "1 3 5"     → install those by index
#       * "1-3"                  → range
#       * "basics-blocks ..."    → install by name(s)
#       * single number/name     → install just that one

SELECTED=()

if [ "$#" -gt 0 ]; then
  for arg in "$@"; do
    SELECTED+=("$arg")
  done
else
  say ""
  printf "${BOLD}Which skill(s) do you want to install?${RESET}\n" > /dev/tty
  i=1
  for opt in "${AVAILABLE[@]}"; do
    printf "  %d) %s\n" "$i" "$opt" > /dev/tty
    i=$((i+1))
  done
  printf "${DIM}Multiple allowed — comma/space separated, ranges (1-3), or 'all'${RESET}\n" > /dev/tty
  printf "Choice ${DIM}[1]${RESET}: " > /dev/tty
  IFS= read -r raw_choice < "$PROMPT_FD" || raw_choice=""
  raw_choice="${raw_choice:-1}"

  # Normalize separators to spaces, expand ranges and "all"
  normalized="$(printf '%s' "$raw_choice" | tr ',' ' ')"
  if [ "$(printf '%s' "$normalized" | tr '[:upper:]' '[:lower:]')" = "all" ]; then
    SELECTED=("${AVAILABLE[@]}")
  else
    for tok in $normalized; do
      if [[ "$tok" =~ ^([0-9]+)-([0-9]+)$ ]]; then
        start="${BASH_REMATCH[1]}"; end="${BASH_REMATCH[2]}"
        if [ "$start" -gt "$end" ]; then tmp="$start"; start="$end"; end="$tmp"; fi
        for ((n=start; n<=end; n++)); do
          if [ "$n" -lt 1 ] || [ "$n" -gt "${#AVAILABLE[@]}" ]; then
            err "Index out of range: $n"; exit 1
          fi
          SELECTED+=("${AVAILABLE[$((n-1))]}")
        done
      elif [[ "$tok" =~ ^[0-9]+$ ]]; then
        if [ "$tok" -lt 1 ] || [ "$tok" -gt "${#AVAILABLE[@]}" ]; then
          err "Index out of range: $tok"; exit 1
        fi
        SELECTED+=("${AVAILABLE[$((tok-1))]}")
      else
        SELECTED+=("$tok")
      fi
    done
  fi
fi

# Dedupe while preserving order
DEDUP=()
for s in "${SELECTED[@]}"; do
  already=0
  for d in "${DEDUP[@]}"; do
    if [ "$d" = "$s" ]; then already=1; break; fi
  done
  [ "$already" -eq 0 ] && DEDUP+=("$s")
done
SELECTED=("${DEDUP[@]}")

# Validate every selected name
for s in "${SELECTED[@]}"; do
  found=0
  for avail in "${AVAILABLE[@]}"; do
    if [ "$avail" = "$s" ]; then found=1; break; fi
  done
  if [ "$found" -ne 1 ]; then
    err "Skill '$s' not found. Available: ${AVAILABLE[*]}"
    exit 1
  fi
done

say ""
ok "Selected: ${BOLD}${SELECTED[*]}${RESET}"

# ---------------------------------------------------------------------------
# 3. Global vs local (asked once, applied to all selected skills)
# ---------------------------------------------------------------------------
say ""
SCOPE="$(ask_choice "Where do you want to install them?" 2 \
  "Global  (~/.claude/skills/)  — available in every Claude Code session" \
  "Local   (./.claude/skills/)  — only in the current project (commit-friendly)"
)"

case "$SCOPE" in
  Global*) DEST_BASE="$HOME/.claude/skills"; SCOPE_LABEL="global" ;;
  Local*)  DEST_BASE="$(pwd)/.claude/skills"; SCOPE_LABEL="local"  ;;
  *) err "Unknown scope"; exit 1 ;;
esac

# Ask once whether to overwrite existing installs (applies to all)
OVERWRITE_ALL="ask"
for s in "${SELECTED[@]}"; do
  if [ -e "$DEST_BASE/$s" ]; then
    if [ "$OVERWRITE_ALL" = "ask" ]; then
      say ""
      warn "One or more selected skills already exist in $DEST_BASE."
      if confirm "Overwrite existing skills?" "Y"; then
        OVERWRITE_ALL="yes"
      else
        OVERWRITE_ALL="no"
      fi
      break
    fi
  fi
done

# ---------------------------------------------------------------------------
# 4. Install each
# ---------------------------------------------------------------------------
mkdir -p "$DEST_BASE"
say ""
for s in "${SELECTED[@]}"; do
  SKILL_SRC="$TMP_DIR/repo/$s"
  DEST="$DEST_BASE/$s"

  if [ -e "$DEST" ]; then
    if [ "$OVERWRITE_ALL" = "yes" ]; then
      rm -rf "$DEST"
    else
      warn "Skipped ${BOLD}$s${RESET} (already exists)"
      continue
    fi
  fi

  cp -R "$SKILL_SRC" "$DEST"
  ok "Installed ${BOLD}$s${RESET} (${SCOPE_LABEL}) → $DEST"
done

say ""
say "${DIM}Restart your Claude Code session (or run /reload) for the skills to be picked up.${RESET}"
say ""
