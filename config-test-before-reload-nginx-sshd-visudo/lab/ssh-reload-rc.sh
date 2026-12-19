#!/bin/bash
# Repeat: sshd -t passes, ListenAddress cannot bind; what does systemctl reload return?
SVC=ssh; systemctl cat ssh >/dev/null 2>&1 || SVC=sshd
for i in 1 2 3 4 5; do
  echo 'ListenAddress 192.0.2.50' > /etc/ssh/sshd_config.d/40-lab.conf
  systemctl reload $SVC >/dev/null 2>&1; rc=$?; sleep 1
  echo "run $i: systemctl reload exit=$rc, then is-active=$(systemctl is-active $SVC)"
  rm -f /etc/ssh/sshd_config.d/40-lab.conf; systemctl restart $SVC
done
