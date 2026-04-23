#!/usr/bin/env bash
# =============================================================================
#  scripts/phase1_server.sh — Server preparation
#  Steps: OS update → Node.js install → PM2 install → Firewall
# =============================================================================

phase1_server_prep() {
  banner "Phase 1 — Server Preparation"

  # ── Step 2: Update OS ──────────────────────────────────────────────────────
  step 2 "Update OS packages"
  info "Running apt update + upgrade. This takes 2–5 minutes on a fresh server..."
  apt-get update -qq
  DEBIAN_FRONTEND=noninteractive apt-get upgrade -y -qq
  success "OS packages up to date."

  # ── Create deploy user if needed ───────────────────────────────────────────
  if [[ "$DEPLOY_USER" != "root" ]]; then
    if ! id "$DEPLOY_USER" &>/dev/null; then
      info "Creating user: ${DEPLOY_USER}"
      useradd -m -s /bin/bash "$DEPLOY_USER"
      usermod -aG sudo "$DEPLOY_USER"
      success "User ${DEPLOY_USER} created and added to sudo group."
    else
      info "User ${DEPLOY_USER} already exists — skipping creation."
    fi
  fi

  # ── Step 3: Install Node.js ────────────────────────────────────────────────
  step 3 "Install Node.js v${NODE_VERSION} + Git"

  if command -v node &>/dev/null; then
    CURRENT_NODE=$(node -v | sed 's/v//' | cut -d. -f1)
    if [[ "$CURRENT_NODE" == "$NODE_VERSION" ]]; then
      success "Node.js v${NODE_VERSION} already installed. Skipping."
    else
      warn "Node.js v${CURRENT_NODE} found but v${NODE_VERSION} required. Reinstalling..."
      curl -fsSL "https://deb.nodesource.com/setup_${NODE_VERSION}.x" | bash - 2>&1 | tail -3
      apt-get install -y nodejs 2>&1 | tail -3
    fi
  else
    info "Installing Node.js v${NODE_VERSION}..."
    curl -fsSL "https://deb.nodesource.com/setup_${NODE_VERSION}.x" | bash - 2>&1 | tail -3
    apt-get install -y nodejs 2>&1 | tail -3
  fi

  apt-get install -y git curl dnsutils 2>&1 | tail -3

  success "Node $(node -v)  |  npm v$(npm -v)  |  git $(git --version | awk '{print $3}')"

  # ── Step 3b: Install PM2 (the TOOL — one time, globally) ──────────────────
  step "3b" "Install PM2 globally (installing the tool — one time only)"
  info "PM2 keeps Node.js alive in the background. This installs it as a system tool."

  if command -v pm2 &>/dev/null; then
    success "PM2 $(pm2 --version) already installed."
  else
    npm install -g pm2 --quiet
    success "PM2 $(pm2 --version) installed globally."
  fi

  # ── Firewall ───────────────────────────────────────────────────────────────
  step "+" "Configure UFW firewall"
  apt-get install -y ufw -qq

  ufw --force reset > /dev/null
  ufw default deny incoming  > /dev/null
  ufw default allow outgoing > /dev/null
  ufw allow ssh              > /dev/null
  ufw allow 80/tcp           > /dev/null
  ufw allow 443/tcp          > /dev/null
  ufw --force enable         > /dev/null

  success "Firewall configured: SSH (22) + HTTP (80) + HTTPS (443) open."
}
