#!/usr/bin/env bash
# shellcheck shell=bash disable=SC2034
# Shared helpers for the ApexTrans Kong AI Gateway demo scripts.
# Works with macOS bash 3.2 (no bash-4 features). Sourced by every script.

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CFG="$ROOT/konnect"
GATEWAY_NAME="${GATEWAY_NAME:-ai-quickstart}"
DP_CONTAINER="${DP_CONTAINER:-kong-ai-quickstart-gateway}"
WAIT_SECS="${WAIT_SECS:-10}"
PII_IMAGE="kong/ai-pii-service:v0.3.1-en"
REDIS_IMAGE="redis/redis-stack-server:latest"
SECRET_SEL='apex-openai#config.auth.headers[].value'

if [ -t 1 ]; then c_B=$'\033[1m'; c_G=$'\033[32m'; c_Y=$'\033[33m'; c_R=$'\033[31m'; c_C=$'\033[36m'; c_D=$'\033[2m'; c_N=$'\033[0m'
else c_B=""; c_G=""; c_Y=""; c_R=""; c_C=""; c_D=""; c_N=""; fi

say()  { printf '%s\n' "${c_C}${c_B}==> $*${c_N}"; }
ok()   { printf '%s\n' "  ${c_G}✔ $*${c_N}"; }
warn() { printf '%s\n' "  ${c_Y}! $*${c_N}"; }
die()  { printf '%s\n' "  ${c_R}✘ $*${c_N}" >&2; exit 1; }
note() { printf '%s\n' "  ${c_D}$*${c_N}"; }

# A value counts as missing if empty or still a placeholder from env.example / the runbook.
_is_placeholder() {
  case "$1" in ""|*"..."*|*"<"*|*">"*|kpat_|sk-) return 0;; *) return 1;; esac
}

# Names of required exports that are missing in THIS terminal (space-separated).
missing_exports() {
  local m=""
  _is_placeholder "${KONNECT_TOKEN:-}" && m="$m KONNECT_TOKEN"
  _is_placeholder "${OPENAI_API_KEY:-}" && m="$m OPENAI_API_KEY"
  printf '%s' "${m# }"
}

# Credentials come from your terminal exports. An optional .env file is read only to fill
# a variable you have NOT exported; your exports always win and placeholders are ignored.
read_optional_env() {
  local kt="${KONNECT_TOKEN:-}" oa="${OPENAI_API_KEY:-}"
  if [ -f "$ROOT/.env" ]; then
    # shellcheck disable=SC1091
    . "$ROOT/.env"
    if _is_placeholder "${KONNECT_TOKEN:-}"; then KONNECT_TOKEN="$kt"; fi
    if _is_placeholder "${OPENAI_API_KEY:-}"; then OPENAI_API_KEY="$oa"; fi
  fi
  if ! _is_placeholder "$kt"; then KONNECT_TOKEN="$kt"; fi
  if ! _is_placeholder "$oa"; then OPENAI_API_KEY="$oa"; fi
}

load_env() {
  read_optional_env
  unset DISPATCH_KEY SUPPORT_KEY   # only trust keys from this folder's .keys (never an old shell value)
  # shellcheck disable=SC1091
  [ -f "$ROOT/.keys" ] && . "$ROOT/.keys"
  local m; m=$(missing_exports)
  if [ -n "$m" ]; then
    for v in $m; do
      case "$v" in
        KONNECT_TOKEN)  warn "KONNECT_TOKEN is not exported in this terminal -> export KONNECT_TOKEN='<paste-new-kpat>'";;
        OPENAI_API_KEY) warn "OPENAI_API_KEY is not exported in this terminal -> export OPENAI_API_KEY='<paste-new-openai-key>'";;
      esac
    done
    die "Run the export(s) above in THIS terminal window (Step 0 of the runbook), then re-run."
  fi
  export KONNECT_TOKEN OPENAI_API_KEY
  export OPENAI_AUTH_HEADER="Bearer $OPENAI_API_KEY"
  P="${KONNECT_PROXY_URL:-http://localhost:8000}"
  export P
}

