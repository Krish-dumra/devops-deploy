#!/usr/bin/env bash
# =============================================================================
#  scripts/config.sh — Collect config and save it for reuse
#  Config is saved to /etc/devops-deploy.conf so redeploy.sh can load it
# =============================================================================

CONFIG_FILE="/etc/devops-deploy.conf"

collect_config() {
  echo -e "${BOLD}Answer these 7 questions before we start.${NC}"
  echo -e "These come directly from the Quick Reference in the guide.\n"

  # 1 — Node version
  ask "Q1: Which Node.js version does the app need?"
  echo "    (Check package.json 'engines' field or ask the developer)"
  prompt NODE_VERSION "Node.js version" "20"

  # 2 — Backend
  echo ""
  ask "Q2: Backend details"
  prompt BACKEND_REPO  "Backend git repo URL"
  prompt BACKEND_DIR   "Backend folder name on server" "backend"
  prompt BACKEND_PORT  "Port the backend runs on" "5000"
  prompt BACKEND_ENTRY "Backend entry point file (server.js / app.js / dist/index.js)" "server.js"

  echo ""
  if confirm "Is the backend TypeScript? (needs npm run build)"; then
    BACKEND_IS_TS="true"
  else
    BACKEND_IS_TS="false"
  fi

  # 3 — Frontend
  echo ""
  ask "Q3: Frontend details"
  prompt FRONTEND_REPO      "Frontend git repo URL"
  prompt FRONTEND_DIR       "Frontend folder name on server" "frontend"
  echo "    Vite → dist   |   Create React App → build"
  prompt FRONTEND_BUILD_DIR "Frontend build output folder" "dist"

  # 4 — API prefix
  echo ""
  ask "Q4: What prefix do backend API routes use?"
  prompt API_PREFIX "API route prefix" "/api"

  # 5 — Domain
  echo ""
  ask "Q5: Your domain name"
  prompt DOMAIN "Domain (e.g. yourdomain.com — no https, no www)"
  WWW_DOMAIN="www.${DOMAIN}"

  # 6 — Private repo
  echo ""
  if confirm "Are the repos private? (needs GitHub token)"; then
    PRIVATE_REPO="true"
    ask "Generate token at: https://github.com/settings/tokens (scope: repo)"
    prompt_secret GH_TOKEN "GitHub Personal Access Token"
  else
    PRIVATE_REPO="false"
    GH_TOKEN=""
  fi

  # 7 — Deploy user
  echo ""
  ask "Q7: Linux user that will own the app files"
  prompt DEPLOY_USER "Deploy user" "ubuntu"
  DEPLOY_HOME="/home/${DEPLOY_USER}"

  # ── Summary ──────────────────────────────────────────────────────────────
  echo ""
  echo -e "${BOLD}${GREEN}━━━  Configuration Summary  ━━━${NC}"
  echo -e "  Node.js version    : ${BOLD}${NODE_VERSION}${NC}"
  echo -e "  Backend repo       : ${BACKEND_REPO}"
  echo -e "  Backend folder     : ${DEPLOY_HOME}/${BACKEND_DIR}"
  echo -e "  Backend port       : ${BACKEND_PORT}"
  echo -e "  Backend entry      : ${BACKEND_ENTRY}"
  echo -e "  Backend TypeScript : ${BACKEND_IS_TS}"
  echo -e "  Frontend repo      : ${FRONTEND_REPO}"
  echo -e "  Frontend folder    : ${DEPLOY_HOME}/${FRONTEND_DIR}"
  echo -e "  Build output dir   : ${FRONTEND_BUILD_DIR}"
  echo -e "  API prefix         : ${API_PREFIX}"
  echo -e "  Domain             : ${DOMAIN} + ${WWW_DOMAIN}"
  echo -e "  Private repo       : ${PRIVATE_REPO}"
  echo -e "  Deploy user        : ${DEPLOY_USER}"
  echo ""

  if ! confirm "Everything looks correct? Start deployment?"; then
    error "Aborted."
    exit 1
  fi

  save_config
}

save_config() {
  cat > "$CONFIG_FILE" << EOF
# devops-deploy config — auto-generated, do not edit manually
# Re-run deploy.sh to change these values
NODE_VERSION="${NODE_VERSION}"
BACKEND_REPO="${BACKEND_REPO}"
BACKEND_DIR="${BACKEND_DIR}"
BACKEND_PORT="${BACKEND_PORT}"
BACKEND_ENTRY="${BACKEND_ENTRY}"
BACKEND_IS_TS="${BACKEND_IS_TS}"
FRONTEND_REPO="${FRONTEND_REPO}"
FRONTEND_DIR="${FRONTEND_DIR}"
FRONTEND_BUILD_DIR="${FRONTEND_BUILD_DIR}"
API_PREFIX="${API_PREFIX}"
DOMAIN="${DOMAIN}"
WWW_DOMAIN="${WWW_DOMAIN}"
PRIVATE_REPO="${PRIVATE_REPO}"
DEPLOY_USER="${DEPLOY_USER}"
DEPLOY_HOME="/home/${DEPLOY_USER}"
EOF
  chmod 600 "$CONFIG_FILE"
  success "Config saved to ${CONFIG_FILE}"
}

load_or_collect_config() {
  if [[ -f "$CONFIG_FILE" ]]; then
    source "$CONFIG_FILE"
    echo ""
    info "Loaded saved config from ${CONFIG_FILE}"
    echo -e "  Domain  : ${DOMAIN}"
    echo -e "  Backend : ${DEPLOY_HOME}/${BACKEND_DIR}  (port ${BACKEND_PORT})"
    echo -e "  Frontend: ${DEPLOY_HOME}/${FRONTEND_DIR}"
    echo ""
    if ! confirm "Use this saved config?"; then
      collect_config
    fi
    # GH_TOKEN not saved to disk for security — ask if needed
    if [[ "${PRIVATE_REPO}" == "true" ]]; then
      prompt_secret GH_TOKEN "GitHub Personal Access Token (not saved to disk)"
    else
      GH_TOKEN=""
    fi
  else
    warn "No saved config found. Running full config collection."
    collect_config
  fi
}
