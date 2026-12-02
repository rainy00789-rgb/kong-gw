# ApexTrans × Kong AI Gateway: automated demo kit (v2)

Everything for the live Konnect demo (Initial Setup + D1–D8), automated so you can
tear it all down and rebuild it in minutes. Open **ApexTrans_Demo_Runbook.html** and follow it
top to bottom: it is one checklist with copy buttons, talk tracks, expected output and Konnect
click paths, so you don't need separate notes.

## Layout
```
kong_assessment_v2/                   (~/Desktop/kong_assessment_v2)
├── ApexTrans_Demo_Runbook.html       start here: the whole process as one checklist
├── README.md · CLEANUP_LIST.md
├── env.example                       OPTIONAL, not needed (you export the keys instead)
├── 00-prereqs-check.sh               tools, Docker, PAT + OpenAI key (never printed)
├── 01-setup.sh [--fresh]             quickstart data plane, pii-service + redis, keys
├── demo.sh <1..8|7-outage|7-restore|all|status|show N>
├── d8-traffic.sh [rounds]            traffic mix for the D8 dashboards
├── teardown.sh [--containers|--full] delete everything ApexTrans (or the whole gateway)
├── rebuild-all.sh [--fast|--fresh|--staged N]
├── helpers.sh                        `source ./helpers.sh` → your old `ask` for live typing
├── ask_core.sh                       the one `ask` engine shared by helpers.sh and demo.sh (same output both ways)
├── lib.sh                            shared functions (sourced by the scripts)
├── konnect/                          one kongctl file per demo (what each demo ADDS)
│   ├── apextrans-kongctl.yaml                 D1 provider, auth strategy, groups, consumers, apex-chat
│   ├── apextrans-kongctl-team-keys.yaml       D2 squad API keys
│   ├── apextrans-kongctl-rate-limits.yaml     D3 token budgets
│   ├── apextrans-kongctl-prompt-guard.yaml    D4 prompt guard + system prompt
│   ├── apextrans-kongctl-pii.yaml             D5 PII sanitizer
│   ├── apextrans-kongctl-semantic-cache.yaml  D6 semantic cache
│   ├── apextrans-kongctl-failover.yaml        D7 second target + failover settings
│   ├── apextrans-kongctl-failover-outage.yaml D7 simulated outage
│   └── apextrans-kongctl-ALL.yaml             final state in one file (pre-stage / teardown)
└── interview/                        QA_PREP, SLIDE_CONTENT, APEXTRANS_PLAN, PLATFORM_BREADTH, visuals/
```

## Fast path
Open one terminal and stay in it for every step (exports only live in that window).
Replace the two placeholders before pressing Enter:
```bash
export KONNECT_TOKEN='<paste-new-kpat>'
export OPENAI_API_KEY='<paste-new-openai-key>'
cd ~/Desktop/kong_assessment_v2
```
Then, in the same window:
```bash
chmod +x *.sh
./00-prereqs-check.sh
./01-setup.sh
source ./helpers.sh
./demo.sh 1
```
Every check prints the exact call first, e.g. `$ KEY=$DISPATCH_KEY ask "..."` (key by name, never its value), then the result. If nothing answers on localhost:8000 the demo stops with one line: the data plane is not running (did Docker restart?), run ./01-setup.sh.

Continue with `./demo.sh 2` through `./demo.sh 7`, then `./demo.sh 7-outage`,
`./demo.sh 7-restore` and `./demo.sh 8`. Each takes 30–60 s. Use `./rebuild-all.sh` to start
over (about 5–7 min) and `./teardown.sh --full` to remove everything.

No `.env` is needed. If a missing variable stops a script, it names the variable and shows
the `export` line to run. Code blocks here and in the runbook have no `#` comments, because
interactive zsh pastes them as text (run `setopt interactive_comments` if you want them).

## How the files combine (important)
`kongctl apply` only creates and updates; it never deletes. So each demo file is applied
**on its own, in order**, and later files redefine `apex-chat` (and the consumers) with the
cumulative settings. Do **not** pass several demo files in one command: kongctl rejects
the same `ref` appearing in two files. `apextrans-kongctl-ALL.yaml` holds the final state
with every resource exactly once, for one-shot pre-staging and for `teardown.sh`.

## Secrets
Your PAT and OpenAI key live only in your terminal session (`export`). The generated squad
keys live in `.keys` (chmod 600, git-ignored). YAML files read them with `!secret`/`!env`.
An optional `.env` is still honored if present, but your exports always win and placeholder
values are ignored. Rotate the OpenAI key and PAT
after the interview (the semantic-cache policy shows the OpenAI header in its config).
