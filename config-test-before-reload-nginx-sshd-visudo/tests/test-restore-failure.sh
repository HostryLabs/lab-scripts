#!/bin/bash
# Regression + restore-failure test for safe-apply.sh v3 (runs inside the booted container)
L=/root/lab; SA="bash $L/safe-apply.sh"; T=/etc/nginx/conf.d/lab.conf
rev() { curl -s -m 3 -D - -o /dev/null http://127.0.0.1:8080/ | tr -d '\r' | awk -F': ' 'tolower($1)=="x-lab-rev"{print $2}'; }
reset() { rm -rf /etc/nginx; cp -a $L/nginx.base /etc/nginx; systemctl restart nginx; sleep 1; rm -f /root/lab.conf.*.bak; }
HC="bash -o pipefail -c 'curl -fsS -m 3 -D - -o /dev/null http://127.0.0.1:8080/ | grep -qi \"x-lab-rev: new\"'"
reset
sed 's/X-Lab-Rev base/X-Lab-Rev new/' $T > /tmp/good.conf
sed 's/X-Lab-Rev base/X-Lab-Rev new/; s/listen 8080;/listen 127.0.0.1:8080 bind;/' $T > /tmp/bind.conf
sed 's/X-Lab-Rev base/X-Lab-Rev new/; s#root /srv/lab;#root /srv/lab-new;#' $T > /tmp/root.conf
for c in bind root good; do echo "### $c"; eval $SA nginx $T /tmp/$c.conf $HC; echo "   exit=$? serving=$(rev)"; reset; done
echo "### restore failure: health check fails and the backup is gone"
$SA nginx $T /tmp/root.conf sh -c 'rm -f /root/lab.conf.*.bak; false'; echo "   exit=$? serving=$(rev) active=$(systemctl is-active nginx) root_line=$(grep -o 'root [^;]*' $T)"
reset
echo "### wrong NEWFILE"; $SA nginx $T /tmp/nope.conf true; echo "   exit=$?"
echo "### usage"; $SA nginx $T /tmp/good.conf; echo "   exit=$?"
echo "### symlink target, bad root"; mv $T /etc/nginx/lab.real.conf; ln -s /etc/nginx/lab.real.conf $T; systemctl reload nginx; sleep 1
eval $SA nginx $T /tmp/root.conf $HC; echo "   exit=$? link_intact=$([ -L $T ] && echo yes || echo no) serving=$(rev)"
reset
