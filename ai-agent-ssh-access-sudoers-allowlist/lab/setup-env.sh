#!/usr/bin/env bash
# Lab environment only (no tests): builds three throwaway rootfs stands and boots
# each in podman with no network: systemd as PID 1 where it starts (24.04, Debian 13);
# on a cgroup v1 host Ubuntu 26.04 falls back to sleep as PID 1 + rsyslogd + sshd.
#   sl-noble    Ubuntu 24.04 (sudo 1.9.x)
#   sl-resolute Ubuntu 26.04 (sudo-rs is the default sudo)
#   sl-trixie   Debian 13   (sudo; sudo-rs 0.2.5 optional)
# Creates an unprivileged user "aiops" with an ed25519 key and sshd on loopback.
# Usage: setup-env.sh [build|boot|all]   (default all). Run as root on a scratch host.
set -euo pipefail
BASE=${BASE:-/var/lib/sudolab}
UBU=http://archive.ubuntu.com/ubuntu
DEB=http://deb.debian.org/debian
PKGS=systemd,systemd-sysv,dbus,sudo,openssh-server,openssh-client,vim,nano,less,tar,findutils,procps,util-linux,rsyslog,bsdutils,git,ca-certificates
mkdir -p "$BASE"

build() { # suite dir mirror [extra]
  local suite=$1 dir=$2 mirror=$3 extra=${4:-}
  [ -x "$dir/sbin/init" ] && return 0
  local comp=main
  [[ $mirror == "$UBU" ]] && comp=main,universe
  debootstrap --variant=minbase --components="$comp" --include="$PKGS$extra" "$suite" "$dir" "$mirror"
}

prep() { # dir
  local dir=$1
  rm -f "$dir/usr/sbin/policy-rc.d"
  mkdir -p "$dir/etc/systemd/system/systemd-sysctl.service.d"
  printf '[Service]\nExecStart=\nExecStart=/usr/lib/systemd/systemd-sysctl --prefix=net.\n' \
    > "$dir/etc/systemd/system/systemd-sysctl.service.d/zz-lab-net-only.conf"
  chroot "$dir" bash -c 'id aiops >/dev/null 2>&1 || useradd -m -s /bin/bash aiops'
  chroot "$dir" bash -c 'echo "aiops:$(head -c12 /dev/urandom | base64)" | chpasswd'
  # harmless demo services (names are lab examples)
  for s in shopweb shop-api shop-worker; do
    printf '[Unit]\nDescription=lab demo %s\n[Service]\nExecStart=/bin/sleep infinity\n[Install]\nWantedBy=multi-user.target\n' "$s" \
      > "$dir/etc/systemd/system/$s.service"
    chroot "$dir" systemctl enable "$s.service" >/dev/null 2>&1 || true
  done
  mkdir -p "$dir/var/log/shopweb"; echo "lab log line" > "$dir/var/log/shopweb/access.log"
  # ssh key for aiops (client side kept in /root/labkeys of the stand)
  mkdir -p "$dir/root/labkeys" "$dir/home/aiops/.ssh"
  [ -f "$dir/root/labkeys/aiops_ed25519" ] || chroot "$dir" ssh-keygen -q -t ed25519 -N '' -C aiops-lab -f /root/labkeys/aiops_ed25519
  cp "$dir/root/labkeys/aiops_ed25519.pub" "$dir/home/aiops/.ssh/authorized_keys"
  chroot "$dir" chown -R aiops:aiops /home/aiops/.ssh; chmod 700 "$dir/home/aiops/.ssh"
  printf 'ListenAddress 127.0.0.1\nPasswordAuthentication no\nLogLevel VERBOSE\nExposeAuthInfo yes\n' > "$dir/etc/ssh/sshd_config.d/lab.conf"
  # second user with full sudo in its own drop-in (to see whether a broken aiops file locks an admin out)
  chroot "$dir" bash -c 'id labadmin >/dev/null 2>&1 || useradd -m -s /bin/bash labadmin'
  echo 'labadmin ALL=(ALL) NOPASSWD: ALL' > "$dir/etc/sudoers.d/10-labadmin"; chmod 440 "$dir/etc/sudoers.d/10-labadmin"
}

