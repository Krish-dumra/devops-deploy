#!/usr/bin/env bash
# =============================================================================
#  deploy.sh — First time full server setup
#  Run: sudo bash deploy.sh
# =============================================================================

set -euo pipefail
IFS=$'\n\t'

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/scripts/utils.sh"
source "$SCRIPT_DIR/scripts/config.sh"

check_root

banner "Full Stack Deployment — First Time Setup"

# ── Collect all config upfront ────────────────────────────────────────────────
collect_config

# ── Run all phases ────────────────────────────────────────────────────────────
source "$SCRIPT_DIR/scripts/phase1_server.sh"
source "$SCRIPT_DIR/scripts/phase2_backend.sh"
source "$SCRIPT_DIR/scripts/phase3_frontend.sh"
source "$SCRIPT_DIR/scripts/phase4_nginx.sh"
source "$SCRIPT_DIR/scripts/phase5_ssl.sh"
source "$SCRIPT_DIR/scripts/phase6_verify.sh"

phase1_server_prep
phase2_backend
phase3_frontend
phase4_nginx
phase5_ssl
phase6_verify
