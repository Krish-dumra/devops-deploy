#!/usr/bin/env bash
# =============================================================================
#  scripts/phase2_backend.sh — Backend setup + redeploy functions
#  Steps: clone → .env → npm install → build (TS only) → pm2 start → verify
# =============================================================================

phase2_backend() {
  banner "Phase 2 — Backend Setup"

  local BACKEND_PATH="${DEPLOY_HOME}/${BACKEND_DIR}"

  # ── Step 4: Clone backend ──────────────────────────────────────────────────
  step 4 "Clone the backend repository"
  _clone_repo "$BACKEND_REPO" "$BACKEND_PATH"

  # ── Step 5: Create .env ────────────────────────────────────────────────────
  step 5 "Create backend .env file (CRITICAL — never in git)"
  _create_env "$BACKEND_PATH" "backend"

  # ── Step 6: Install dependencies ───────────────────────────────────────────
  step 6 "Install backend dependencies (npm install)"
  info "npm reads package.json and downloads all libraries automatically."
  sudo -u "$DEPLOY_USER" bash -c "cd '${BACKEND_PATH}' && npm install 2>&1 | tail -5"
  success "Backend dependencies installed."

  # ── Step 7: Build (TypeScript only) ───────────────────────────────────────
  if [[ "$BACKEND_IS_TS" == "true" ]]; then
    step 7 "Build backend (TypeScript → JavaScript)"
    info "Compiling TypeScript. Output goes to ${BACKEND_PATH}/dist/"
    sudo -u "$DEPLOY_USER" bash -c "cd '${BACKEND_PATH}' && npm run build"
    success "Backend compiled to /dist."
  else
    step 7 "Backend build — SKIPPED (plain JavaScript needs no build)"
  fi

  # ── Step 8: Start with PM2 (USING PM2 — actually launching the app) ────────
  step 8 "Start backend with PM2 (launching the app using the PM2 tool)"
  info "This is different from Step 3b — that installed PM2, this runs your app with it."
  info "Entry point : ${BACKEND_ENTRY}"
  info "Port        : ${BACKEND_PORT}"

  if sudo -u "$DEPLOY_USER" pm2 describe "backend" &>/dev/null 2>&1; then
    warn "PM2 process 'backend' already running — restarting."
    sudo -u "$DEPLOY_USER" bash -c "cd '${BACKEND_PATH}' && pm2 restart backend"
  else
    sudo -u "$DEPLOY_USER" bash -c "cd '${BACKEND_PATH}' && pm2 start '${BACKEND_ENTRY}' --name 'backend'"
  fi

  sudo -u "$DEPLOY_USER" pm2 save

  # Set PM2 to auto-start on server reboot
  local STARTUP_CMD
  STARTUP_CMD=$(sudo -u "$DEPLOY_USER" pm2 startup systemd -u "$DEPLOY_USER" --hp "$DEPLOY_HOME" 2>/dev/null | grep "^sudo")
  if [[ -n "$STARTUP_CMD" ]]; then
    eval "$STARTUP_CMD" > /dev/null 2>&1 || true
  fi
  success "PM2 configured to survive server reboots."

  # ── Step 9: Verify ─────────────────────────────────────────────────────────
  step 9 "Verify backend is running"
  _verify_backend
}

# ─────────────────────────────────────────────────────────────────────────────
#  REDEPLOY function (called by redeploy.sh)
# ─────────────────────────────────────────────────────────────────────────────
redeploy_backend() {
  local BACKEND_PATH="${DEPLOY_HOME}/${BACKEND_DIR}"
  banner "Updating Backend"

  info "Pulling latest code..."
  sudo -u "$DEPLOY_USER" git -C "$BACKEND_PATH" pull

  info "Installing any new dependencies..."
  sudo -u "$DEPLOY_USER" bash -c "cd '${BACKEND_PATH}' && npm install 2>&1 | tail -3"

  if [[ "$BACKEND_IS_TS" == "true" ]]; then
    info "Rebuilding TypeScript..."
    sudo -u "$DEPLOY_USER" bash -c "cd '${BACKEND_PATH}' && npm run build"
  fi

  info "Restarting via PM2..."
  sudo -u "$DEPLOY_USER" pm2 restart backend
  sudo -u "$DEPLOY_USER" pm2 save

  sleep 2
  _verify_backend
}

