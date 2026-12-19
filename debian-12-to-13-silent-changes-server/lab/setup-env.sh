#!/usr/bin/env bash
# Lab environment only (Ubuntu 24.04 cloud container as host).
# Builds throwaway Debian root filesystems with debootstrap, gives a safe
# chroot helper for apt work (with network), and a podman helper that boots a
# rootfs with systemd as PID 1 for runtime checks. Nothing article-specific.
set -euo pipefail

apt-get install -y debootstrap podman debian-archive-keyring >/dev/null

LABROOT=${LABROOT:-/var/lib/lab-deb}
mkdir -p "$LABROOT"

# labstrap <suite> <name> [extra --include list]
cat > /usr/local/bin/labstrap <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
suite=$1; name=$2; inc=${3:-}
dir=${LABROOT:-/var/lib/lab-deb}/$name
debootstrap --variant=minbase --keyring=/usr/share/keyrings/debian-archive-keyring.gpg \
  ${inc:+--include=$inc} "$suite" "$dir" http://deb.debian.org/debian
# Never start services inside the chroot
printf '#!/bin/sh\nexit 101\n' > "$dir/usr/sbin/policy-rc.d"; chmod +x "$dir/usr/sbin/policy-rc.d"
echo "$dir"
EOF

# labchroot <dir> <cmd...> : bind-mounts proc/sys/dev, runs cmd, always unmounts.
cat > /usr/local/bin/labchroot <<'EOF'
#!/usr/bin/env bash
set -uo pipefail
dir=$(realpath "$1"); shift
case "$dir" in /|/dev*|/proc*|/sys*|"") echo "refusing $dir"; exit 2;; esac
cleanup() { umount -R "$dir/proc" "$dir/sys" "$dir/dev" 2>/dev/null; findmnt -rn -o TARGET | grep -F "$dir/" && echo "WARN: mounts left under $dir"; }
trap cleanup EXIT
mount -t proc proc "$dir/proc"
mount --rbind /sys "$dir/sys"; mount --make-rslave "$dir/sys"
mount --rbind /dev "$dir/dev"; mount --make-rslave "$dir/dev"
cp -L /etc/resolv.conf "$dir/etc/resolv.conf" 2>/dev/null || true
chroot "$dir" /usr/bin/env -i HOME=/root TERM=dumb LANG=C.UTF-8 \
  PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin \
  DEBIAN_FRONTEND=noninteractive "$@"
EOF

# labboot <dir> <container-name> : boot rootfs with systemd as PID 1 (no network).
# Same as scripts/labboot.sh: /tmp bind-mounted from the rootfs (so podman's own
# /tmp tmpfs does not mask the distro), /proc/sys writable but systemd-sysctl
# limited to net.* keys (network-namespaced) so the host kernel is never written.
# LABCAPS="--cap-add SYS_ADMIN" lets systemd mount units (e.g. tmp.mount) inside.
cat > /usr/local/bin/labboot <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
dir=$(realpath "$1"); name=$2
rm -f "$dir/usr/sbin/policy-rc.d"   # let services start under the real init
mkdir -p "$dir/etc/systemd/system/systemd-sysctl.service.d"
printf '[Service]\nExecStart=\nExecStart=/usr/lib/systemd/systemd-sysctl --prefix=net.\n' \
  > "$dir/etc/systemd/system/systemd-sysctl.service.d/zz-lab-net-only.conf"
podman run -d --name "$name" ${LABCAPS:-} --systemd=always --network none --security-opt unmask=/proc/sys \
  --mount type=bind,src="$dir/tmp",dst=/tmp --rootfs "$dir" /sbin/init
sleep 10; podman exec "$name" systemctl is-system-running || true
EOF
# Note: a user-namespaced variant (--uidmap ... --rootfs DIR:idmap) exited 255 on this
# host and left an idmapped mount on DIR; if tried, check `findmnt` and `umount -R DIR`.

# labclean <dir> : remove a rootfs only after checking nothing is mounted below it.
cat > /usr/local/bin/labclean <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
dir=$(realpath "$1")
case "$dir" in /var/lib/lab-deb/?*) ;; *) echo "refusing $dir"; exit 2;; esac
if findmnt -rn -o TARGET | grep -F "$dir"; then echo "mounted, not removing"; exit 1; fi
rm -rf --one-file-system "$dir"
EOF
chmod +x /usr/local/bin/labstrap /usr/local/bin/labchroot /usr/local/bin/labboot /usr/local/bin/labclean
echo "helpers: labstrap labchroot labboot labclean (LABROOT=$LABROOT)"
