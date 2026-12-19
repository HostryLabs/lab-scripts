#!/bin/bash
# Runs inside the booted container. For each edit (a drop-in in sshd_config.d):
# sshd -t, sshd -T -C, systemctl reload, then a real key login as "deploy".
L=/root/lab; mkdir -p $L
SVC=ssh; systemctl cat sshd >/dev/null 2>&1 && ! systemctl cat ssh >/dev/null 2>&1 && SVC=sshd
DROP=/etc/ssh/sshd_config.d/40-lab.conf
if [ ! -f $L/id ]; then
  ssh-keygen -q -t ed25519 -N '' -f $L/id
  install -d -m 700 -o deploy -g deploy /home/deploy/.ssh
  install -m 600 -o deploy -g deploy $L/id.pub /home/deploy/.ssh/authorized_keys
  echo 'deploy:Lab-pass-2026' | chpasswd
fi
login() { printf '   login deploy (key): %s\n' "$(timeout 8 ssh -i $L/id -o BatchMode=yes -o ConnectTimeout=4 \
  -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR deploy@127.0.0.1 echo LOGIN_OK 2>&1 | tr '\n' ' ')"; }
state() { printf '   %s: active=%s mainpid=%s listening=%s\n' $SVC "$(systemctl is-active $SVC)" \
  "$(systemctl show -p MainPID --value $SVC)" "$(ss -Htln | awk '{print $4}' | grep -E ':(22|2222)$' | tr '\n' ' ')"; }
restore() { rm -f $DROP; pkill -f 'http.server 2222' 2>/dev/null; rm -rf /etc/ssh/lab-keys
  systemctl restart $SVC 2>&1; sleep 0.5; }
run_case() { # $1 name, $2 extra -T -C specs (space separated), $3 grep pattern for -T
  echo "### $1"; echo "-- drop-in:"; sed 's/^/   | /' $DROP
  echo "-- sshd -t:"; sshd -t 2>&1 | sed 's/^/   /'; echo "   exit=${PIPESTATUS[0]}"
  echo "-- sshd -T (no -C) | grep '$3':"; sshd -T 2>&1 | grep -iE "$3|rror|line" | sed 's/^/   /'
  for spec in $2; do echo "-- sshd -T -C $spec | grep '$3':"; sshd -T -C "$spec" 2>&1 | grep -iE "$3|rror|line" | sed 's/^/   /'; done
  echo "-- systemctl reload $SVC:"; systemctl reload $SVC 2>&1 | sed 's/^/   /'; echo "   exit=${PIPESTATUS[0]}"
  sleep 2; state; login
  echo "-- journal:"; journalctl -u $SVC --since "-6s" --no-pager -o cat 2>/dev/null | tail -n 6 | sed 's/^/   /'
  restore; echo
}
U="user=deploy,host=client.lab.test,addr=203.0.113.5"
U2="user=deploy,host=client.lab.test,addr=198.51.100.7"

restore; echo "### baseline"; state; login; echo
printf 'PermitRootLogn no\n' > $DROP; run_case unknown-keyword "" permitroot
printf 'Match User deploy\n    LoginGraceTime 30\n' > $DROP; run_case global-only-in-match "$U" logingrace
printf 'AllowUsers deplyo\n' > $DROP; run_case allowusers-typo "$U" allowusers
printf 'PasswordAuthentication no\nMatch Address 198.51.100.0/24\n    PasswordAuthentication yes\n' > $DROP
  run_case match-address "$U $U2" passwordauth
printf 'Match User backup\n    X11Forwarding no\nPasswordAuthentication no\nPubkeyAuthentication no\n' > $DROP
  run_case match-swallows-following-lines "$U user=backup,host=h,addr=203.0.113.5" 'pubkeyauth|passwordauth'
printf 'PasswordAuthentication no\nAuthenticationMethods publickey,password\n' > $DROP; run_case authmethods-unsatisfiable "$U" 'authenticationmethods|passwordauth'
printf 'PubkeyAuthentication no\n' > $DROP; run_case pubkey-off "$U" pubkeyauth
mkdir -p /etc/ssh/lab-keys; cp $L/id.pub /etc/ssh/lab-keys/deploy; chmod 777 /etc/ssh/lab-keys
printf 'AuthorizedKeysFile /etc/ssh/lab-keys/%%u\n' > $DROP; run_case authorizedkeys-strictmodes "$U" authorizedkeysfile
printf 'HostKey /etc/ssh/ssh_host_lab_missing_key\n' > $DROP; run_case hostkey-missing "" hostkey
printf 'ListenAddress 192.0.2.50\n' > $DROP; run_case listenaddress-absent "" listenaddress
(cd /tmp && nohup python3 -m http.server 2222 >/dev/null 2>&1 &); sleep 1
printf 'Port 2222\n' > $DROP; run_case port-in-use "" '^port'
