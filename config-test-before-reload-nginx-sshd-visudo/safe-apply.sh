#!/bin/bash
# safe-apply.sh SERVICE TARGET NEWFILE HEALTH-COMMAND...
# Back up TARGET, install NEWFILE, validate, reload, check the reload took and
# the service is healthy; on any failure restore the backup and reload again.
# Example:
#   safe-apply.sh nginx /etc/nginx/conf.d/app.conf ./app.conf curl -fsS -m 3 http://127.0.0.1/health
set -u
[ $# -ge 4 ] || { echo "usage: $0 SERVICE TARGET NEWFILE HEALTH-COMMAND..." >&2; exit 64; }
svc=$1 target=$(readlink -f -- "$2") new=$3; shift 3
[ -f "$target" ] && [ -r "$new" ] || { echo "TARGET and NEWFILE must be existing files" >&2; exit 66; }
case $svc in
  nginx)    check="nginx -t -q" ;;
  ssh|sshd) check="sshd -t" ;;
  postfix)  check="postfix check" ;;
  *) echo "unknown service $svc" >&2; exit 64 ;;
esac
bak=$(mktemp "/root/$(basename "$target").XXXX.bak")
cp -a "$target" "$bak" || exit 65

workers() { [ "$svc" = nginx ] && pgrep -P "$(cat /run/nginx.pid 2>/dev/null)" | sort | tr '\n' ' '; }
rollback() {
  echo "ROLLBACK: $1" >&2
  cp -a "$bak" "$target" || { echo "RESTORE FAILED: could not copy $bak back to $target; restore it by hand" >&2; exit 7; }
  timeout 30 systemctl reload "$svc" 2>/dev/null || timeout 30 systemctl restart "$svc"
  sleep 2
  systemctl is-active --quiet "$svc" && echo "restored, $svc active" >&2 || echo "WARNING: $svc is NOT active after rollback" >&2
  exit "$2"
}

before=$(workers)
cp "$new" "$target" || rollback "could not copy $new" 2   # cp keeps the target's owner and mode
timeout 30 $check        || rollback "validator rejected the file" 2
timeout 30 systemctl reload "$svc" || rollback "reload failed" 3
sleep 2
systemctl is-active --quiet "$svc" || rollback "$svc is not running after reload" 4
if [ "$svc" = nginx ] && [ "$(workers)" = "$before" ]; then
  rollback "reload returned 0 but nginx kept the old workers (see error.log)" 5
fi
timeout 10 "$@" >/dev/null 2>&1 || rollback "health check failed: $*" 6
echo "applied: $target (backup $bak)"