upgrade() { # dir suite mirror  -> add -updates/-security and upgrade (needs host network)
  local dir=$1 suite=$2 mirror=$3
  if [[ $mirror == "$UBU" ]]; then
    printf 'deb %s %s main universe\ndeb %s %s-updates main universe\ndeb http://security.ubuntu.com/ubuntu %s-security main universe\n' \
      "$mirror" "$suite" "$mirror" "$suite" "$suite" > "$dir/etc/apt/sources.list"
  else
    printf 'deb %s %s main\ndeb %s %s-updates main\ndeb http://security.debian.org/debian-security %s-security main\n' \
      "$mirror" "$suite" "$mirror" "$suite" "$suite" > "$dir/etc/apt/sources.list"
  fi
  cp /etc/resolv.conf "$dir/etc/resolv.conf"
  # on 26.04 the systemd postinst fails inside a chroot; finished later with dpkg --configure -a inside the stand
  chroot "$dir" bash -c 'export DEBIAN_FRONTEND=noninteractive; apt-get update -qq && apt-get -y -qq -o Dpkg::Options::=--force-confold upgrade' || true
}

boot() { # dir name
  local dir=$1 name=$2
  podman rm -f "$name" >/dev/null 2>&1 || true
  podman run -d --name "$name" --systemd=always --network none --hostname "$name" \
    --rootfs "$dir" /sbin/init
  sleep 8
  if [ "$(podman inspect -f '{{.State.Running}}' "$name" 2>/dev/null)" != true ]; then
    # systemd 259 (Ubuntu 26.04) exits at once on a cgroup v1 host: run without systemd
    echo "$name: systemd did not stay up; fallback to sleep as PID 1 + rsyslogd + sshd" >&2
    podman rm -f "$name" >/dev/null 2>&1 || true
    podman run -d --name "$name" --network none --hostname "$name" --rootfs "$dir" /bin/sleep infinity
    podman exec "$name" bash -c 'DEBIAN_FRONTEND=noninteractive dpkg --configure -a >/dev/null 2>&1; mkdir -p /run/sshd; rsyslogd 2>/dev/null; /usr/sbin/sshd'
  else
    podman exec "$name" systemctl is-system-running || true
    podman exec "$name" mkdir -p /run/sshd
  fi
}

mode=${1:-all}
if [[ $mode == build || $mode == all ]]; then
  build noble    "$BASE/noble"    "$UBU" &
  build resolute "$BASE/resolute" "$UBU" ",sudo-rs" &
  build trixie   "$BASE/trixie"   "$DEB" &
  wait
  upgrade "$BASE/noble" noble "$UBU"; upgrade "$BASE/resolute" resolute "$UBU"; upgrade "$BASE/trixie" trixie "$DEB"
  for d in noble resolute trixie; do prep "$BASE/$d"; done
  # optional: Debian 13 sudo-rs 0.2.5 next to sudo.ws (/usr/bin/sudo-rs)
  [ "${WITH_TRIXIE_SUDO_RS:-1}" = 1 ] && chroot "$BASE/trixie" bash -c 'DEBIAN_FRONTEND=noninteractive apt-get install -y -qq sudo-rs' || true
fi
if [[ $mode == boot || $mode == all ]]; then
  boot "$BASE/noble" sl-noble; boot "$BASE/resolute" sl-resolute; boot "$BASE/trixie" sl-trixie
fi
# Teardown: podman rm -f sl-noble sl-resolute sl-trixie; findmnt -R "$BASE";
#           umount -R as needed; rm -rf --one-file-system "$BASE"
