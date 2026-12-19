#!/bin/bash
# Exercises safe-apply.sh inside the container (needs nginx-matrix.sh and sshd-matrix.sh run first).
L=/root/lab; SA="bash $L/safe-apply.sh"; T=/etc/nginx/conf.d/lab.conf
SSHSVC=ssh; systemctl cat ssh >/dev/null 2>&1 || SSHSVC=sshd
rev() { curl -s -m 3 -D - -o /dev/null http://127.0.0.1:8080/ | tr -d '\r' | awk -F': ' 'tolower($1)=="x-lab-rev"{print $2}'; }
rm -rf /etc/nginx; cp -a $L/nginx.base /etc/nginx; systemctl restart nginx
HC_NEW="bash -o pipefail -c 'curl -fsS -m 3 -D - -o /dev/null http://127.0.0.1:8080/ | grep -qi \"x-lab-rev: new\"'"
sed 's/X-Lab-Rev base/X-Lab-Rev new/' $T > /tmp/good.conf
sed 's/X-Lab-Rev base/X-Lab-Rev new/; s/listen 8080;/listen 127.0.0.1:8080 bind;/' $T > /tmp/bind.conf
sed 's/X-Lab-Rev base/X-Lab-Rev new/; s#root /srv/lab;#root /srv/lab-new;#' $T > /tmp/root.conf
for c in bind root good; do
  echo "### nginx: $c.conf"; s=$(date +%s.%N)
  eval $SA nginx $T /tmp/$c.conf $HC_NEW; echo "   exit=$? time=$(echo "$(date +%s.%N) - $s" | bc 2>/dev/null || python3 -c "print(round($(date +%s.%N)-$s,2))")s serving=$(rev)"
  rm -rf /etc/nginx; cp -a $L/nginx.base /etc/nginx; systemctl restart nginx
done
echo "### sshd: ListenAddress 192.0.2.50"
: > /etc/ssh/sshd_config.d/40-lab.conf; systemctl restart $SSHSVC
echo 'ListenAddress 192.0.2.50' > /tmp/listen.conf; s=$(date +%s.%N)
$SA $SSHSVC /etc/ssh/sshd_config.d/40-lab.conf /tmp/listen.conf \
  ssh -i $L/id -o BatchMode=yes -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null deploy@127.0.0.1 true
echo "   exit=$? time=$(python3 -c "print(round($(date +%s.%N)-$s,2))")s active=$(systemctl is-active $SSHSVC) listening=$(ss -Htln | awk '{print $4}' | grep ':22$')"
rm -f /etc/ssh/sshd_config.d/40-lab.conf /root/40-lab.conf.*.bak; systemctl restart $SSHSVC
echo "### postfix: message_size_limit = 10MB"
cp /etc/postfix/main.cf /tmp/main.cf; echo 'message_size_limit = 10MB' >> /tmp/main.cf; s=$(date +%s.%N)
$SA postfix /etc/postfix/main.cf /tmp/main.cf sh -c 'echo QUIT | timeout 5 python3 -c "import smtplib;smtplib.SMTP(\"127.0.0.1\",25,timeout=4).quit()"'
echo "   exit=$? time=$(python3 -c "print(round($(date +%s.%N)-$s,2))")s message_size_limit now: $(postconf -h message_size_limit)"
