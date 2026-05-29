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
print_banner() {
  local out=/dev/stdout
  [ -e /dev/tty ] && out=/dev/tty
  printf '\n' > "$out"
  printf "${BOLD}${BLUE}" > "$out"
  cat > "$out" <<'BANNER'
   __  __  ___  ___  _____ ___  _  _ ___ ___ _  _
  |  \/  |/ _ \| _ \|_   _| __|| \| / __| __| \| |
  | |\/| | (_) |   /  | | | _| | .` \__ \ _|| .` |
  |_|  |_|\___/|_|_\  |_| |___||_|\_|___/___|_|\_|
BANNER
  printf "${RESET}${DIM}              S  K  I  L  L  S${RESET}\n" > "$out"
  printf "${DIM}    https://github.com/we-are-mortensen/skills${RESET}\n\n" > "$out"
}
print_banner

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
# Two paths:
#   - positional args (non-interactive): bash install.sh basics-blocks basics-acf
#   - interactive: arrow-key multi-select with [space] toggle, [a] all, [enter] confirm.

SELECTED=()

if [ "$#" -gt 0 ]; then
  for arg in "$@"; do
    SELECTED+=("$arg")
  done
else
  # ------------------------------------------------------------------------
  # Interactive arrow-key multi-select picker
  # ------------------------------------------------------------------------
  # Requires a real TTY. The `ask_choice` fallback covered the no-TTY case
  # earlier (PROMPT_FD); for the multi-select we need bidirectional /dev/tty.
  if [ ! -e /dev/tty ]; then
    err "No interactive terminal available. Pass skill names as arguments:"
    err "  curl ... | bash -s basics-blocks basics-models"
    exit 1
  fi

  PICKED=()

  multi_select() {
    local options=("$@")
    local n=${#options[@]}
    local i

    # Selection state (parallel array of 0/1)
    local sel=()
    for ((i=0; i<n; i++)); do sel[i]=0; done
    local cursor=0
    local first_draw=1

    # Hide the cursor, restore on any exit / interrupt
    printf '\033[?25l' > /dev/tty
    # shellcheck disable=SC2064
    trap "printf '\033[?25h' > /dev/tty" EXIT INT TERM

    local header_lines=4   # header (1) + blank (1) + items + footer/help (counts below)
    local footer_lines=3   # selected count + help + blank
    local total_lines=$((2 + n + footer_lines))

    while true; do
      if [ "$first_draw" -eq 1 ]; then
        first_draw=0
      else
        # Jump back to the top of the rendered block to redraw in place.
        printf '\033[%dA' "$total_lines" > /dev/tty
      fi

      # Header
      printf "\r\033[2K  ${BOLD}${BLUE}┃${RESET} ${BOLD}Select skills to install${RESET}\n" > /dev/tty
      printf "\r\033[2K  ${BOLD}${BLUE}┃${RESET}\n" > /dev/tty

      # Items
      local marker
      for ((i=0; i<n; i++)); do
        if [ "${sel[i]}" -eq 1 ]; then
          marker="${GREEN}●${RESET}"
        else
          marker="${DIM}○${RESET}"
        fi
        if [ "$i" -eq "$cursor" ]; then
          printf "\r\033[2K  ${BOLD}${BLUE}┃${RESET} ${BOLD}❯${RESET} %b  %s\n" "$marker" "${BOLD}${options[i]}${RESET}" > /dev/tty
        else
          printf "\r\033[2K  ${BOLD}${BLUE}┃${RESET}   %b  %s\n" "$marker" "${options[i]}" > /dev/tty
        fi
      done

      # Footer (selection count + help)
      local count=0
      for ((i=0; i<n; i++)); do [ "${sel[i]}" -eq 1 ] && count=$((count+1)); done
      printf "\r\033[2K  ${BOLD}${BLUE}┃${RESET}\n" > /dev/tty
      printf "\r\033[2K  ${BOLD}${BLUE}┃${RESET} ${GREEN}%d${RESET}${DIM}/%d selected${RESET}\n" "$count" "$n" > /dev/tty
      printf "\r\033[2K  ${DIM}↑/↓ move · space toggle · a all · enter confirm · q quit${RESET}\n" > /dev/tty

      # Read a single key from the TTY
      local key
      IFS= read -rsn1 key < /dev/tty
      case "$key" in
        $'\033')
          # Escape sequence — could be an arrow key (\033[A / \033[B) or bare ESC.
          local b1="" b2=""
          IFS= read -rsn1 -t 1 b1 < /dev/tty || b1=""
          if [ -n "$b1" ]; then
            IFS= read -rsn1 -t 1 b2 < /dev/tty || b2=""
          fi
          if [ "$b1" = "[" ]; then
            case "$b2" in
              A) [ "$cursor" -gt 0 ] && cursor=$((cursor-1)) ;;
              B) [ "$cursor" -lt $((n-1)) ] && cursor=$((cursor+1)) ;;
              H) cursor=0 ;;
              F) cursor=$((n-1)) ;;
            esac
          else
            # Bare ESC → quit
            printf '\033[?25h' > /dev/tty
            trap - EXIT INT TERM
            say ""
            err "Cancelled."
            exit 130
          fi
          ;;
        ' ')
          sel[cursor]=$((1 - sel[cursor]))
          ;;
        a|A)
          # Toggle all: if anything is unselected, select all; otherwise clear all.
          local any_off=0
          for ((i=0; i<n; i++)); do
            [ "${sel[i]}" -eq 0 ] && any_off=1
          done
          if [ "$any_off" -eq 1 ]; then
            for ((i=0; i<n; i++)); do sel[i]=1; done
          else
            for ((i=0; i<n; i++)); do sel[i]=0; done
          fi
          ;;
        q|Q)
          printf '\033[?25h' > /dev/tty
          trap - EXIT INT TERM
          say ""
          err "Cancelled."
          exit 130
          ;;
        ''|$'\n'|$'\r')
          # Enter — confirm. If nothing was toggled, pick the highlighted row.
          if [ "$count" -eq 0 ]; then
            sel[cursor]=1
            count=1
          fi
          break
          ;;
      esac
    done

    printf '\033[?25h' > /dev/tty
    trap - EXIT INT TERM

    PICKED=()
    for ((i=0; i<n; i++)); do
      if [ "${sel[i]}" -eq 1 ]; then
        PICKED+=("${options[i]}")
      fi
    done
    return 0
  }

  multi_select "${AVAILABLE[@]}"
  SELECTED=(${PICKED[@]+"${PICKED[@]}"})
fi

# Dedupe while preserving order
# Dedupe — use ${arr[@]+...} guard so empty-array expansion doesn't trip set -u on bash 3.2.
DEDUP=()
for s in "${SELECTED[@]}"; do
  already=0
  for d in ${DEDUP[@]+"${DEDUP[@]}"}; do
    if [ "$d" = "$s" ]; then already=1; break; fi
  done
  [ "$already" -eq 0 ] && DEDUP+=("$s")
done
SELECTED=(${DEDUP[@]+"${DEDUP[@]}"})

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
