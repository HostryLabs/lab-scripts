#!/bin/bash
# Runs inside the container. For each bad main.cf/master.cf edit:
# postfix check, postconf -n warnings, systemctl reload, then a real SMTP dialogue.
L=/root/lab; mkdir -p $L
[ -d $L/postfix.base ] || cp -a /etc/postfix $L/postfix.base
smtp_probe() { python3 - <<'EOF'
import smtplib, socket
try:
    s = smtplib.SMTP("127.0.0.1", 25, timeout=6)
    print("   smtp banner ok;", "EHLO", s.ehlo("client.lab.test")[0], end="; ")
    print("MAIL", s.mail("ops@example.com")[0], end="; ")
    c, m = s.rcpt("postmaster@localhost"); print("RCPT", c, m.decode()[:80])
    s.quit()
except Exception as e:
    print("   smtp error:", type(e).__name__, str(e)[:120])
EOF
}
restore() { chown postfix:postdrop /var/spool/postfix/maildrop; rm -rf /etc/postfix; cp -a $L/postfix.base /etc/postfix; systemctl restart postfix 2>&1; sleep 1; }
run_case() { # $1 name
  local t0; t0=$(date '+%Y-%m-%d %H:%M:%S'); sleep 1
  echo "### $1"; diff <(postconf -n -c $L/postfix.base 2>/dev/null) <(postconf -n 2>/dev/null) | grep '^>' | sed 's/^/   edit /'
  echo "-- postfix check:"; postfix check 2>&1 | sed 's/^/   /'; echo "   exit=${PIPESTATUS[0]}"
  echo "-- postconf -n (stderr only):"; postconf -n 2>&1 >/dev/null | sed 's/^/   /'; echo "   exit=${PIPESTATUS[0]}"
  echo "-- postconf -M (stderr only):"; postconf -M 2>&1 >/dev/null | sed 's/^/   /'; echo "   exit=${PIPESTATUS[0]}"
  echo "-- systemctl reload postfix:"; systemctl reload postfix 2>&1 | sed 's/^/   /'; echo "   exit=${PIPESTATUS[0]}"
  sleep 1; echo "-- after reload: postfix status: $(postfix status 2>&1)"; smtp_probe; sleep 1
  echo "-- journal (postfix):"; journalctl --since "$t0" --no-pager -o cat 2>/dev/null | grep -iE 'postfix|warning|fatal|error' | grep -v 'Reload' | tail -n 8 | sed 's/^/   /'
  restore; echo
}
restore
echo "### baseline"; postconf mail_version myhostname inet_interfaces default_database_type 2>&1 | sed 's/^/   /'; smtp_probe; echo
postconf -e 'smtpd_tls_securty_level = may';                              run_case "unknown parameter (typo)"
postconf -e 'message_size_limit = 10MB';                                   run_case "bad numeric value"
postconf -e 'smtpd_recipient_restrictions = permit_mynetworks, reject_unauth_destinaton'; run_case "unknown restriction name"
postconf -e 'transport_maps = hash:/etc/postfix/transport-lab';           run_case "map file never built"
echo 'lab-relay unix - - n - - smtpx' >> /etc/postfix/master.cf;          run_case "master.cf: unknown service program"
echo 'lab-broken unix - -' >> /etc/postfix/master.cf;                     run_case "master.cf: too few fields"
chown root /var/spool/postfix/maildrop;                                    run_case "maildrop owned by root"
