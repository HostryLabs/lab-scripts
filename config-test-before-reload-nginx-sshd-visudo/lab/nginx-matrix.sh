#!/bin/bash
# Runs inside the booted container (systemd PID 1). For each bad edit:
# nginx -t, systemctl reload, then nginx -s reload; which config serves; error.log lines.
# Usage: nginx-matrix.sh [case...]
L=/root/lab; mkdir -p $L /srv/lab /etc/nginx/lab /var/cache/lab-nginx
echo base > /srv/lab/index.html
ELOG=/var/log/nginx/error.log
if [ ! -d $L/nginx.base ]; then
  openssl req -x509 -newkey rsa:2048 -nodes -subj /CN=lab.test -days 2 \
    -keyout /etc/nginx/lab/a.key -out /etc/nginx/lab/a.crt 2>/dev/null
  openssl genrsa -out /etc/nginx/lab/b.key 2048 2>/dev/null
fi

labconf() { # $1 = rev, $2 = extra lines in server, $3 = extra lines in http, $4 rl size, $5 cache size
cat > /etc/nginx/conf.d/lab.conf <<EOF
limit_req_zone \$binary_remote_addr zone=labrl:${4:-1m} rate=10r/s;
proxy_cache_path /var/cache/lab-nginx keys_zone=labcache:${5:-1m};
server {
    listen 8080;
    server_name lab.test;
    root /srv/lab;
    add_header X-Lab-Rev $1 always;
    location / { limit_req zone=labrl burst=5; }
$2
}
$3
EOF
}
if [ ! -d $L/nginx.base ]; then labconf base; cp -a /etc/nginx $L/nginx.base; fi

restore() { rm -rf /etc/nginx; cp -a $L/nginx.base /etc/nginx; pkill -f 'http.server 8090' 2>/dev/null
  systemctl restart nginx 2>&1; sleep 0.5; }
probe() { # which revision answers on :8080 and the URL in $1
  printf '   serving: X-Lab-Rev=%s' "$(curl -s -m 3 -o /dev/null -D - http://127.0.0.1:8080/ | tr -d '\r' | awk -F': ' 'tolower($1)=="x-lab-rev"{print $2}')"
  [ -n "$1" ] && printf '  %s -> HTTP %s' "$1" "$(curl -s -m 5 -o /dev/null -w '%{http_code}' "$1")"
  printf '  master=%s workers=%s active=%s\n' "$(cat /run/nginx.pid 2>/dev/null)" \
    "$(pgrep -d, -f 'nginx: worker')" "$(systemctl is-active nginx)"; }

run_case() { # $1 name, $2 probe url
  local n0; n0=$(wc -l < $ELOG)
  echo "### $1"
  echo "-- before:"; probe "$2"
  echo "-- nginx -t:"; nginx -t 2>&1 | sed 's/^/   /'; echo "   exit=${PIPESTATUS[0]}"
  echo "-- systemctl reload nginx:"; systemctl reload nginx 2>&1 | sed 's/^/   /'; echo "   exit=${PIPESTATUS[0]}"
  sleep 1.5; probe "$2"
  echo "-- nginx -s reload:"; nginx -s reload 2>&1 | sed 's/^/   /'; echo "   exit=${PIPESTATUS[0]}"
  sleep 1.5; probe "$2"
  echo "-- error.log (new lines):"; tail -n +$((n0+1)) $ELOG | cut -c21- | sed 's/^/   /' | head -12
  restore; echo
}

c_semicolon()   { labconf new '    add_header X-Broken yes'; }
c_certmissing() { labconf new '' 'server { listen 8443 ssl; ssl_certificate /etc/nginx/lab/missing.crt; ssl_certificate_key /etc/nginx/lab/a.key; }'; }
c_keymismatch() { labconf new '' 'server { listen 8443 ssl; ssl_certificate /etc/nginx/lab/a.crt; ssl_certificate_key /etc/nginx/lab/b.key; }'; }
c_unknown()     { labconf new '    proxy_read_timout 30s;'; }
c_dupdefault()  { labconf new '' 'server { listen 8080 default_server; server_name a.test; }
server { listen 8080 default_server; server_name b.test; }'; }
c_dupname()     { labconf new '' 'server { listen 8080; server_name lab.test; return 418; }'; }
c_bindconflict(){ labconf new; sed -i 's/listen 8080;/listen 127.0.0.1:8080 bind;/' /etc/nginx/conf.d/lab.conf; }
c_upstreamdns() { labconf new '    location /api/ { proxy_pass http://backend.lab.invalid:9000; }'; }
c_portinuse()   { (cd /tmp && nohup python3 -m http.server 8090 >/dev/null 2>&1 &); sleep 1; labconf new '' 'server { listen 8090; return 200 "nginx\n"; }'; }
c_rlzone()      { labconf new '' '' 2m; }
c_cachezone()   { labconf new '' '' 1m 2m; }
c_incmissing()  { labconf new '    include /etc/nginx/snippets-lab/headers.conf;'; }
c_incglob()     { labconf new '    include /etc/nginx/snippets-lab/*.conf;'; }
c_user()        { labconf new; sed -i 's/^user .*/user nosuchuser;/' /etc/nginx/nginx.conf; }
c_wconn()       { labconf new; sed -i 's/worker_connections .*/worker_connections 200000;/' /etc/nginx/nginx.conf; }
c_rootmissing() { labconf new; sed -i 's#root /srv/lab;#root /srv/lab-new;#' /etc/nginx/conf.d/lab.conf; }
c_closedport()  { labconf new '    location /api/ { proxy_pass http://127.0.0.1:9; }'; }
c_noext()       { sed 's/X-Lab-Rev base/X-Lab-Rev new/' $L/nginx.base/conf.d/lab.conf > /etc/nginx/conf.d/lab.conf.new; }

ALL="semicolon certmissing keymismatch unknown dupdefault dupname bindconflict upstreamdns portinuse rlzone cachezone incmissing incglob user wconn rootmissing closedport noext"
restore
[ "$(systemctl is-active nginx)" = active ] || { echo 'baseline does not start'; exit 1; }
for c in ${@:-$ALL}; do
  url=""; case $c in upstreamdns|closedport) url=http://127.0.0.1:8080/api/;; rootmissing) url=http://127.0.0.1:8080/;; portinuse) url=http://127.0.0.1:8090/;; esac
  c_$c; run_case "$c" "$url"
done
