#!/bin/bash
# Environment-only setup for the config-test-before-reload lab.
# Builds two rootfs (Debian 13 "trixie" and AlmaLinux 9) with systemd, nginx,
# openssh-server, sudo and postfix, ready to boot with:
#   podman run -d --systemd=always --rootfs /var/lib/lab-cfg/<name> /sbin/init
# Needs: debootstrap, dnf, podman; network to deb.debian.org and repo.almalinux.org.
set -euo pipefail
BASE=${BASE:-/var/lib/lab-cfg}
mkdir -p "$BASE"

PKGS_DEB="systemd-sysv,dbus,nginx,openssh-server,sudo,postfix,curl,procps,iproute2,openssl,python3"
if [ ! -x "$BASE/trixie/usr/sbin/nginx" ]; then
  DEBIAN_FRONTEND=noninteractive debootstrap --variant=minbase --include="$PKGS_DEB" \
    trixie "$BASE/trixie" http://deb.debian.org/debian > "$BASE/trixie.debootstrap.log" 2>&1
fi

if [ ! -x "$BASE/alma9/usr/sbin/nginx" ]; then
  mkdir -p "$BASE/repos.d"; cat > "$BASE/repos.d/alma9.repo" <<'EOF'
[baseos]
name=AlmaLinux 9 BaseOS
baseurl=https://repo.almalinux.org/almalinux/9/BaseOS/x86_64/os/
gpgcheck=1
gpgkey=https://repo.almalinux.org/almalinux/RPM-GPG-KEY-AlmaLinux-9
[appstream]
name=AlmaLinux 9 AppStream
baseurl=https://repo.almalinux.org/almalinux/9/AppStream/x86_64/os/
gpgcheck=1
gpgkey=https://repo.almalinux.org/almalinux/RPM-GPG-KEY-AlmaLinux-9
EOF
  # host python3 points to 3.13 but dnf bindings are built for 3.12 here
  ${DNF:-python3.12 /usr/bin/dnf} -y --installroot="$BASE/alma9" --releasever=9 --setopt=reposdir="$BASE/repos.d" \
    --setopt=install_weak_deps=False \
    install almalinux-release systemd nginx openssh-server openssh-clients sudo postfix curl-minimal procps-ng \
    iproute openssl python3 passwd > "$BASE/alma9.dnf.log" 2>&1
fi

# Container hygiene for both: resolvable hostname, no getty, test user.
for r in trixie alma9; do
  R="$BASE/$r"
  echo lab-$r > "$R/etc/hostname"
  chroot "$R" systemctl mask getty@tty1.service serial-getty@ttyS0.service \
    console-getty.service systemd-logind.service >/dev/null 2>&1 || true
  chroot "$R" id deploy >/dev/null 2>&1 || chroot "$R" useradd -m -s /bin/bash deploy
done
# The lab host has IPv6 disabled: drop the packaged [::]:80 listeners.
sed -i '/listen *\[::\]:80/d' "$BASE/trixie/etc/nginx/sites-available/default" "$BASE/alma9/etc/nginx/nginx.conf"
echo done
