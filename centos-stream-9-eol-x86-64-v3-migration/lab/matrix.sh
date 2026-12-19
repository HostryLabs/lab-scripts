#!/bin/bash
# matrix.sh: run each rootfs's bash and ld.so --help under qemu-user CPU models (emulated CPU, qemu TCG)
IMAGES="stream9 alma9 rocky9 stream10 alma10 rocky10 alma10v2"
MODELS=${MODELS:-"qemu64 kvm64 Conroe Penryn Nehalem Westmere SandyBridge IvyBridge Haswell-noTSX Broadwell-noTSX Skylake-Client-noTSX-IBRS EPYC EPYC-Rome max"}
for m in $MODELS; do
  for n in $IMAGES; do
    r=/var/lib/lab-el/$n
    out=$(qemu-x86_64 -cpu "$m" -L $r $r/usr/bin/bash -c 'echo bash-ok' 2>&1 | grep -v "TCG doesn't support"); rc=$?
    lv=$(qemu-x86_64 -cpu "$m" -L $r $r/lib64/ld-linux-x86-64.so.2 --help 2>&1 | grep -v "TCG doesn't support" | grep -E 'x86-64-v[234]|Fatal' | sed 's/^ *//' | tr '\n' ';')
    printf '%-28s %-9s bash: %-55s | ld.so --help: %s\n' "$m" "$n" "$out" "$lv"
  done
done
