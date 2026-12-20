#!/usr/bin/env bash
# lynis-audit-keep.sh - run a Lynis audit and keep a dated copy of the report and log.
# Lynis overwrites /var/log/lynis.log and /var/log/lynis-report.dat on every run;
# this keeps the history so you can compare the hardening index over time.
# Usage: sudo lynis-audit-keep.sh            (settings via environment, see below)
#   LYNIS=/usr/local/lynis/lynis  path to lynis (default: lynis in PATH, then /usr/local/lynis/lynis)
#   ARCHIVE=/var/log/lynis-archive  where dated copies go (must not be a symlink)
#   KEEP_DAYS=90                  delete copies older than this
set -euo pipefail
umask 077

ARCHIVE=${ARCHIVE:-/var/log/lynis-archive}
KEEP_DAYS=${KEEP_DAYS:-90}
LYNIS=${LYNIS:-}
REPORT=/var/log/lynis-report.dat
LOG=/var/log/lynis.log
PIDFILE=/run/lynis.pid

die() { echo "lynis-audit-keep: $*" >&2; exit 2; }

[ "$(id -u)" -eq 0 ] || die "run as root (sudo), Lynis skips many tests otherwise"
case $KEEP_DAYS in ''|*[!0-9]*) die "KEEP_DAYS must be a number" ;; esac

if [ -z "$LYNIS" ]; then
    if command -v lynis >/dev/null 2>&1; then
        LYNIS=$(command -v lynis)
    elif [ -x /usr/local/lynis/lynis ]; then
        LYNIS=/usr/local/lynis/lynis
    else
        die "lynis not found; set LYNIS=/path/to/lynis"
    fi
fi
[ -x "$LYNIS" ] || die "not executable: $LYNIS"

if [ -L "$ARCHIVE" ]; then die "$ARCHIVE is a symlink, refusing to write through it"; fi
mkdir -p "$ARCHIVE"
chmod 0700 "$ARCHIVE"

# A PID file left by a killed run makes 'lynis --cronjob' quit with exit code 1.
if [ -f "$PIDFILE" ]; then
    pid=$(cat "$PIDFILE" 2>/dev/null || true)
    if [ -n "$pid" ] && grep -qs lynis "/proc/$pid/cmdline"; then
        die "another Lynis run is active (PID $pid)"
    fi
    echo "lynis-audit-keep: removing stale $PIDFILE (PID ${pid:-none} is not a running Lynis)"
    rm -f "$PIDFILE"
fi

prev=$(find "$ARCHIVE" -maxdepth 1 -name 'lynis-report-*.dat' -type f | sort | tail -n 1)

stamp=$(date +%Y-%m-%d-%H%M%S)
out="$ARCHIVE/lynis-$stamp.out"

# Run from the program's own directory so a standalone copy finds its files.
# Screen output (findings list, apt/lsmod errors) goes to a file next to the copies.
start=$(date +%s)
rc=0
( cd "$(dirname "$(readlink -f "$LYNIS")")" && "$LYNIS" audit system --cronjob ) >"$out" 2>&1 || rc=$?
if [ "$rc" -ne 0 ]; then
    echo "lynis-audit-keep: lynis exit code $rc, last lines of $out:" >&2
    tail -n 5 "$out" >&2
fi
# keep copies only if this run wrote the report (a run that quits early leaves the old one)
if [ ! -f "$REPORT" ] || [ "$(stat -c %Y "$REPORT")" -lt "$start" ]; then
    die "this run wrote no report"
fi

cp -p "$REPORT" "$ARCHIVE/lynis-report-$stamp.dat"
cp -p "$LOG" "$ARCHIVE/lynis-$stamp.log"

index=$(sed -n 's/^hardening_index=//p' "$REPORT")
warnings=$(grep -c '^warning\[\]=' "$REPORT" || true)
if [ -n "$prev" ]; then
    previous=$(sed -n 's/^hardening_index=//p' "$prev")
    echo "hardening_index=$index (previous $previous from $(basename "$prev")) warnings=$warnings report=$ARCHIVE/lynis-report-$stamp.dat"
else
    echo "hardening_index=$index warnings=$warnings report=$ARCHIVE/lynis-report-$stamp.dat"
fi

find "$ARCHIVE" -maxdepth 1 -type f -name 'lynis-*' -mtime +"$KEEP_DAYS" -delete
exit "$rc"
