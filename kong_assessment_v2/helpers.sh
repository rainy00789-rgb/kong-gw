# shellcheck shell=bash disable=SC1091,SC2034
# Source this in your own zsh or bash terminal for live typing:
#   source ./helpers.sh
#   KEY=$DISPATCH_KEY ask "Who are you?"
#   KEY= ask "hello"        (no key -> 401)
# Loads the squad keys from .keys (values are never printed) and defines `ask`, which shows
# the panel what is being called (route, model, key NAME, prompt) and then a plain-English
# result: the answer, or why the gateway blocked it.
#   ASK_DRY=1 KEY=$DISPATCH_KEY ask "..."   prints the call header only (no request)
#   ASK_RAW=1 KEY=$DISPATCH_KEY ask "..."   also prints the raw response headers/body
if [ -n "${BASH_SOURCE:-}" ]; then _here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
else eval '_here=${${(%):-%x}:A:h}'; fi   # zsh: directory of this file
[ -f "$_here/.keys" ] && . "$_here/.keys"
export OPENAI_AUTH_HEADER="Bearer ${OPENAI_API_KEY:-}"
P="${KONNECT_PROXY_URL:-http://localhost:8000}"; J='Content-Type: application/json'
ASK_MODEL="${ASK_MODEL:-apex-chat}"

# The ask engine lives in ask_core.sh and is shared with demo.sh, so both print the same thing.
. "$_here/ask_core.sh"

ask() {
  ask_call "$@"
  local _rc=$?
  printf '\n'
  return $_rc
}
if [ -n "${DISPATCH_KEY:-}" ]; then
  echo "helpers loaded: ask (squad keys DISPATCH_KEY and SUPPORT_KEY loaded; values never shown)"
else
  echo "helpers loaded, but no squad keys yet: run ./01-setup.sh first, then source ./helpers.sh again"
fi
