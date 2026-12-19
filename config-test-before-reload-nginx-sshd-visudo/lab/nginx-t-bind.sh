#!/bin/bash
# Does nginx -t bind? Address not on host vs port already in use.
echo 'server { listen 192.0.2.50:8081; return 204; }' > /etc/nginx/conf.d/lab-bind.conf
echo "## listen 192.0.2.50:8081 (address not on this host)"; nginx -t; echo "exit=$?"
echo 'server { listen 8080; server_name other.test; return 204; }' > /etc/nginx/conf.d/lab-bind.conf
(cd /tmp && nohup python3 -m http.server 8091 >/dev/null 2>&1 &); sleep 1
echo 'server { listen 8091; return 204; }' > /etc/nginx/conf.d/lab-bind.conf
echo "## listen 8091 (held by python http.server)"; nginx -t; echo "exit=$?"
echo "## same, as user deploy (strace-free check of bind permission)"; rm -f /etc/nginx/conf.d/lab-bind.conf
su -s /bin/sh deploy -c 'nginx -t -g "pid /tmp/x.pid; error_log /dev/stderr;"' 2>&1 | head -3
pkill -f 'http.server 8091'; rm -f /etc/nginx/conf.d/lab-bind.conf
