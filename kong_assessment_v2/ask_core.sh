# shellcheck shell=bash disable=SC2034
# The one `ask` engine used everywhere: helpers.sh (live typing) and demo.sh / d8-traffic.sh
# (via lib.sh). Same header, same verdicts, so the scripted demo and live typing never drift.
# Works when sourced in macOS bash 3.2 and in zsh. Key VALUES are never printed, only names.
#
#   KEY=... ask_call "prompt"   one call. Sets LAST_CODE LAST_MODEL LAST_CACHE LAST_TIME.
#   ASK_SHOWCMD=1   first print the exact equivalent command, e.g.  $ KEY=$DISPATCH_KEY ask "..."
#   ASK_TAG="[2/4]" compact repeat: one command line, then the result (no 4-line header)
#   ASK_SNIP=220    shorten the answer to N characters (scripts); live typing shows it all
#   ASK_DRY=1       print the call only, send nothing      ASK_RAW=1  also print raw headers/body
# Returns 3 when nothing answered on the proxy port (data plane not running).

_ask_colors() {
  _a_b=""; _a_g=""; _a_r=""; _a_y=""; _a_c=""; _a_d=""; _a_n=""
  if [ -t 1 ] && command -v tput >/dev/null 2>&1 && [ "$(tput colors 2>/dev/null || echo 0)" -ge 8 ]; then
    _a_b=$(tput bold); _a_g=$(tput setaf 2); _a_r=$(tput setaf 1); _a_y=$(tput setaf 3)
    _a_c=$(tput setaf 6); _a_d=$(tput dim 2>/dev/null || true); _a_n=$(tput sgr0)
  fi
}

# Name of the key in KEY, never its value.
_ask_keyname() {
  if [ -z "${KEY:-}" ]; then echo "none (no API key sent)"
  elif [ -n "${DISPATCH_KEY:-}" ] && [ "$KEY" = "$DISPATCH_KEY" ]; then echo "dispatch-copilot-app (DISPATCH_KEY)"
  elif [ -n "${SUPPORT_KEY:-}" ] && [ "$KEY" = "$SUPPORT_KEY" ]; then echo "support-bot-app (SUPPORT_KEY)"
  else echo "unrecognised key (not a squad key)"
  fi
}

# How KEY would be typed on the command line: a variable NAME, never the value.
_ask_keyexpr() {
  if [ -z "${KEY:-}" ]; then printf '%s' 'KEY='
  elif [ -n "${DISPATCH_KEY:-}" ] && [ "$KEY" = "$DISPATCH_KEY" ]; then printf '%s' 'KEY=$DISPATCH_KEY'
  elif [ -n "${SUPPORT_KEY:-}" ] && [ "$KEY" = "$SUPPORT_KEY" ]; then printf '%s' 'KEY=$SUPPORT_KEY'
  elif [ "$KEY" = "not-a-real-key" ]; then printf '%s' 'KEY=not-a-real-key'
  else printf '%s' 'KEY=<other key, value hidden>'
  fi
}

# Pull a JSON string field ("content" or "message") out of a response file and unescape it.
_ask_field() {
  tr -d '\r' < "$1" | grep -E -o "\"$2\": ?\"([^\"\\\\]|\\\\.)*\"" | head -1 \
    | sed -e "s/^\"$2\": *\"//" -e 's/"$//' -e 's/\\n/ /g' -e 's/\\"/"/g' -e "s/\\\\u2019/'/g"
}

_ask_hdr() {
  tr -d '\r' < "$1" | grep -i "^$2:" | tail -1 | sed 's/^[^:]*: *//'
}

