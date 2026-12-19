#!/usr/bin/env bash
# Lab environment for EL9/EL10 ISA-level checks (environment only, nothing from the article).
# Host: Ubuntu 24.04 container (x86-64-v4 CPU). Installs dnf/rpm (rootfs via --installroot),
# binutils (readelf) and qemu-user (CPU-model emulation = qemu TCG, not KVM).
# Network needed: archive.ubuntu.com, mirror.stream.centos.org, repo.almalinux.org, dl.rockylinux.org
# Usage: sudo bash setup-env.sh            (installs tools and builds all 7 rootfs under /var/lib/lab-el)
#        sudo bash setup-env.sh tools      (tools only)
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive
apt-get update -qq
apt-get install -y -qq dnf rpm binutils qemu-user file cpio >/dev/null
qemu-x86_64 --version | head -1
# Ubuntu's dnf is built for python3.12; in this container /usr/bin/python3 points to 3.13,
# so plain `dnf` dies with "ImportError: cannot import name '_error'". Call it explicitly:
DNF="python3.12 /usr/bin/dnf"
$DNF --version | head -1
rpm --version
[ "${1:-}" = tools ] && exit 0

ROOT=/var/lib/lab-el
mkdir -p "$ROOT"
cd /tmp

# build_rootfs NAME RELEASEVER BASEURL...  (explicit baseurls, no metalink hosts)
build_rootfs() {
  local name=$1 relver=$2; shift 2
  local dir=$ROOT/$name args=() i=0
  mkdir -p "$dir"
  for u in "$@"; do i=$((i+1)); args+=(--repofrompath="r$i,$u" --repo="r$i"); done
  # --nogpgcheck: lab shortcut (packages come over HTTPS from the vendor hosts).
  $DNF -y -q --installroot="$dir" --releasever="$relver" --nogpgcheck \
      --setopt=install_weak_deps=False --setopt=reposdir=/dev/null --forcearch=x86_64 \
      "${args[@]}" install bash coreutils glibc python3 dnf
  # Debian/Ubuntu rpm keeps its db in ~/.rpmdb; move it to the distro's own dbpath
  local db; db=$(chroot "$dir" rpm --eval '%_dbpath')
  rm -f "$dir$db"/rpmdb.sqlite*; cp -a "$dir/root/.rpmdb/." "$dir$db/"
  rm -rf --one-file-system "$dir/root/.rpmdb"
  chroot "$dir" rpm --rebuilddb
  echo "$name: $(cat "$dir/etc/redhat-release"), $(chroot "$dir" rpm -q glibc)"
}

S9=https://mirror.stream.centos.org/9-stream; S10=https://mirror.stream.centos.org/10-stream
A=https://repo.almalinux.org/almalinux; K=https://dl.rockylinux.org/pub/rocky
build_rootfs stream9  9  $S9/BaseOS/x86_64/os/  $S9/AppStream/x86_64/os/
build_rootfs stream10 10 $S10/BaseOS/x86_64/os/ $S10/AppStream/x86_64/os/
build_rootfs alma9    9  $A/9/BaseOS/x86_64/os/  $A/9/AppStream/x86_64/os/
build_rootfs alma10   10 $A/10/BaseOS/x86_64/os/ $A/10/AppStream/x86_64/os/
build_rootfs rocky9   9  $K/9/BaseOS/x86_64/os/  $K/9/AppStream/x86_64/os/
build_rootfs rocky10  10 $K/10/BaseOS/x86_64/os/ $K/10/AppStream/x86_64/os/

# AlmaLinux 10 x86_64_v2: Ubuntu's dnf 4.14 rejects --forcearch=x86_64_v2, so use the
# alma10 rootfs's own dnf (EL10 rpm knows x86_64_v2) from a chroot.
C=$ROOT/alma10; T=$ROOT/alma10v2
mkdir -p "$T" "$C/target" "$C/tmp"
cp /etc/resolv.conf "$C/etc/resolv.conf"
[ -f ~/.ccr/ca-bundle.crt ] && cp ~/.ccr/ca-bundle.crt "$C/tmp/ca.crt" || cp /etc/ssl/certs/ca-certificates.crt "$C/tmp/ca.crt"
mount --bind "$T" "$C/target"; mount -t proc proc "$C/proc"; mount --rbind /dev "$C/dev"; mount --make-rslave "$C/dev"
chroot "$C" /usr/bin/env HTTPS_PROXY="${HTTPS_PROXY:-}" https_proxy="${https_proxy:-}" \
  dnf -y -q --installroot=/target --releasever=10 --forcearch=x86_64_v2 --nogpgcheck \
  --setopt=sslcacert=/tmp/ca.crt --setopt=install_weak_deps=False --setopt=reposdir=/dev/null \
  --repofrompath=b,$A/10/BaseOS/x86_64_v2/os/ --repofrompath=a,$A/10/AppStream/x86_64_v2/os/ \
  --repo=b --repo=a install bash coreutils glibc python3 dnf
umount -R "$C/target" "$C/proc" "$C/dev"; rmdir "$C/target"; rm -f "$C/tmp/ca.crt"
findmnt -R "$C" | tail -n +2 || true
echo "alma10v2: $(cat "$T/etc/redhat-release"), $(chroot "$T" rpm -q glibc)"

# Test harness: scripts/matrix.sh (bash + ld.so --help per rootfs per qemu -cpu model).
# Remove a rootfs later:
#   umount -R $ROOT/<name> 2>/dev/null; findmnt -R $ROOT/<name> || rm -rf --one-file-system $ROOT/<name>
