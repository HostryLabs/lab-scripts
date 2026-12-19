#!/usr/bin/env bash
# run-agent.sh - one unattended `claude -p` job. The run counts as failed unless ALL hold:
#   1. the CLI exit code is 0
#   2. stdout is JSON with is_error == false and subtype == "success"
#   3. permission_denials is empty
#   4. the expected side effect happened (a new commit in $REPO, or a report file)
# Exit codes: 0 ok, 1 agent/check failed, 75 another run holds the lock.
set -uo pipefail

REPO=${REPO:-/srv/agentjob/sitecheck}          # git checkout the agent works in
RUN_DIR=${RUN_DIR:-/var/lib/agentjob/runs}     # JSON + stderr of every run are kept here
LOCK=${LOCK:-/run/agentjob/agent.lock}
AGENT=${AGENT:-claude}                         # path to the CLI (a stub in the lab)
PROMPT_FILE=${PROMPT_FILE:-/etc/agentjob/prompt.txt}
MAX_SECONDS=${MAX_SECONDS:-1500}               # hard wall-clock cap, below TimeoutStartSec
EXPECT=${EXPECT:-commit}                       # "commit" or "file:/path/to/report"

mkdir -p "$RUN_DIR" "$(dirname "$LOCK")"
exec 9>"$LOCK"
if ! flock -n 9; then
  echo "run-agent: previous run still holds $LOCK, not starting" >&2
  exit 75
fi

stamp=$(date -u +%Y%m%dT%H%M%SZ)
out="$RUN_DIR/$stamp.json"; err="$RUN_DIR/$stamp.stderr"
fail() { echo "run-agent: FAIL: $*" >&2; echo "run-agent: output kept in $out and $err" >&2; exit 1; }

before=$(git -C "$REPO" rev-parse HEAD 2>/dev/null || echo none)
touch "$RUN_DIR/.started"; sleep 1   # reference time for the report-file check

timeout --kill-after=30 "$MAX_SECONDS" \
  "$AGENT" -p "$(cat "$PROMPT_FILE")" \
    --bare --output-format json \
    --max-budget-usd 0.40 --max-turns 12 \
    --permission-mode dontAsk --allowedTools "Read,Edit,Bash(git add *),Bash(git commit *)" \
  >"$out" 2>"$err" </dev/null
rc=$?

[ "$rc" -eq 0 ]    || fail "agent exit code $rc (124 = our timeout, 137 = killed, 143 = SIGTERM)"
[ -s "$out" ]      || fail "exit 0 but stdout is empty"
jq -e . "$out" >/dev/null 2>&1 || fail "exit 0 but stdout is not JSON"

is_error=$(jq -r '.is_error' "$out")
subtype=$(jq -r '.subtype' "$out")
denials=$(jq '.permission_denials | length' "$out")
[ "$is_error" = "false" ]  || fail "is_error=$is_error subtype=$subtype result=$(jq -c '.result' "$out" | cut -c1-200)"
[ "$subtype" = "success" ] || fail "subtype=$subtype"
[ "$denials" -eq 0 ]       || fail "$denials permission denial(s): $(jq -c '[.permission_denials[].tool_name]' "$out")"

case "$EXPECT" in
  commit)
    after=$(git -C "$REPO" rev-parse HEAD 2>/dev/null || echo none)
    [ "$after" != "$before" ] || fail "agent reported success but made no new commit" ;;
  file:*)
    f=${EXPECT#file:}
    [ -s "$f" ] && [ "$f" -nt "$RUN_DIR/.started" ] || fail "agent reported success but $f is missing or old" ;;
esac

echo "run-agent: OK cost_usd=$(jq -r '.total_cost_usd' "$out") turns=$(jq -r '.num_turns' "$out")"