# ─────────────────────────────────────────────────────────────────────────────
#  PRIVATE HELPERS
# ─────────────────────────────────────────────────────────────────────────────
_clone_repo() {
  local REPO_URL="$1"
  local TARGET_PATH="$2"

  mkdir -p "$DEPLOY_HOME"
  chown "$DEPLOY_USER:$DEPLOY_USER" "$DEPLOY_HOME"

  if [[ -d "${TARGET_PATH}/.git" ]]; then
    warn "Repo already cloned at ${TARGET_PATH}."
    if confirm "Run git pull to update it?"; then
      sudo -u "$DEPLOY_USER" git -C "$TARGET_PATH" pull
      success "Repo updated via git pull."
    else
      info "Skipping — using existing code."
    fi
    return 0
  fi

  info "Cloning ${REPO_URL} → ${TARGET_PATH}"

  if [[ "$PRIVATE_REPO" == "true" ]]; then
    local AUTHED_URL
    AUTHED_URL=$(echo "$REPO_URL" | sed "s|https://|https://${GH_TOKEN}@|")
    sudo -u "$DEPLOY_USER" git clone "$AUTHED_URL" "$TARGET_PATH"
    # Remove token from remote URL immediately after clone
    sudo -u "$DEPLOY_USER" git -C "$TARGET_PATH" remote set-url origin "$REPO_URL"
    success "Private repo cloned (token removed from remote URL for security)."
  else
    sudo -u "$DEPLOY_USER" git clone "$REPO_URL" "$TARGET_PATH"
    success "Repo cloned."
  fi
}

_create_env() {
  local TARGET_PATH="$1"
  local ENV_TYPE="$2"   # "backend" or "frontend"
  local ENV_FILE="${TARGET_PATH}/.env"

  if [[ -f "$ENV_FILE" ]]; then
    warn ".env already exists at ${ENV_FILE}"
    if confirm "Keep existing .env? (No = overwrite it)"; then
      info "Keeping existing .env"
      return 0
    fi
  fi

  echo ""
  echo -e "${YELLOW}━━━  ${ENV_TYPE} .env Setup  ━━━${NC}"
  echo "Enter your environment variables one by one."
  echo "Get these values from the developer."
  echo "Type 'done' as the key name when you are finished."
  echo ""

  local ENV_CONTENT=""

  if [[ "$ENV_TYPE" == "backend" ]]; then
    ENV_CONTENT="NODE_ENV=production\nPORT=${BACKEND_PORT}\n"
    info "Pre-filled: NODE_ENV=production  PORT=${BACKEND_PORT}"
    echo ""
  fi

  while true; do
    prompt ENV_KEY "Variable name (or 'done' to finish)"
    [[ "$ENV_KEY" == "done" ]] && break
    prompt_secret ENV_VAL "Value for ${ENV_KEY}"
    ENV_CONTENT+="${ENV_KEY}=${ENV_VAL}\n"
  done

  printf "%b" "$ENV_CONTENT" > "$ENV_FILE"
  chmod 600 "$ENV_FILE"
  chown "${DEPLOY_USER}:${DEPLOY_USER}" "$ENV_FILE"

  success ".env created at ${ENV_FILE}  (mode 600 — owner-only read)"
  critical "This file contains secrets — never commit, share, or paste it anywhere."
}

_verify_backend() {
  info "Waiting 3 seconds for app to initialize..."
  sleep 3

  local STATUS
  STATUS=$(sudo -u "$DEPLOY_USER" pm2 jlist 2>/dev/null \
    | python3 -c "
import sys, json
try:
  procs = json.load(sys.stdin)
  for p in procs:
    if p['name'] == 'backend':
      print(p['pm2_env']['status'])
      break
  else:
    print('not_found')
except:
  print('error')
" 2>/dev/null || echo "unknown")

  if [[ "$STATUS" == "online" ]]; then
    success "Backend is ONLINE (PM2 status: online)"
  else
    error "Backend PM2 status: ${STATUS}"
    warn "Last 20 log lines:"
    echo "────────────────────────────────────────"
    sudo -u "$DEPLOY_USER" pm2 logs backend --lines 20 --nostream 2>/dev/null || true
    echo "────────────────────────────────────────"
    critical "Fix the error above. Common causes:"
    critical "  • Wrong entry point file name"
    critical "  • Missing or wrong .env variable"
    critical "  • npm install not completed"
    if ! confirm "Backend is down. Continue anyway? (NOT recommended)"; then
      error "Deployment stopped. Fix backend then re-run."
      exit 1
    fi
  fi

  # Quick connectivity check
  if curl -sf "http://localhost:${BACKEND_PORT}" -o /dev/null --max-time 5 \
  || curl -sf "http://localhost:${BACKEND_PORT}${API_PREFIX}" -o /dev/null --max-time 5; then
    success "Backend is responding on port ${BACKEND_PORT}."
  else
    warn "Could not curl port ${BACKEND_PORT}. App may be running but needs a valid route."
    warn "Check pm2 logs backend if API calls fail later."
  fi
}
