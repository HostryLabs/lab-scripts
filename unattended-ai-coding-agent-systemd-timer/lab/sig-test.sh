#!/usr/bin/env bash
# Signal and timeout behaviour of `claude -p` against an API endpoint that never answers.
# Runs inside its own network namespace: loopback only, a local listener on 127.0.0.1:8099
# that accepts connections and never replies. The key is a fake placeholder, nothing leaves the box.
# usage: unshare -n bash sig-test.sh <rawdir>
set -u
RAW=$1
ip link set lo up
python3 -c '
import socket,time
s=socket.socket(); s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
s.bind(("127.0.0.1",8099)); s.listen(50); c=[]
while True:
    a,_=s.accept(); c.append(a)
' &
LP=$!
sleep 1
CL() { env -i HOME=/tmp/labhome/sig PATH=/opt/lab-cli/node_modules/.bin:/usr/bin:/bin LANG=C.UTF-8 \
  ANTHROPIC_API_KEY=lab-fake-key-not-real ANTHROPIC_BASE_URL=http://127.0.0.1:8099 "$@"; }
rec() { # label rc start
  printf '%s rc=%s time=%.2fs\n' "$1" "$2" "$(echo "$(date +%s.%N)-$3"|bc)" | tee -a "$RAW/_summary.txt"; }
mkdir -p /tmp/labhome/sig

# 1) plain SIGTERM after 6 s
s=$(date +%s.%N); CL claude -p "say hi" --output-format json >"$RAW/s01-sigterm.stdout" 2>"$RAW/s01-sigterm.stderr" </dev/null &
P=$!; sleep 6; kill -TERM $P; wait $P; rec s01-sigterm $? $s
# 2) SIGINT after 6 s
s=$(date +%s.%N); CL claude -p "say hi" --output-format json >"$RAW/s02-sigint.stdout" 2>"$RAW/s02-sigint.stderr" </dev/null &
P=$!; sleep 6; kill -INT $P; wait $P; rec s02-sigint $? $s
# 3) coreutils timeout (SIGTERM, reports 124)
s=$(date +%s.%N); timeout 8 env -i HOME=/tmp/labhome/sig PATH=/opt/lab-cli/node_modules/.bin:/usr/bin:/bin ANTHROPIC_API_KEY=lab-fake-key-not-real ANTHROPIC_BASE_URL=http://127.0.0.1:8099 claude -p "say hi" >"$RAW/s03-timeout.stdout" 2>"$RAW/s03-timeout.stderr" </dev/null; rec s03-timeout $? $s
# 4) timeout -s KILL (reports 137)
s=$(date +%s.%N); timeout -s KILL 8 env -i HOME=/tmp/labhome/sig PATH=/opt/lab-cli/node_modules/.bin:/usr/bin:/bin ANTHROPIC_API_KEY=lab-fake-key-not-real ANTHROPIC_BASE_URL=http://127.0.0.1:8099 claude -p "say hi" >"$RAW/s04-timeout-kill.stdout" 2>"$RAW/s04-timeout-kill.stderr" </dev/null; rec s04-timeout-kill $? $s
# 5) timeout --preserve-status (passes the child's own status)
s=$(date +%s.%N); timeout --preserve-status 8 env -i HOME=/tmp/labhome/sig PATH=/opt/lab-cli/node_modules/.bin:/usr/bin:/bin ANTHROPIC_API_KEY=lab-fake-key-not-real ANTHROPIC_BASE_URL=http://127.0.0.1:8099 claude -p "say hi" >"$RAW/s05-timeout-preserve.stdout" 2>"$RAW/s05-timeout-preserve.stderr" </dev/null; rec s05-timeout-preserve $? $s
# 6) how long does it wait on a silent API with no outer timeout? cap at 240 s
s=$(date +%s.%N); timeout 240 env -i HOME=/tmp/labhome/sig PATH=/opt/lab-cli/node_modules/.bin:/usr/bin:/bin ANTHROPIC_API_KEY=lab-fake-key-not-real ANTHROPIC_BASE_URL=http://127.0.0.1:8099 claude -p "say hi" --output-format json >"$RAW/s06-silent-api.stdout" 2>"$RAW/s06-silent-api.stderr" </dev/null; rec s06-silent-api-cap240 $? $s
# 7) connection refused (nothing listening on 8098), cap at 240 s
s=$(date +%s.%N); timeout 240 env -i HOME=/tmp/labhome/sig PATH=/opt/lab-cli/node_modules/.bin:/usr/bin:/bin ANTHROPIC_API_KEY=lab-fake-key-not-real ANTHROPIC_BASE_URL=http://127.0.0.1:8098 claude -p "say hi" --output-format json >"$RAW/s07-refused.stdout" 2>"$RAW/s07-refused.stderr" </dev/null; rec s07-refused-cap240 $? $s
kill $LP
