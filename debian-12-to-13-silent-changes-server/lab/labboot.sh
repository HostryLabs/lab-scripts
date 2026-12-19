#!/usr/bin/env bash
# labboot <dir> <name>: boot rootfs with systemd as PID 1 (no network).
# /tmp is bind-mounted from the rootfs so podman's own /tmp tmpfs does not hide
# what the distro's tmp.mount does. /proc/sys is writable, but a drop-in limits
# systemd-sysctl to net.* keys (network-namespaced) so global host keys are never written.
set -euo pipefail
dir=$(realpath "$1"); name=$2
rm -f "$dir/usr/sbin/policy-rc.d"
mkdir -p "$dir/etc/systemd/system/systemd-sysctl.service.d"
cat > "$dir/etc/systemd/system/systemd-sysctl.service.d/zz-lab-net-only.conf" <<'EOT'
[Service]
ExecStart=
ExecStart=/usr/lib/systemd/systemd-sysctl --prefix=net.
EOT
podman run -d --name "$name" ${LABCAPS:-} --systemd=always --network none --security-opt unmask=/proc/sys \
  --mount type=bind,src="$dir/tmp",dst=/tmp --rootfs "$dir" /sbin/init
sleep 10; podman exec "$name" systemctl is-system-running || true
