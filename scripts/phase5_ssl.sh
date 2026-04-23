#!/usr/bin/env bash
# =============================================================================
#  scripts/phase5_ssl.sh — SSL certificate via Certbot (Let's Encrypt)
#  Steps: verify DNS → install certbot → get cert → test auto-renewal
# =============================================================================

phase5_ssl() {
  banner "Phase 5 — SSL / HTTPS"

  # ── Step 17: Verify DNS first ──────────────────────────────────────────────
  step 17 "Verify DNS is pointing to this server"
  info "Certbot verifies domain ownership by hitting it over the internet."
  info "If DNS is wrong, certbot will fail."

  local SERVER_IP
  SERVER_IP=$(curl -sf --max-time 5 https://api.ipify.org \
           || curl -sf --max-time 5 https://ifconfig.me \
           || echo "could_not_detect")

  local DNS_IP
  DNS_IP=$(dig +short "$DOMAIN" A 2>/dev/null | tail -1 \
        || nslookup "$DOMAIN" 2>/dev/null | awk '/^Address:/{last=$2} END{print last}' \
        || echo "")

  info "This server's public IP : ${SERVER_IP}"
  info "DNS A record for ${DOMAIN}: ${DNS_IP:-'could not resolve'}"

  if [[ -n "$DNS_IP" && "$SERVER_IP" == "$DNS_IP" ]]; then
    success "DNS is correctly pointing to this server. Ready for SSL."
  else
    warn "DNS mismatch or DNS not yet propagated."
    echo ""
    echo -e "  ${BOLD}Action required:${NC}"
    echo "  1. Log in to your domain registrar (GoDaddy / Namecheap / Cloudflare)"
    echo "  2. Add A record:  ${DOMAIN}      →  ${SERVER_IP}"
    echo "  3. Add A record:  ${WWW_DOMAIN}  →  ${SERVER_IP}"
    echo "  4. Wait 5–15 minutes for DNS to propagate"
    echo "  5. Verify with: nslookup ${DOMAIN}"
    echo ""
    if ! confirm "DNS is correctly set and propagated — proceed with SSL?"; then
      warn "Skipping SSL for now."
      warn "Re-run: sudo bash deploy.sh  (it will load your saved config)"
      warn "Or run:  sudo bash scripts/phase5_ssl.sh  to only redo SSL"
      return 0
    fi
  fi

  # ── Step 18: Install Certbot + get certificate ─────────────────────────────
  step 18 "Install Certbot + get SSL certificate (free from Let's Encrypt)"

  if ! command -v certbot &>/dev/null; then
    info "Installing Certbot..."
    apt-get install -y certbot python3-certbot-nginx 2>&1 | tail -3
    success "Certbot installed."
  else
    success "Certbot already installed: $(certbot --version 2>&1)"
  fi

  info "Requesting certificate for ${DOMAIN} and ${WWW_DOMAIN}..."
  info "Certbot will edit your Nginx config to add HTTPS automatically."

  if certbot --nginx \
       --non-interactive \
       --agree-tos \
       --redirect \
       --email "admin@${DOMAIN}" \
       -d "$DOMAIN" \
       -d "$WWW_DOMAIN" 2>&1; then
    success "SSL certificate installed successfully!"
  else
    warn "Non-interactive mode failed. Trying interactive..."
    certbot --nginx \
      --redirect \
      -d "$DOMAIN" \
      -d "$WWW_DOMAIN" || {
        error "Certbot failed. Common reasons:"
        error "  1. DNS not pointing to this server yet (most common)"
        error "  2. Port 80 blocked by cloud provider firewall (AWS/GCP security groups)"
        error "  3. Typo in the domain name"
        warn "Your site is running on HTTP. Fix DNS and re-run SSL setup."
        return 0
      }
  fi

  # Test auto-renewal
  info "Testing auto-renewal (dry run)..."
  if certbot renew --dry-run 2>&1 | grep -q "success\|Congratulations"; then
    success "Auto-renewal working. Certificate renews every 90 days automatically."
  else
    warn "Auto-renewal test had issues — check: sudo certbot renew --dry-run"
  fi

  systemctl reload nginx
}
