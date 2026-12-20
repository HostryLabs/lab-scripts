#!/usr/bin/env bash
# switch-to-event-fpm.sh: move Apache on Debian/Ubuntu from prefork + mod_php
# to the event MPM + PHP-FPM (proxy_fcgi), test the config, then restart.
#
# Usage: sudo bash switch-to-event-fpm.sh [PHP_VERSION]   e.g. 8.3
# Without PHP_VERSION the script uses the only PHP-FPM version installed.
#
# Notes:
# - Debian/Ubuntu layout only (a2enmod/a2query). On AlmaLinux/RHEL, httpd already
#   runs event and php-fpm is the default PHP handler.
# - An MPM change needs a full restart: "systemctl reload" fails with
#   AH00534 "The MPM cannot be changed during restart" and Apache stops.
# - If a module step, the config test or the PHP-FPM start fails, the previous
#   modules are re-enabled and Apache is not restarted; a rollback step that
#   fails is reported and the script says the rollback did not complete.
set -euo pipefail

die() { echo "ERROR: $*" >&2; exit 1; }

[ "$(id -u)" -eq 0 ] || die "run as root: sudo bash $0${1:+ $1}"
for c in a2query a2enmod a2dismod a2enconf apache2ctl systemctl; do
  command -v "$c" >/dev/null 2>&1 || die "'$c' not found: this script is for the Debian/Ubuntu apache2 package"
done

# 1. Which PHP-FPM version
if [ $# -ge 1 ]; then
  V=$1
else
  mapfile -t found < <(find /usr/sbin -maxdepth 1 -name 'php-fpm[0-9]*' -printf '%f\n' | sed 's/^php-fpm//' | sort -V)
  [ "${#found[@]}" -eq 1 ] || die "found PHP-FPM versions: ${found[*]:-none}. Pass one, e.g.: sudo bash $0 8.3 (or install php-fpm first)"
  V=${found[0]}
fi
[[ $V =~ ^[0-9]+\.[0-9]+$ ]] || die "PHP version must look like 8.3, got '$V'"
[ -x "/usr/sbin/php-fpm$V" ] || die "php$V-fpm is not installed: apt install php$V-fpm"
[ -f "/etc/apache2/conf-available/php$V-fpm.conf" ] || die "/etc/apache2/conf-available/php$V-fpm.conf missing (reinstall php$V-fpm)"

# 2. Remember the current state for a rollback
old_mpm=$(a2query -M)
php_mods=()
for m in $(a2query -m 2>/dev/null | awk '/^php[0-9.]+ /{print $1}'); do php_mods+=("$m"); done
if a2query -q -c "php$V-fpm"; then fpm_conf_was_enabled=yes; else fpm_conf_was_enabled=no; fi
echo "Current MPM: $old_mpm; mod_php modules enabled: ${php_mods[*]:-none}; target: event + php$V-fpm"

rollback() {
  local failed=0
  step() { "$@" || { echo "ERROR: rollback step failed: $*" >&2; failed=1; }; }
  echo "Rolling back to $old_mpm ${php_mods[*]:-}" >&2
  [ "$fpm_conf_was_enabled" = yes ] || step a2disconf -q "php$V-fpm"
  if [ "$old_mpm" != event ]; then
    step a2dismod -q mpm_event
    step a2enmod -q "mpm_$old_mpm"
  fi
  for m in "${php_mods[@]}"; do step a2enmod -q "$m"; done
  return "$failed"
}

# 3. Switch modules (mod_php must go first: it depends on mpm_prefork)
switch_modules() {
  local m
  for m in "${php_mods[@]}"; do a2dismod -q "$m" || return 1; done
  if [ "$old_mpm" != event ]; then
    a2dismod -q "mpm_$old_mpm" || return 1
    a2enmod -q mpm_event || return 1
  fi
  a2enmod -q proxy_fcgi setenvif || return 1
  a2enconf -q "php$V-fpm" || return 1
}
if ! switch_modules; then
  rollback || die "a module step failed and the rollback did not complete: check a2query -M and a2query -m before restarting Apache"
  die "a module step failed; modules restored, Apache was not restarted"
fi

# 4. Test before touching the running server
if ! apache2ctl configtest; then
  rollback || die "config test failed and the rollback did not complete: check a2query -M and a2query -m before restarting Apache"
  apache2ctl configtest || true
  die "config test failed; modules restored, Apache was not restarted"
fi

# 5. PHP-FPM first, then a full restart of Apache (reload cannot change the MPM)
if ! systemctl enable --now "php$V-fpm"; then
  rollback || die "php$V-fpm did not start and the rollback did not complete: check a2query -M and a2query -m before restarting Apache"
  die "php$V-fpm did not start; modules restored, Apache was not restarted: journalctl -u php$V-fpm -n 50"
fi
systemctl restart apache2 || die "apache2 did not start: journalctl -u apache2 -n 50"
systemctl is-active --quiet apache2 || die "apache2 did not start: journalctl -u apache2 -n 50"

echo "Done: MPM $(a2query -M), PHP handled by php$V-fpm (socket /run/php/php$V-fpm.sock)"
echo "Check: curl -s http://localhost/your-test.php with <?php echo php_sapi_name(); ?> should print fpm-fcgi"
