#!/usr/bin/env bash
# =============================================================================
#  redeploy.sh — Update backend and/or frontend on a live server
#  Run: sudo bash redeploy.sh
# =============================================================================

set -euo pipefail
IFS=$'\n\t'

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/scripts/utils.sh"
source "$SCRIPT_DIR/scripts/config.sh"

check_root

banner "Redeploy — Update Live Site"

# ── Load saved config or ask questions again ──────────────────────────────────
load_or_collect_config

# ── Ask what to update ────────────────────────────────────────────────────────
echo ""
info "What do you want to update?"
UPDATE_BE=false
UPDATE_FE=false
confirm "Update backend?" && UPDATE_BE=true || true
confirm "Update frontend?" && UPDATE_FE=true || true

if [[ "$UPDATE_BE" == false && "$UPDATE_FE" == false ]]; then
  warn "Nothing selected. Exiting."
  exit 0
fi

source "$SCRIPT_DIR/scripts/phase2_backend.sh"
source "$SCRIPT_DIR/scripts/phase3_frontend.sh"

[[ "$UPDATE_BE" == true ]] && redeploy_backend
[[ "$UPDATE_FE" == true ]] && redeploy_frontend

echo ""
success "Redeploy complete."
sudo -u "$DEPLOY_USER" pm2 status
