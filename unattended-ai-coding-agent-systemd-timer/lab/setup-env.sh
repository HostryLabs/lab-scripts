#!/usr/bin/env bash
# Lab environment only: installs the two CLIs into a throwaway prefix and
# defines a clean, credential-free, network-less way to run them.
# Does NOT log in, does NOT set any API key.
set -euo pipefail

PREFIX=${PREFIX:-/opt/lab-cli}
mkdir -p "$PREFIX" /tmp/lab-markers /tmp/labhome
npm install --prefix "$PREFIX" @anthropic-ai/claude-code@latest @openai/codex@latest

# Tools used by the lab (Ubuntu 24.04): jq, flock (util-linux), coreutils timeout,
# systemd-analyze (package systemd), debootstrap + podman for the PID-1 systemd probe.
apt-get install -y jq util-linux coreutils systemd debootstrap podman >/dev/null

cat > /usr/local/bin/labrun <<'EOF'
#!/usr/bin/env bash
# usage: labrun <label> <cmd...>
# Runs <cmd> with an empty environment (no ANTHROPIC_*/OPENAI_*/CLAUDE_* vars),
# a fresh HOME per label, and no network (unshare -n). Records rc, stdout,
# stderr and wall time under $RAW (default ./raw).
label=$1; shift
RAW=${RAW:-./raw}; mkdir -p "$RAW"
H=/tmp/labhome/$label; rm -rf "$H"; mkdir -p "$H"
NET=${NET:-unshare -n}   # NET= (empty) keeps the network
run() { $NET env -i HOME="$H" PATH=/opt/lab-cli/node_modules/.bin:/usr/local/bin:/usr/bin:/bin \
  LANG=C.UTF-8 TERM=dumb ${LABENV:-} "$@" >"$RAW/$label.stdout" 2>"$RAW/$label.stderr"; }
start=$(date +%s.%N)
case ${STDIN:-null} in
  null)   run "$@" </dev/null ;;
  closed) run "$@" <&- ;;
  *)      run "$@" <"$STDIN" ;;
esac
rc=$?
end=$(date +%s.%N)
printf '%s rc=%s time=%.2fs stdout=%sB stderr=%sB\n' "$label" "$rc" "$(echo "$end-$start"|bc)" \
  "$(stat -c%s "$RAW/$label.stdout")" "$(stat -c%s "$RAW/$label.stderr")" | tee -a "$RAW/_summary.txt"
EOF
chmod +x /usr/local/bin/labrun
"$PREFIX/node_modules/.bin/claude" --version
"$PREFIX/node_modules/.bin/codex" --version

# Optional: a throwaway systemd-as-PID-1 stand (Ubuntu noble rootfs in podman), used in log step 10.
if [ "${WITH_SYSTEMD_STAND:-0}" = 1 ]; then
  debootstrap --variant=minbase --include=systemd,systemd-sysv,dbus,util-linux,jq,procps \
    noble /var/lib/lab-noble http://archive.ubuntu.com/ubuntu
  # --rootfs is a boolean flag: the rootfs path goes where the image name would be
  podman run -d --name labsysd --systemd=always --network none \
    -v /opt/lab-cli:/opt/lab-cli:ro --rootfs /var/lib/lab-noble /sbin/init
  sleep 8; podman exec labsysd systemctl is-system-running
  podman exec labsysd useradd --system --home-dir /nonexistent --shell /usr/sbin/nologin agentjob
fi
