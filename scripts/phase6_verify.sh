#!/usr/bin/env bash
# =============================================================================
#  scripts/phase6_verify.sh — Final verification + deployment summary
#  Step 19: Run 6 checks, print redeploy commands, show live URL
# =============================================================================

phase6_verify() {
  banner "Phase 6 — Final Verification"
  step 19 "Running all system checks"

  local PASS=0
  local FAIL=0
  local FRONTEND_BUILD_PATH="${DEPLOY_HOME}/${FRONTEND_DIR}/${FRONTEND_BUILD_DIR}"

  _check() {
    local LABEL="$1"
    local CMD="$2"
    if eval "$CMD" > /dev/null 2>&1; then
      success "${LABEL}"
      ((PASS++)) || true
    else
      error   "${LABEL}"
      ((FAIL++)) || true
    fi
  }

  echo ""
  _check "PM2 backend is ONLINE" \
    "sudo -u '$DEPLOY_USER' pm2 jlist 2>/dev/null \
     | python3 -c \"
import sys,json
procs=json.load(sys.stdin)
matched=[p for p in procs if p['name']=='backend' and p['pm2_env']['status']=='online']
exit(0 if matched else 1)
\""

  _check "Nginx service is running" \
    "systemctl is-active --quiet nginx"

  _check "HTTP responds on port 80" \
    "curl -sf --max-time 5 http://localhost -o /dev/null"

  _check "HTTPS responds on https://${DOMAIN}" \
    "curl -sf --max-time 10 https://${DOMAIN} -o /dev/null"

  _check "API endpoint responds at ${API_PREFIX}" \
    "curl -sf --max-time 10 https://${DOMAIN}${API_PREFIX} -o /dev/null \
     || curl -sf --max-time 10 http://localhost:${BACKEND_PORT}${API_PREFIX} -o /dev/null"

  _check "Frontend index.html exists in build folder" \
    "test -f '${FRONTEND_BUILD_PATH}/index.html'"

  # ── Results ────────────────────────────────────────────────────────────────
  echo ""
  echo -e "${BOLD}━━━  Results: ${GREEN}${PASS} passed${NC}${BOLD} / ${RED}${FAIL} failed${NC}${BOLD}  ━━━${NC}"

  if [[ $FAIL -eq 0 ]]; then
    echo ""
    echo -e "${BOLD}${GREEN}"
    echo "  ╔══════════════════════════════════════════════════╗"
    echo "  ║  DEPLOYMENT COMPLETE — YOUR SITE IS LIVE!       ║"
    echo "  ╚══════════════════════════════════════════════════╝${NC}"
    echo ""
    echo -e "  ${BOLD}Site URL  :${NC} https://${DOMAIN}"
    echo -e "  ${BOLD}API URL   :${NC} https://${DOMAIN}${API_PREFIX}"
    echo -e "  ${BOLD}Backend   :${NC} ${DEPLOY_HOME}/${BACKEND_DIR}  (PM2 name: backend)"
    echo -e "  ${BOLD}Frontend  :${NC} ${DEPLOY_HOME}/${FRONTEND_DIR}/${FRONTEND_BUILD_DIR}"
  else
    echo ""
    warn "${FAIL} check(s) failed. Troubleshooting tips:"
    echo ""
    echo "  PM2 errored?     → sudo -u ${DEPLOY_USER} pm2 logs backend"
    echo "  Nginx failed?    → sudo nginx -t"
    echo "  HTTPS failing?   → sudo certbot --nginx -d ${DOMAIN} -d ${WWW_DOMAIN}"
    echo "  API not found?   → check API_PREFIX matches your backend routes"
  fi

  # ── Useful commands cheatsheet ──────────────────────────────────────────────
  echo ""
  echo -e "${BOLD}━━━  Useful Commands  ━━━${NC}"
  echo ""
  echo -e "${CYAN}# PM2 — manage backend process${NC}"
  echo "  pm2 status                       # see if backend is online"
  echo "  pm2 logs backend                 # live logs"
  echo "  pm2 logs backend --lines 50      # last 50 lines"
  echo "  pm2 restart backend              # restart after code change"
  echo "  pm2 stop backend                 # stop temporarily"
  echo ""
  echo -e "${CYAN}# Nginx${NC}"
  echo "  sudo nginx -t                    # test config before reloading"
  echo "  sudo systemctl reload nginx      # apply config changes"
  echo "  sudo cat /var/log/nginx/${DOMAIN}.error.log"
  echo ""
  echo -e "${CYAN}# SSL${NC}"
  echo "  sudo certbot renew --dry-run     # test auto-renewal"
  echo "  sudo certbot certificates        # show installed certs + expiry"
  echo ""

  # ── Redeploy commands ───────────────────────────────────────────────────────
  echo -e "${BOLD}━━━  Future Redeploy (every time developer pushes new code)  ━━━${NC}"
  echo ""
  echo -e "${CYAN}# Option 1: Use the redeploy script (recommended)${NC}"
  echo "  sudo bash redeploy.sh"
  echo ""
  echo -e "${CYAN}# Option 2: Manual commands${NC}"
  echo ""
  echo -e "${YELLOW}# Update backend:${NC}"
  echo "  cd ${DEPLOY_HOME}/${BACKEND_DIR}"
  echo "  git pull"
  echo "  npm install"
  if [[ "$BACKEND_IS_TS" == "true" ]]; then
    echo "  npm run build          # TypeScript — always rebuild"
  fi
  echo "  pm2 restart backend"
  echo ""
  echo -e "${YELLOW}# Update frontend:${NC}"
  echo "  cd ${DEPLOY_HOME}/${FRONTEND_DIR}"
  echo "  git pull"
  echo "  npm install"
  echo "  npm run build          # ALWAYS rebuild after any code change"
  echo "  # No nginx restart needed — it reads new /dist files automatically"
  echo ""
}
