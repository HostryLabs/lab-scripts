#!/bin/sh
# nft-safe-apply.sh - load a new nftables ruleset with an automatic rollback.
# Usage: sudo sh nft-safe-apply.sh /path/to/new-ruleset.nft [seconds]
# The current ruleset is saved, the new one is checked with "nft -c" and
# loaded, and a systemd timer restores the saved ruleset after N seconds
# (default 120) unless you confirm with:
#   sudo systemctl stop nft-rollback.timer
# Keep your current SSH session open and test from a NEW session first.
set -eu

new=${1:-}
secs=${2:-120}
unit=nft-rollback
backup=/root/nft-before-$(date +%Y%m%d-%H%M%S).nft

if [ "$(id -u)" -ne 0 ]; then
	echo "run as root (sudo)" >&2
	exit 1
fi
if [ -z "$new" ] || [ ! -f "$new" ]; then
	echo "usage: $0 /path/to/new-ruleset.nft [seconds]" >&2
	exit 1
fi
case $secs in
	'' | *[!0-9]*) echo "seconds must be a number" >&2; exit 1 ;;
esac
if systemctl is-active --quiet "$unit.timer"; then
	echo "$unit.timer is already pending; stop it first" >&2
	exit 1
fi

# 1. syntax and kernel check of the new file (nothing is loaded yet)
nft -c -f "$new"

# 2. save the running ruleset as a file that replaces everything on load
{
	echo "flush ruleset"
	nft list ruleset
} > "$backup"
chmod 600 "$backup"
nft -c -f "$backup"

# 3. arm the rollback before touching the firewall
#    (AccuracySec=1s: the systemd default of 1 min can delay the timer)
systemd-run --quiet --unit="$unit" --on-active="$secs" \
	--timer-property=AccuracySec=1s /usr/sbin/nft -f "$backup"

# 4. load the new ruleset (nft -f is atomic: all or nothing)
nft -f "$new"

echo "new ruleset loaded; rollback to $backup in $secs s"
echo "if a NEW ssh session works, keep it: systemctl stop $unit.timer"
