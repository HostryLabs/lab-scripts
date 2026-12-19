#!/bin/bash
# Environment only: builds minimal rootfs for the ansible-core distro matrix.
# Usage: setup-env.sh [all|deb|el|<name>]   names: jammy noble resolute bookworm trixie alma9 alma10
# Rootfs land in /var/lib/lab-ans/<name>. Needs debootstrap, dnf (host), root.
set -u
B=/var/lib/lab-ans; mkdir -p $B
DNF="python3.12 /usr/bin/dnf"   # host dnf needs python3.12 in this container
cacopy() { R=$B/$1; [ -f /root/.ccr/ca-bundle.crt ] && { mkdir -p $R/root/.ccr; cp /root/.ccr/ca-bundle.crt $R/root/.ccr/; }; }  # this container's egress proxy CA (pip/curl inside chroot)
deb() { # name suite mirror
  local n=$1 s=$2 m=$3 R=$B/$1
  [ -x $R/usr/bin/apt-get ] && { echo "$n exists"; return; }
  debootstrap --variant=minbase $s $R $m > $B/$n.debootstrap.log 2>&1 || { echo "$n FAILED"; tail -5 $B/$n.debootstrap.log; return 1; }
  case $n in
    jammy|noble|resolute)
      cat > $R/etc/apt/sources.list <<S
deb $m $s main universe
deb $m $s-updates main universe
deb http://security.ubuntu.com/ubuntu $s-security main universe
S
      rm -f $R/etc/apt/sources.list.d/ubuntu.sources ;;
    bookworm|trixie)
      cat > $R/etc/apt/sources.list <<S
deb $m $s main
deb $m $s-updates main
deb http://security.debian.org/debian-security $s-security main
S
      rm -f $R/etc/apt/sources.list.d/debian.sources ;;
  esac
  cp /etc/resolv.conf $R/etc/resolv.conf; cacopy $n
  chroot $R apt-get update -q >/dev/null && echo "$n ok"
}
el() { # name major
  local n=$1 v=$2 R=$B/$1 RD=$B/.repos-$1
  [ -x $R/usr/bin/dnf ] && { echo "$n exists"; return; }
  mkdir -p $RD $R
  cat > $RD/alma.repo <<S
[baseos]
name=BaseOS
baseurl=https://repo.almalinux.org/almalinux/$v/BaseOS/x86_64/os/
gpgcheck=1
gpgkey=https://repo.almalinux.org/almalinux/RPM-GPG-KEY-AlmaLinux-$v
[appstream]
name=AppStream
baseurl=https://repo.almalinux.org/almalinux/$v/AppStream/x86_64/os/
gpgcheck=1
gpgkey=https://repo.almalinux.org/almalinux/RPM-GPG-KEY-AlmaLinux-$v
S
  $DNF -y -q --installroot=$R --releasever=$v --setopt=reposdir=$RD --setopt=install_weak_deps=False \
     --setopt=tsflags=nodocs install almalinux-release dnf bash coreutils > $B/$n.dnf.log 2>&1 || { echo "$n FAILED"; tail -5 $B/$n.dnf.log; return 1; }
  # Ubuntu host rpm writes the rpmdb to <root>/root/.rpmdb: move it where EL rpm expects it
  if [ -f $R/root/.rpmdb/rpmdb.sqlite ]; then DBP=$(chroot $R rpm --eval %_dbpath); mkdir -p $R$DBP; cp -a $R/root/.rpmdb/rpmdb.sqlite* $R$DBP/; rm -rf $R/root/.rpmdb; fi  # EL9: /var/lib/rpm, EL10: /usr/lib/sysimage/rpm
  # mirrors.almalinux.org is not reachable from this lab: use repo.almalinux.org baseurls
  sed -i -E 's|^mirrorlist=|#mirrorlist=|; s|^# ?baseurl=https://repo.almalinux.org|baseurl=https://repo.almalinux.org|' $R/etc/yum.repos.d/*.repo
  chroot $R rpm --rebuilddb
  cp /etc/resolv.conf $R/etc/resolv.conf; cacopy $n
  echo "$n ok"
}
mnt() { R=$B/$1; for d in proc sys dev; do mountpoint -q $R/$d || mount --rbind /$d $R/$d; done; }
umnt() { R=$B/$1; for d in dev sys proc; do mountpoint -q $R/$d && umount -R $R/$d; done; }
what=${1:-all}
case $what in
  all|deb) deb jammy jammy http://archive.ubuntu.com/ubuntu & deb noble noble http://archive.ubuntu.com/ubuntu &
           deb resolute resolute http://archive.ubuntu.com/ubuntu & deb bookworm bookworm http://deb.debian.org/debian &
           deb trixie trixie http://deb.debian.org/debian & wait ;;&
  all|el)  el alma9 9; el alma10 10 ;;
  jammy|noble|resolute) deb $what $what http://archive.ubuntu.com/ubuntu ;;
  bookworm|trixie) deb $what $what http://deb.debian.org/debian ;;
  alma9) el alma9 9 ;; alma10) el alma10 10 ;;
esac
# helpers for later steps: source this file with "mnt <name>" / "umnt <name>"
