#!/bin/bash
# Is the new config live when "systemctl reload nginx" returns?
L=/root/lab; T=/etc/nginx/conf.d/lab.conf
rm -rf /etc/nginx; cp -a $L/nginx.base /etc/nginx; systemctl restart nginx; sleep 1
rev() { curl -s -m 3 -D - -o /dev/null http://127.0.0.1:8080/ | tr -d '\r' | awk -F': ' 'tolower($1)=="x-lab-rev"{print $2}'; }
for i in 1 2 3 4 5 6; do
  sed -i "s/X-Lab-Rev [a-z0-9]*/X-Lab-Rev r$i/" $T
  systemctl reload nginx; a=$(rev); sleep 0.3; b=$(rev); sleep 1; c=$(rev)
  echo "reload to r$i: right after return=$a  +0.3s=$b  +1.3s=$c"
done
rm -rf /etc/nginx; cp -a $L/nginx.base /etc/nginx; systemctl restart nginx
