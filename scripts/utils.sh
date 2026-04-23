#!/usr/bin/env bash
# =============================================================================
#  scripts/utils.sh — Colors, logging helpers, prompt helpers
# =============================================================================

# ── Colors ────────────────────────────────────────────────────────────────────
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
BOLD='\033[1m'
NC='\033[0m'

# ── Logging ───────────────────────────────────────────────────────────────────
info()     { echo -e "${BLUE}[INFO]${NC}     $*"; }
success()  { echo -e "${GREEN}[OK]${NC}       $*"; }
warn()     { echo -e "${YELLOW}[WARN]${NC}     $*"; }
error()    { echo -e "${RED}[ERROR]${NC}    $*" >&2; }
critical() { echo -e "${RED}[CRITICAL]${NC} $*"; }
ask()      { echo -e "${YELLOW}[ASK DEV]${NC}  $*"; }
step()     { echo -e "\n${BOLD}${CYAN}── Step $1: $2 ──${NC}"; }

banner() {
  echo -e "\n${BOLD}${BLUE}"
  echo "  ╔══════════════════════════════════════════════════╗"
  printf "  ║  %-48s║\n" "$1"
  echo "  ╚══════════════════════════════════════════════════╝${NC}"
  echo ""
}

# ── Prompts ───────────────────────────────────────────────────────────────────
prompt() {
  # Usage: prompt VAR_NAME "Question text" "default_value"
  local var_name="$1"
  local prompt_text="$2"
  local default="${3:-}"
  local val

  if [[ -n "$default" ]]; then
    read -rp "$(echo -e "${CYAN}?${NC} $prompt_text [${BOLD}${default}${NC}]: ")" val
    eval "$var_name='${val:-$default}'"
  else
    read -rp "$(echo -e "${CYAN}?${NC} $prompt_text: ")" val
    while [[ -z "$val" ]]; do
      warn "This field is required."
      read -rp "$(echo -e "${CYAN}?${NC} $prompt_text: ")" val
    done
    eval "$var_name='$val'"
  fi
}

prompt_secret() {
  # Usage: prompt_secret VAR_NAME "Question text"
  local var_name="$1"
  local prompt_text="$2"
  local val

  read -rsp "$(echo -e "${CYAN}?${NC} $prompt_text (hidden): ")" val
  echo ""
  while [[ -z "$val" ]]; do
    warn "This field is required."
    read -rsp "$(echo -e "${CYAN}?${NC} $prompt_text (hidden): ")" val
    echo ""
  done
  eval "$var_name='$val'"
}

confirm() {
  # Usage: confirm "Question?" → returns 0 (yes) or 1 (no)
  local ans
  read -rp "$(echo -e "${CYAN}?${NC} $1 [y/N]: ")" ans
  [[ "$ans" =~ ^[Yy]$ ]]
}

# ── Guards ────────────────────────────────────────────────────────────────────
check_root() {
  if [[ $EUID -ne 0 ]]; then
    error "This script must be run as root or with sudo."
    echo "Run: sudo bash deploy.sh"
    exit 1
  fi
}
