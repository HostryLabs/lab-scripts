#!/bin/bash
# Does a main.cf edit reach new smtpd processes without any reload?
L=/root/lab; . <(sed -n '/^smtp_probe()/,/^}/p' $L/postfix-matrix.sh)
restore() { chown postfix:postdrop /var/spool/postfix/maildrop; rm -rf /etc/postfix; cp -a $L/postfix.base /etc/postfix; systemctl restart postfix; sleep 1; }
restore
echo "### message_size_limit = 10MB, NO reload"
postconf -e 'message_size_limit = 10MB'; t0=$(date '+%F %T'); sleep 1
echo "master pid before: $(cat /var/spool/postfix/pid/master.pid | tr -d ' ')"; smtp_probe
echo "master pid after: $(cat /var/spool/postfix/pid/master.pid | tr -d ' ')"
journalctl --since "$t0" --no-pager -o cat | grep -E 'fatal|warning' | head -4
restore
echo "### restriction typo evaluated first: reject_unauth_destinaton, permit_mynetworks + reload"
postconf -e 'smtpd_recipient_restrictions = reject_unauth_destinaton, permit_mynetworks'
postfix check; echo "postfix check exit=$?"; systemctl reload postfix; echo "reload exit=$?"; t0=$(date '+%F %T'); sleep 1
smtp_probe; journalctl --since "$t0" --no-pager -o cat | grep -E 'fatal|warning|error' | head -4
restore
