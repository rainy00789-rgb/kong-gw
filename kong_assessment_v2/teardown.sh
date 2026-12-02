#!/usr/bin/env bash
# Remove the ApexTrans demo so you can rebuild from zero.
# Usage: ./teardown.sh            delete all ApexTrans resources in Konnect (keeps gateway,
#                                 data plane, pii-service, redis) + delete .keys
#        ./teardown.sh --containers   ...also remove pii-service and redis
#        ./teardown.sh --full     ...also remove the local data plane + network and DELETE
#                                 the 'ai-quickstart' AI Gateway in Konnect
# shellcheck source=lib.sh
. "$(dirname "$0")/lib.sh"
load_env
MODE="${1:-}"
# delete mode still resolves !env / !secret tags -> give them harmless values if unset
export DISPATCH_KEY="${DISPATCH_KEY:-unused}" SUPPORT_KEY="${SUPPORT_KEY:-unused}"

say "Delete ApexTrans resources from Konnect (kongctl delete -f konnect/apextrans-kongctl-ALL.yaml)"
if [ -n "$(gateway_id)" ]; then
  if kongctl delete -f "$CFG/apextrans-kongctl-ALL.yaml" --auto-approve --force --pat "$KONNECT_TOKEN"; then
    ok "ApexTrans resources deleted"
  else
    warn "kongctl delete reported errors (resources may already be gone). Last resort: ./teardown.sh --full"
  fi
else
  note "gateway '$GATEWAY_NAME' not found -> nothing to delete in Konnect"
fi
rm -f "$ROOT/.keys"; ok ".keys removed (new squad keys are generated on the next run)"

if [ "$MODE" = "--containers" ] || [ "$MODE" = "--full" ]; then
  say "Remove pii-service and redis"
  docker rm -f pii-service redis >/dev/null 2>&1; ok "removed"
fi

if [ "$MODE" = "--full" ]; then
  say "Remove local data plane and delete the AI Gateway in Konnect"
  NET=$(dp_network)
  id=$(gateway_id)
  docker rm -f "$DP_CONTAINER" >/dev/null 2>&1 && ok "data plane container removed"
  [ -n "$NET" ] && docker network rm "$NET" >/dev/null 2>&1 && ok "network $NET removed"
  if [ -n "$id" ]; then
    if kongctl api delete "/v1/ai-gateways/$id" --pat "$KONNECT_TOKEN" >/dev/null 2>&1; then
      ok "AI Gateway '$GATEWAY_NAME' deleted"
    else
      warn "could not delete the gateway; delete it in Konnect > AI Gateways"
    fi
  fi
  rm -f "$ROOT/.state"
fi
echo; ok "Teardown done. Rebuild: ./rebuild-all.sh"
