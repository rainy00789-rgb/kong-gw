#!/usr/bin/env bash
# Tear down and rebuild the whole demo in minutes.
# Usage: ./rebuild-all.sh             teardown resources -> setup -> D1..D7 with tests
#        ./rebuild-all.sh --fast      teardown -> setup -> one-shot apply of the final state (no tests)
#        ./rebuild-all.sh --fresh     full teardown (gateway + containers) -> new quickstart -> D1..D7
#        ./rebuild-all.sh --staged N  rebuild only up to demo N (e.g. pre-stage D1 before the call)
# shellcheck source=lib.sh
. "$(dirname "$0")/lib.sh"
load_env
start=$(date +%s); FAST=0; FRESH=0; UPTO=7
while [ $# -gt 0 ]; do
  case "$1" in --fast) FAST=1;; --fresh) FRESH=1;; --staged) UPTO="$2"; shift;; esac; shift
done
if [ "$FRESH" = 1 ]; then "$ROOT/teardown.sh" --full; "$ROOT/01-setup.sh" --fresh
else "$ROOT/teardown.sh"; "$ROOT/01-setup.sh"; fi || die "setup failed"
if [ "$FAST" = 1 ]; then
  "$ROOT/demo.sh" all
else
  n=1
  while [ "$n" -le "$UPTO" ]; do "$ROOT/demo.sh" "$n" || die "demo $n failed"; n=$((n+1)); done
fi
end=$(date +%s)
echo; ok "Rebuilt through D$UPTO in $(( (end-start)/60 ))m $(( (end-start)%60 ))s"
