#!/usr/bin/env bash
# Direct-signal tests: the signal goes to the claude process itself (exec, no wrapper shell).
# Own network namespace, local listener that accepts and never answers, fake placeholder key.
# usage: unshare -n bash sig-test2.sh <rawdir>
set -u
RAW=$1
ip link set lo up
python3 -c '
import socket
s=socket.socket(); s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
s.bind(("127.0.0.1",8099)); s.listen(50); c=[]
while True:
    a,_=s.accept(); c.append(a)
' &
LP=$!; sleep 1; mkdir -p /tmp/labhome/sig2
one() { # label signal format
  local s; s=$(date +%s.%N)
  ( exec env -i HOME=/tmp/labhome/sig2 PATH=/opt/lab-cli/node_modules/.bin:/usr/bin:/bin LANG=C.UTF-8 \
      ANTHROPIC_API_KEY=lab-fake-key-not-real ANTHROPIC_BASE_URL=http://127.0.0.1:8099 \
      claude -p "say hi" --output-format "$3" >"$RAW/$1.stdout" 2>"$RAW/$1.stderr" </dev/null ) &
  local P=$!; sleep 6
  echo "$1: pid $P is $(cat /proc/$P/comm), sending SIG$2" >> "$RAW/_signal-targets.txt"
  kill -"$2" $P; wait $P; local rc=$?
  printf '%s rc=%s time=%.2fs\n' "$1" "$rc" "$(echo "$(date +%s.%N)-$s"|bc)" | tee -a "$RAW/_summary.txt"
}
one t01-direct-sigterm-json TERM json
one t02-direct-sigint-json INT json
one t03-direct-sigint-text INT text
one t04-direct-sighup-json HUP json
one t05-direct-sigterm-text TERM text
kill $LP
