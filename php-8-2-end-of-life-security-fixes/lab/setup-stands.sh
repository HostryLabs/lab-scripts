#!/bin/bash
# PHP lab stands: Ubuntu 24.04 (noble, php8.3) and 26.04 (resolute, php8.5) in
# debootstrap minbase chroots from archive.ubuntu.com, updated from -updates/-security.
# noble also gets apache2 + php8.3-fpm (unix socket); resolute gets php8.5-fpm on
# TCP 127.0.0.1:9085 so the noble Apache can be switched between the two versions.
# Environment only: no systemd, policy-rc.d blocks service starts, daemons started by hand.
# Usage: sudo ./setup-stands.sh build | start | stop | teardown
set -euo pipefail
LAB=${LAB:-/srv/lab-php}
MIRROR=${MIRROR:-http://archive.ubuntu.com/ubuntu}
STANDS=${STANDS:-"noble resolute"}

mnt() { mountpoint -q "$1/proc" || mount -t proc proc "$1/proc"; mountpoint -q "$1/dev" || mount --bind /dev "$1/dev"; }

build() {
  for s in $STANDS; do R=$LAB/$s
    # debootstrap 1.0.134ubuntu2 (noble) has no script for resolute: link it to gutsy if missing
    [ -e /usr/share/debootstrap/scripts/$s ] || ln -s gutsy /usr/share/debootstrap/scripts/$s
    debootstrap --variant=minbase "$s" "$R" "$MIRROR"
    printf 'deb %s %s main universe\ndeb %s %s-updates main universe\ndeb %s %s-security main universe\n' \
      "$MIRROR" $s "$MIRROR" $s "$MIRROR" $s > "$R/etc/apt/sources.list"
    printf '#!/bin/sh\nexit 101\n' > "$R/usr/sbin/policy-rc.d"; chmod +x "$R/usr/sbin/policy-rc.d"
    mnt "$R"
    chroot "$R" /bin/sh -c 'export DEBIAN_FRONTEND=noninteractive; apt-get -q update && apt-get -qy upgrade && apt-get -qy install --no-install-recommends php-cli'
  done
  chroot "$LAB/noble" /bin/sh -c 'export DEBIAN_FRONTEND=noninteractive; apt-get -qy install --no-install-recommends apache2 php8.3-fpm curl
    a2enmod proxy_fcgi setenvif; a2enconf php8.3-fpm
    sed "s#\"proxy:unix:/run/php/php8.3-fpm.sock|fcgi://localhost\"#\"proxy:fcgi://127.0.0.1:9085\"#" \
      /etc/apache2/conf-available/php8.3-fpm.conf > /etc/apache2/conf-available/php8.5-fpm-lab.conf'
  chroot "$LAB/resolute" /bin/sh -c 'export DEBIAN_FRONTEND=noninteractive; apt-get -qy install --no-install-recommends php8.5-fpm
    sed -i "s|^listen = .*|listen = 127.0.0.1:9085|" /etc/php/8.5/fpm/pool.d/www.conf'
  for s in noble resolute; do
    mkdir -p "$LAB/$s/var/www/html"
    printf '<?php\necho PHP_VERSION, " sapi=", PHP_SAPI, " memory_limit=", ini_get("memory_limit"), PHP_EOL;\n' > "$LAB/$s/var/www/html/v.php"
  done
}

start() {
  for s in $STANDS; do mnt "$LAB/$s"; done
  chroot "$LAB/noble"    /bin/sh -c 'mkdir -p /run/php; php-fpm8.3 -t && php-fpm8.3'
  chroot "$LAB/resolute" /bin/sh -c 'mkdir -p /run/php; php-fpm8.5 -t && php-fpm8.5'
  chroot "$LAB/noble"    /bin/sh -c 'apachectl configtest && apachectl start'
  echo "test page: curl http://127.0.0.1/v.php"
}

stop() {
  chroot "$LAB/noble" apachectl stop 2>/dev/null || true
  pkill -f 'php-fpm: master process' || true
}

teardown() {
  stop
  # Unmount everything under the stand, fail loudly, and only then delete on one filesystem.
  for s in $STANDS; do
    for m in proc dev; do
      if mountpoint -q "$LAB/$s/$m"; then umount -R "$LAB/$s/$m" || { echo "umount failed: $LAB/$s/$m" >&2; return 1; }; fi
    done
  done
  if findmnt -rn -o TARGET | grep -q "^$LAB/"; then echo "still mounted under $LAB, not deleting" >&2; findmnt -rn -o TARGET | grep "^$LAB/" >&2; return 1; fi
  echo "unmounted; delete with: rm -rf --one-file-system -- $LAB"
}

"${1:-}"
