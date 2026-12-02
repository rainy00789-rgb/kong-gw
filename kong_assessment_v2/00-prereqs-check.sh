#!/usr/bin/env bash
# Pre-flight check: tools, Docker, credentials (never printed), gateway status.
# Usage: ./00-prereqs-check.sh
# shellcheck source=lib.sh
. "$(dirname "$0")/lib.sh"
fail=0
chk() { if eval "$2" >/dev/null 2>&1; then ok "$1"; else warn "$1  ->  $3"; fail=1; fi; }

say "Tools"
chk "kongctl installed ($(kongctl version 2>/dev/null | head -1))" "command -v kongctl" "brew install --formula kong/kongctl/kongctl"
chk "docker CLI installed" "command -v docker" "install Docker Desktop"
chk "Docker Desktop running" "docker info" "open -a Docker, wait for the whale icon"
chk "curl + openssl present" "command -v curl && command -v openssl" "xcode-select --install"

say "Credentials (values are never printed)"
read_optional_env
m=$(missing_exports)
if [ -n "$m" ]; then
  for v in $m; do
    case "$v" in
      KONNECT_TOKEN)  warn "KONNECT_TOKEN is not exported in this terminal -> export KONNECT_TOKEN='<paste-new-kpat>'";;
      OPENAI_API_KEY) warn "OPENAI_API_KEY is not exported in this terminal -> export OPENAI_API_KEY='<paste-new-openai-key>'";;
    esac
  done
  die "Missing: $m. Run Step 0 (the exports) in this same terminal window, then re-run ./00-prereqs-check.sh"
fi
ok "KONNECT_TOKEN and OPENAI_API_KEY are exported in this terminal"
load_env
chk "Konnect PAT works" "kongctl get ai-gateways --pat \"\$KONNECT_TOKEN\"" "create a new PAT in Konnect > My Account"
code=$(curl -s -o /dev/null -w '%{http_code}' https://api.openai.com/v1/models -H "Authorization: Bearer $OPENAI_API_KEY")
if [ "$code" = "200" ]; then ok "OpenAI key works (GET /v1/models = 200)"; else warn "OpenAI key check returned HTTP $code -> create a new key"; fail=1; fi

say "Gateway"
id=$(gateway_id)
if [ -n "$id" ]; then ok "AI Gateway '$GATEWAY_NAME' exists in Konnect"; else warn "AI Gateway '$GATEWAY_NAME' not found -> ./01-setup.sh will create it"; fi
if docker ps --format '{{.Names}}' 2>/dev/null | grep -qx "$DP_CONTAINER"; then ok "data plane container $DP_CONTAINER running"; else warn "data plane not running -> ./01-setup.sh"; fi
for c in pii-service redis; do
  if docker ps --format '{{.Names}}' 2>/dev/null | grep -qx "$c"; then ok "$c running"; else warn "$c not running -> ./01-setup.sh"; fi
done
if [ -f "$ROOT/.keys" ]; then ok ".keys present (squad keys)"; else note ".keys not created yet (01-setup.sh creates it)"; fi

echo
if [ "$fail" = 0 ]; then ok "Ready."; else warn "Fix the items above, then re-run."; fi
exit "$fail"
