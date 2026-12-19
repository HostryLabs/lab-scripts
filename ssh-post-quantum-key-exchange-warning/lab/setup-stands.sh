#!/bin/bash
# Build OpenSSH test stands from real Ubuntu packages in debootstrap chroots
# and start one sshd per release on 127.0.0.1. Lab environment only: no
# systemd, all daemons on localhost, test user and test key only.
# Usage: sudo ./setup-stands.sh build | users | start | stop | teardown
set -euo pipefail
LAB=${LAB:-/srv/lab}
MIRROR=${MIRROR:-http://archive.ubuntu.com/ubuntu}
# release:port  (26.04 = resolute, 26.10 = stonking; debootstrap 1.0.134 has no
# script for them, the Ubuntu scripts are all symlinks to "gutsy")
STANDS=${STANDS:-"jammy:2222 noble:2224 resolute:2226 stonking:2228"}
LABUSER=labuser

build() {
  for st in $STANDS; do s=${st%%:*}
    [ -e /usr/share/debootstrap/scripts/$s ] || ln -s gutsy /usr/share/debootstrap/scripts/$s
    # note: --extra-suites=$s-updates broke the base install here
    # ("dpkg: error: --install needs at least one package archive file argument"),
    # so bootstrap the release pocket and upgrade from -updates/-security afterwards
    debootstrap --variant=minbase --include=openssh-server,openssh-client "$s" "$LAB/$s" "$MIRROR"
    printf 'deb %s %s main universe\ndeb %s %s-updates main universe\ndeb %s %s-security main universe\n' \
      "$MIRROR" $s "$MIRROR" $s "$MIRROR" $s > "$LAB/$s/etc/apt/sources.list"
    printf '#!/bin/sh\nexit 101\n' > "$LAB/$s/usr/sbin/policy-rc.d"; chmod +x "$LAB/$s/usr/sbin/policy-rc.d"
    mountpoint -q "$LAB/$s/proc" || mount -t proc proc "$LAB/$s/proc"
    mountpoint -q "$LAB/$s/dev"  || mount --bind /dev "$LAB/$s/dev"
    chroot "$LAB/$s" /bin/sh -c 'DEBIAN_FRONTEND=noninteractive apt-get -q update && DEBIAN_FRONTEND=noninteractive apt-get -qy upgrade'
  done
  users
}

users() {
  for st in $STANDS; do s=${st%%:*}
    chroot "$LAB/$s" /bin/sh -c "ssh-keygen -A; mkdir -p /run/sshd; id $LABUSER >/dev/null 2>&1 || useradd -m -s /bin/bash $LABUSER"
  done
  # one throwaway client key, copied into every chroot (client side) and
  # authorised for labuser on every server
  # (the host may have no ssh-keygen, so generate it inside the first chroot)
  first=${STANDS%%:*}; mkdir -p "$LAB/keys"
  if [ ! -f "$LAB/keys/id_ed25519" ]; then
    chroot "$LAB/$first" ssh-keygen -q -t ed25519 -N '' -C lab -f /tmp/lab_id_ed25519
    mv "$LAB/$first/tmp/lab_id_ed25519" "$LAB/keys/id_ed25519"
    mv "$LAB/$first/tmp/lab_id_ed25519.pub" "$LAB/keys/id_ed25519.pub"
  fi
  for st in $STANDS; do s=${st%%:*}
    install -d -m 700 "$LAB/$s/root/.ssh"
    install -m 600 "$LAB/keys/id_ed25519" "$LAB/$s/root/.ssh/id_ed25519"
    install -m 644 "$LAB/keys/id_ed25519.pub" "$LAB/$s/root/.ssh/id_ed25519.pub"
    chroot "$LAB/$s" /bin/sh -c "install -d -m 700 -o $LABUSER -g $LABUSER /home/$LABUSER/.ssh"
    install -m 600 "$LAB/keys/id_ed25519.pub" "$LAB/$s/home/$LABUSER/.ssh/authorized_keys"
    chroot "$LAB/$s" chown $LABUSER:$LABUSER /home/$LABUSER/.ssh/authorized_keys
  done
}

start() {
  for st in $STANDS; do s=${st%%:*}; p=${st##*:}
    mountpoint -q "$LAB/$s/proc" || mount -t proc proc "$LAB/$s/proc"
    mountpoint -q "$LAB/$s/dev"  || mount --bind /dev "$LAB/$s/dev"
    chroot "$LAB/$s" /bin/sh -c "mkdir -p /run/sshd; /usr/sbin/sshd -t && /usr/sbin/sshd -D -p $p -o ListenAddress=127.0.0.1 -o LogLevel=VERBOSE -E /var/log/sshd-lab.log" &
    echo "$s sshd on 127.0.0.1:$p (log: $LAB/$s/var/log/sshd-lab.log)"
  done
}

stop() { pkill -f '/usr/sbin/sshd -D -p 22[0-9][0-9]' || true; }

teardown() {
  stop
  for st in $STANDS; do s=${st%%:*}
    for m in proc dev; do if mountpoint -q "$LAB/$s/$m"; then umount -R "$LAB/$s/$m" || { echo "umount failed: $LAB/$s/$m" >&2; return 1; }; fi; done
    if findmnt -rn -o TARGET | grep -q "^$LAB/$s/"; then echo "still mounted under $LAB/$s, not deleting" >&2; return 1; fi
    echo "unmounted $LAB/$s; delete it by hand when done: rm -rf --one-file-system -- $LAB/$s"
  done
}

"${1:-}"
