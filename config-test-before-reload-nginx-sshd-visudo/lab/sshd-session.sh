#!/bin/bash
# Does an open SSH session survive a reload that kills the listener?
L=/root/lab; SVC=ssh; systemctl cat sshd >/dev/null 2>&1 && ! systemctl cat ssh >/dev/null 2>&1 && SVC=sshd
systemctl restart $SVC; sleep 0.5
ssh -i $L/id -o BatchMode=yes -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR \
  deploy@127.0.0.1 'sleep 6; echo SESSION_STILL_ALIVE' > $L/sess.out 2>&1 &
sleep 1.5; echo "before: $(pgrep -a -f 'sshd-session|sshd: deploy' | head -3 | tr '\n' ';')"
printf 'ListenAddress 192.0.2.50\n' > /etc/ssh/sshd_config.d/40-lab.conf
sshd -t; echo "sshd -t exit=$?"; systemctl reload $SVC; echo "reload exit=$?; active=$(systemctl is-active $SVC)"
echo "after: $(pgrep -a -f 'sshd-session|sshd: deploy' | head -3 | tr '\n' ';')"
wait; echo "session output: $(cat $L/sess.out)"
rm -f /etc/ssh/sshd_config.d/40-lab.conf; systemctl restart $SVC; echo "restored: $(systemctl is-active $SVC)"