# Generate per-squad gateway keys once; stored in .keys (chmod 600, git-ignored).
ensure_keys() {
  if [ ! -s "$ROOT/.keys" ] || [ -z "${DISPATCH_KEY:-}" ] || [ -z "${SUPPORT_KEY:-}" ]; then
    umask 077
    {
      printf "export DISPATCH_KEY='apx-dispatch-%s'\n" "$(openssl rand -hex 16)"
      printf "export SUPPORT_KEY='apx-support-%s'\n" "$(openssl rand -hex 16)"
    } > "$ROOT/.keys"
    chmod 600 "$ROOT/.keys"
    # shellcheck disable=SC1091
    . "$ROOT/.keys"
    ok "generated new squad keys into .keys (values not printed)"
  fi
  export DISPATCH_KEY SUPPORT_KEY
}

kc() { kongctl "$@" --pat "$KONNECT_TOKEN"; }

# apply_file <file> [extra kongctl flags]
apply_file() {
  local f="$1"; shift
  say "kongctl apply -f konnect/$(basename "$f")"
  kongctl apply -f "$f" --auto-approve --pat "$KONNECT_TOKEN" "$@" || die "kongctl apply failed for $(basename "$f")"
}

gateway_id() {
  kongctl get ai-gateway "$GATEWAY_NAME" -o json --jq .id -r --pat "$KONNECT_TOKEN" 2>/dev/null | tr -d '"[:space:]'
}

dp_network() {
  docker inspect "$DP_CONTAINER" -f '{{range $k,$v := .NetworkSettings.Networks}}{{$k}} {{end}}' 2>/dev/null | awk '{print $1}'
}

settle() { # let Konnect push config to the data plane
  local s="${1:-$WAIT_SECS}"
  printf '  %s' "${c_D}syncing to data plane"
  while [ "$s" -gt 0 ]; do printf '.'; sleep 1; s=$((s-1)); done
  printf '%s\n' "${c_N}"
}

# The same engine as `ask` in helpers.sh (ask_core.sh), so demo output and live typing match.
# shellcheck source=ask_core.sh
. "$ROOT/ask_core.sh"

# ask <key-or-empty> "<prompt>": prints the exact equivalent command (key by NAME), the call
# header, then the plain-English result. Sets LAST_CODE, LAST_MODEL, LAST_CACHE, LAST_TIME.
# If nothing answers on the proxy port, it prints one clear line and stops this demo.
ask() {
  local KEY="$1" ASK_SHOWCMD=1 ASK_SNIP="${ASK_SNIP:-220}" ASK_RAW="${ASK_RAW:-${RAW:-}}" rc
  [ "$ASK_RAW" = "0" ] && ASK_RAW=""
  ask_call "$2"; rc=$?
  [ "$rc" = "3" ] && exit 1
  return 0
}

# ask_n "[2/4]" <key-or-empty> "<prompt>": compact repeat, one command line plus the result.
ask_n() {
  local ASK_TAG="$1"
  ask "$2" "$3"
}

# ask_until <code> <max-tries> <key-or-empty> "<prompt>": repeat (visibly) until the gateway
# returns <code>, e.g. while a new config is still syncing to the data plane.
ask_until() {
  local want="$1" max="$2" key="$3" prompt="$4" i=1
  ask "$key" "$prompt"
  while [ "$LAST_CODE" != "$want" ] && [ "$LAST_CODE" != "dry" ] && [ "$i" -lt "$max" ]; do
    i=$((i+1))
    note "got ${LAST_CODE:-none}, want $want: config may still be syncing, retrying in 3 s"
    sleep "${RETRY_SECS:-3}"
    ask_n "[retry $i/$max]" "$key" "$prompt"
  done
}

expect() { # expect <code> "<what>"
  if [ "$LAST_CODE" = "$1" ]; then ok "expected $1, got $1: $2"
  else warn "expected $1, got ${LAST_CODE:-none}: $2"; fi
}

step() { # pause between live steps when PAUSE=1
  printf '\n%s\n' "${c_B}$*${c_N}"
  if [ "${PAUSE:-0}" = "1" ]; then printf '  %s' "${c_D}[Enter]${c_N}"; read -r _; fi
}

flush_cache() { docker exec redis redis-cli FLUSHALL >/dev/null 2>&1 && note "semantic cache flushed (clean Miss/Hit)"; }
