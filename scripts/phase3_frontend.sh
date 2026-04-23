#!/usr/bin/env bash
# =============================================================================
#  scripts/phase3_frontend.sh — Frontend setup + redeploy functions
#  Steps: clone → .env → npm install → npm run build
#  NOTE: Frontend never goes into PM2 — Nginx serves the /dist folder directly
# =============================================================================

phase3_frontend() {
  banner "Phase 3 — Frontend Setup"

  local FRONTEND_PATH="${DEPLOY_HOME}/${FRONTEND_DIR}"

  # ── Step 10: Clone frontend ─────────────────────────────────────────────────
  step 10 "Clone the frontend repository"
  info "Going back to ${DEPLOY_HOME} — frontend must be beside backend, not inside it."
  _clone_repo "$FRONTEND_REPO" "$FRONTEND_PATH"

  # ── Step 11: Create frontend .env ──────────────────────────────────────────
  step 11 "Create frontend .env file"
  info "The API URL env var is baked into the build at compile time."
  info "It MUST exist before you run npm run build."
  _create_frontend_env "$FRONTEND_PATH"

  # ── Step 12: Install frontend dependencies ─────────────────────────────────
  step 12 "Install frontend dependencies (npm install)"
  info "npm downloads React, Vite, Tailwind etc. from package.json automatically."
  sudo -u "$DEPLOY_USER" bash -c "cd '${FRONTEND_PATH}' && npm install 2>&1 | tail -5"
  success "Frontend dependencies installed."

  # ── Step 13: Build the frontend (MANDATORY — always required) ──────────────
  step 13 "Build the frontend — npm run build (MANDATORY)"
  info "Compiles React/Vue/Vite source into static HTML + CSS + JS files."
  info "Output goes to: ${FRONTEND_PATH}/${FRONTEND_BUILD_DIR}/"
  info "Nginx will serve this folder — the frontend does NOT go into PM2."

  sudo -u "$DEPLOY_USER" bash -c "cd '${FRONTEND_PATH}' && npm run build"

  local BUILD_PATH="${FRONTEND_PATH}/${FRONTEND_BUILD_DIR}"

  if [[ -f "${BUILD_PATH}/index.html" ]]; then
    local FILE_COUNT
    FILE_COUNT=$(find "$BUILD_PATH" -type f | wc -l)
    success "Frontend built successfully."
    success "index.html found in ${BUILD_PATH} (${FILE_COUNT} total files)"
  else
    error "Build may have failed — index.html not found in ${BUILD_PATH}/"
    error "Check: is '${FRONTEND_BUILD_DIR}' the correct build output folder?"
    if ! confirm "Continue anyway?"; then exit 1; fi
  fi
}

# ─────────────────────────────────────────────────────────────────────────────
#  REDEPLOY function (called by redeploy.sh)
# ─────────────────────────────────────────────────────────────────────────────
redeploy_frontend() {
  local FRONTEND_PATH="${DEPLOY_HOME}/${FRONTEND_DIR}"
  banner "Updating Frontend"

  info "Pulling latest code..."
  sudo -u "$DEPLOY_USER" git -C "$FRONTEND_PATH" pull

  info "Installing any new dependencies..."
  sudo -u "$DEPLOY_USER" bash -c "cd '${FRONTEND_PATH}' && npm install 2>&1 | tail -3"

  info "Rebuilding (always required after any code change)..."
  sudo -u "$DEPLOY_USER" bash -c "cd '${FRONTEND_PATH}' && npm run build"

  local BUILD_PATH="${FRONTEND_PATH}/${FRONTEND_BUILD_DIR}"
  if [[ -f "${BUILD_PATH}/index.html" ]]; then
    success "Frontend rebuilt. Nginx serves new files immediately — no nginx restart needed."
  else
    error "index.html not found in ${BUILD_PATH} — build may have failed."
  fi
}

# ─────────────────────────────────────────────────────────────────────────────
#  PRIVATE HELPERS
# ─────────────────────────────────────────────────────────────────────────────
_create_frontend_env() {
  local TARGET_PATH="$1"
  local ENV_FILE="${TARGET_PATH}/.env"

  if [[ -f "$ENV_FILE" ]]; then
    warn ".env already exists at ${ENV_FILE}"
    if confirm "Keep existing frontend .env?"; then
      info "Keeping existing .env"
      return 0
    fi
  fi

  echo ""
  echo -e "${YELLOW}━━━  Frontend .env Setup  ━━━${NC}"
  echo ""

  local ENV_CONTENT=""

  # Auto-fill the most common frontend var
  echo "For Vite use VITE_API_URL  |  For Create React App use REACT_APP_API_URL"
  prompt FE_API_VAR "API URL variable name" "VITE_API_URL"

  local DEFAULT_API_URL="https://${DOMAIN}${API_PREFIX}"
  info "Auto-setting value to: ${DEFAULT_API_URL}"
  if ! confirm "Use ${DEFAULT_API_URL} as the value?"; then
    prompt FE_API_VAL "Enter the API URL"
  else
    FE_API_VAL="$DEFAULT_API_URL"
  fi

  ENV_CONTENT="${FE_API_VAR}=${FE_API_VAL}\n"

  echo ""
  echo "Any other frontend env variables? (type 'done' to finish)"
  while true; do
    prompt FE_KEY "Variable name (or 'done')"
    [[ "$FE_KEY" == "done" ]] && break
    prompt FE_VAL "Value for ${FE_KEY}"
    ENV_CONTENT+="${FE_KEY}=${FE_VAL}\n"
  done

  printf "%b" "$ENV_CONTENT" > "$ENV_FILE"
  chmod 600 "$ENV_FILE"
  chown "${DEPLOY_USER}:${DEPLOY_USER}" "$ENV_FILE"
  success "Frontend .env created at ${ENV_FILE}"
}
