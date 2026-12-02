#!/usr/bin/env bash
# One-time (idempotent) setup: quickstart data plane, pii-service + redis on the
# gateway network, gateway id lookup, squad keys.
# Usage: ./01-setup.sh           reuse the running gateway if it is healthy
#        ./01-setup.sh --fresh   re-run Kong's quickstart. WARNING: the quickstart
#                                DELETES and recreates the 'ai-quickstart' AI Gateway
#                                (and everything in it) with a new id.
# shellcheck source=lib.sh
. "$(dirname "$0")/lib.sh"
load_env
FRESH=0; [ "${1:-}" = "--fresh" ] && FRESH=1
command -v kongctl >/dev/null || die "kongctl missing: brew install --formula kong/kongctl/kongctl"
docker info >/dev/null 2>&1 || die "Docker Desktop is not running"

say "1/5 AI Gateway control plane + local data plane (Kong quickstart)"
running=0
docker ps --format '{{.Names}}' | grep -qx "$DP_CONTAINER" && running=1
id=$(gateway_id)
if [ "$FRESH" = 0 ] && [ "$running" = 1 ] && [ -n "$id" ]; then
  ok "gateway '$GATEWAY_NAME' exists and $DP_CONTAINER is running -> reusing (use --fresh to recreate)"
else
  note "running: curl -Ls https://get.konghq.com/ai | bash -s -- -k \$KONNECT_TOKEN"
  curl -Ls https://get.konghq.com/ai | bash -s -- -k "$KONNECT_TOKEN" >/tmp/apextrans-quickstart.log 2>&1 \
    || die "quickstart failed, see /tmp/apextrans-quickstart.log"
  ok "quickstart finished (log: /tmp/apextrans-quickstart.log)"
  id=$(gateway_id)
fi
[ -n "$id" ] || die "could not find AI Gateway '$GATEWAY_NAME' in Konnect"
printf "export AI_GATEWAY_ID='%s'\n" "$id" > "$ROOT/.state"
ok "AI_GATEWAY_ID saved to .state (looked up by name, so a new id is fine)"

say "2/5 Wait for the data plane on $P"
i=0
until [ "$(curl -s -o /dev/null -w '%{http_code}' "$P/")" != "000" ]; do
  i=$((i+1)); [ "$i" -gt 60 ] && die "data plane not answering on $P"; sleep 2
done
ok "data plane answering on $P"
kongctl get ai-gateway nodes --gateway-name "$GATEWAY_NAME" --pat "$KONNECT_TOKEN" 2>/dev/null | head -5 || true

say "3/5 Supporting containers on the gateway network"
NET=$(dp_network); [ -n "$NET" ] || die "could not read the data plane's Docker network"
ok "gateway network: $NET"
ensure_container() { # name image
  local name="$1" image="$2"
  if docker ps --format '{{.Names}}' | grep -qx "$name"; then
    docker network connect "$NET" "$name" >/dev/null 2>&1 || true   # in case the network was recreated
    ok "$name already running"
  elif docker ps -a --format '{{.Names}}' | grep -qx "$name"; then
    docker network connect "$NET" "$name" >/dev/null 2>&1 || true
    docker start "$name" >/dev/null && ok "$name restarted"
  else
    docker run -d --name "$name" --network "$NET" "$image" >/dev/null && ok "$name started ($image)"
  fi
}
ensure_container pii-service "$PII_IMAGE"
ensure_container redis "$REDIS_IMAGE"

say "4/5 Warm up pii-service (first start loads its models)"
i=0
until docker logs pii-service 2>&1 | grep -qiE 'listening at|booting worker|application startup complete|running on'; do
  i=$((i+1)); [ "$i" -gt 45 ] && { warn "pii-service not ready yet (check: docker logs pii-service). Continuing."; break; }; sleep 2
done
[ "$i" -le 45 ] && ok "pii-service ready"

say "5/5 Squad keys"
ensure_keys
ok "DISPATCH_KEY / SUPPORT_KEY in .keys (ends …${DISPATCH_KEY: -4} / …${SUPPORT_KEY: -4})"

echo; ok "Setup done. Next: ./demo.sh 1   (or ./demo.sh all to pre-stage everything)"