ask_call() {
  _ask_colors
  local prompt="${1:-}" base="${KONNECT_PROXY_URL:-http://localhost:8000}" url keyname keyexpr esc hdr body out rc
  local code model cache secs left limit msg content ind="  "
  url="$base/v1/chat/completions"
  keyname=$(_ask_keyname); keyexpr=$(_ask_keyexpr)
  LAST_CODE=""; LAST_MODEL=""; LAST_CACHE=""; LAST_TIME=""
  if [ -n "${ASK_TAG:-}" ]; then
    printf '%s\n' "  ${_a_d}${ASK_TAG}${_a_n} ${_a_b}\$ $keyexpr ask \"$prompt\"${_a_n}"
    ind="      "
  else
    if [ -n "${ASK_SHOWCMD:-}" ]; then printf '%s\n' "${_a_b}\$ $keyexpr ask \"$prompt\"${_a_n}"; fi
    printf '%s\n' "${_a_c}${_a_b}── Calling apex-chat on the Kong AI Gateway ───────────${_a_n}"
    printf '%s\n' "  ${_a_b}POST${_a_n} $url"
    printf '%s\n' "  ${_a_b}Model:${_a_n}  ${ASK_MODEL:-apex-chat}  (virtual model in Kong; apps never name the real provider)"
    printf '%s\n' "  ${_a_b}Key:${_a_n}    $keyname"
    printf '%s\n' "  ${_a_b}Prompt:${_a_n} \"$prompt\""
  fi
  if [ -n "${ASK_DRY:-}" ]; then printf '%s\n' "$ind${_a_d}(dry run: request not sent)${_a_n}"; LAST_CODE="dry"; return 0; fi
  esc=$(printf '%s' "$prompt" | sed -e 's/\\/\\\\/g' -e 's/"/\\"/g')
  hdr=$(mktemp); body=$(mktemp)
  out=$(curl -s -o "$body" -D "$hdr" -w '%{http_code} %{time_total}' --max-time "${ASK_TIMEOUT:-60}" \
        -X POST "$url" -H 'Content-Type: application/json' -H "X-API-Key: ${KEY:-}" \
        -d "{\"model\":\"${ASK_MODEL:-apex-chat}\",\"messages\":[{\"role\":\"user\",\"content\":\"$esc\"}]}")
  rc=$?
  code="${out%% *}"; secs="${out##* }"
  [ -z "${ASK_TAG:-}" ] && printf '%s\n' "${_a_c}${_a_b}── AI Gateway response ────────────────────────────────${_a_n}"
  if [ -z "$code" ] || [ "$code" = "000" ]; then
    LAST_CODE="000"
    if [ "$rc" = "28" ]; then
      printf '%s\n' "$ind${_a_r}${_a_b}No response from $base within ${ASK_TIMEOUT:-60} s: the gateway or OpenAI timed out. Try the call again.${_a_n}"
    else
      printf '%s\n' "$ind${_a_r}${_a_b}No response from $base: the data plane is not running (did Docker restart?). Run ./01-setup.sh${_a_n}"
    fi
    rm -f "$hdr" "$body"; printf '\n'; return 3
  fi
  LAST_CODE="$code"
  secs=$(printf '%.2f' "$secs" 2>/dev/null || printf '%s' "$secs"); LAST_TIME="$secs"
  model=$(_ask_hdr "$hdr" 'x-kong-llm-model'); LAST_MODEL="$model"
  cache=$(_ask_hdr "$hdr" 'x-cache-status'); LAST_CACHE="$cache"
  left=$(_ask_hdr "$hdr" 'x-ai-ratelimit-remaining-minute')
  [ -n "$left" ] || left=$(tr -d '\r' < "$hdr" | grep -i '^x-ai-ratelimit-remaining' | tail -1 | sed 's/^[^:]*: *//')
  limit=$(_ask_hdr "$hdr" 'x-ai-ratelimit-limit-minute')
  [ -n "$limit" ] || limit=$(tr -d '\r' < "$hdr" | grep -i '^x-ai-ratelimit-limit' | tail -1 | sed 's/^[^:]*: *//')
  msg=$(_ask_field "$body" message)
  content=$(_ask_field "$body" content)
  if [ -n "${ASK_SNIP:-}" ] && [ "${#content}" -gt "${ASK_SNIP}" ]; then content="$(printf '%s' "$content" | cut -c1-"$ASK_SNIP")…"; fi
  local extra=""
  [ -n "$cache" ] && extra="$extra · cache $cache"
  [ -n "$left" ] && extra="$extra · budget $left/${limit:-?} tokens left"
  extra="$extra · ${secs}s"
  case "$code" in
    200)
      printf '%s\n' "$ind${_a_g}${_a_b}HTTP 200 · answered${_a_n}${model:+ by $model}$extra"
      [ -n "$content" ] && printf '%s\n' "$ind${_a_d}Answer:${_a_n} $content";;
    400)
      if printf '%s' "$msg" | grep -qi 'prompt pattern'; then
        printf '%s\n' "$ind${_a_r}${_a_b}HTTP 400 · Blocked by AI Prompt Guard${_a_n} (stopped at the gateway: never reached OpenAI, 0 tokens spent)$extra"
      else
        printf '%s\n' "$ind${_a_r}${_a_b}HTTP 400 · Rejected by the gateway${_a_n}$extra"
      fi
      [ -n "$msg" ] && printf '%s\n' "${ind}Gateway says: \"$msg\"";;
    401)
      printf '%s\n' "$ind${_a_r}${_a_b}HTTP 401 · Rejected: no valid squad API key${_a_n} (no anonymous AI access)$extra"
      [ -n "$msg" ] && printf '%s\n' "${ind}Gateway says: \"$msg\"";;
    429)
      printf '%s\n' "$ind${_a_y}${_a_b}HTTP 429 · Blocked: this squad's token budget is used up${_a_n} (AI Rate Limiting, before OpenAI)$extra"
      [ -n "$msg" ] && printf '%s\n' "${ind}Gateway says: \"$msg\"";;
    404)
      printf '%s\n' "$ind${_a_y}${_a_b}HTTP 404 · No route yet${_a_n} (config still syncing to the data plane)$extra"
      [ -n "$msg" ] && printf '%s\n' "${ind}Gateway says: \"$msg\"";;
    *)
      printf '%s\n' "$ind${_a_y}${_a_b}HTTP $code${_a_n}${model:+ · $model}$extra"
      [ -n "$msg" ] && printf '%s\n' "${ind}Gateway says: \"$msg\""
      [ -n "$content" ] && printf '%s\n' "${ind}Answer: $content";;
  esac
  if [ -n "${ASK_RAW:-}" ]; then printf '%s\n' "${_a_d}"; cat "$hdr" "$body"; printf '%s\n' "${_a_n}"; fi
  rm -f "$hdr" "$body"
  return 0
}
