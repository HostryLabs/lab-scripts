#!/usr/bin/env bash
# php-ext-check.sh - compare the PHP extensions loaded by the CLI and by PHP-FPM
# against the list an application requires.
#
# Usage:
#   php-ext-check.sh [-p PHP_BIN] [-f FPM_BIN] APP|EXT...
#   APP is one of: wordpress laravel nextcloud drupal magento
#   EXT is an extension name as `php -m` prints it; a|b|c means "any one of".
#   Any other word is treated as an extension name (a misspelt app shows MISSING).
#
# Examples:
#   php-ext-check.sh laravel
#   php-ext-check.sh -f /usr/sbin/php-fpm8.4 nextcloud redis
#   php-ext-check.sh mbstring intl 'pdo_mysql|pdo_pgsql'
#
# Exit codes: 0 all present in every SAPI checked, 1 something is missing,
#             2 usage error or no PHP found.
#
# Limits: the FPM column comes from `php-fpm -m`, which reads the FPM php.ini and
# its conf.d. Extensions loaded per pool with php_admin_value[extension] are not
# seen; check those through the web server with a temporary file (random name)
# that prints get_loaded_extensions(), and delete it afterwards (never leave
# phpinfo() public).
# Required lists are the "required" sections of each project's docs (Dec 2026).

set -u

usage() {
  sed -n '2,/^$/p' "$0" | sed 's/^# \{0,1\}//'
  exit "${1:-2}"
}

app_list() {
  case "$1" in
    wordpress) echo "json hash mysqli" ;;
    laravel)   echo "ctype curl dom fileinfo filter hash mbstring openssl pcre pdo session tokenizer xml" ;;
    nextcloud) echo "ctype curl dom fileinfo gd json libxml mbstring openssl posix session simplexml xmlreader xmlwriter zip zlib pdo_sqlite|pdo_mysql|pdo_pgsql" ;;
    drupal)    echo "pdo pdo_mysql|pdo_pgsql|pdo_sqlite gd dom json mbstring curl openssl" ;;
    magento)   echo "bcmath ctype curl dom fileinfo filter ftp gd hash iconv intl json libxml mbstring openssl pcre pdo_mysql reflection simplexml soap sockets sodium spl tokenizer xmlwriter xsl zip zlib" ;;
    *) return 1 ;;
  esac
}

PHP_BIN=""
FPM_BIN=""
while getopts ":p:f:h" opt; do
  case "$opt" in
    p) PHP_BIN="$OPTARG" ;;
    f) FPM_BIN="$OPTARG" ;;
    h) usage 0 ;;
    *) usage ;;
  esac
done
shift $((OPTIND - 1))
[ "$#" -ge 1 ] || usage

# Build the wanted list from app names and/or extension names
wanted=()
for arg in "$@"; do
  if list=$(app_list "$arg"); then
    read -r -a items <<< "$list"
    wanted+=("${items[@]}")
  elif [[ "$arg" =~ ^[A-Za-z0-9_|]+$ ]]; then
    wanted+=("$arg")
  else
    echo "Unknown app or bad extension name: $arg" >&2
    exit 2
  fi
done

# Find the CLI binary
if [ -z "$PHP_BIN" ]; then
  PHP_BIN=$(command -v php || true)
fi
if [ -z "$PHP_BIN" ] || ! "$PHP_BIN" -v >/dev/null 2>&1; then
  echo "No working PHP CLI found (use -p /path/to/php)." >&2
  exit 2
fi

# Find the FPM binary: same major.minor as the CLI first, then any php-fpm
if [ -n "$FPM_BIN" ] && ! command -v "$FPM_BIN" >/dev/null 2>&1; then
  echo "FPM binary not found: $FPM_BIN" >&2
  exit 2
fi
if [ -z "$FPM_BIN" ]; then
  ver=$("$PHP_BIN" -r 'echo PHP_MAJOR_VERSION.".".PHP_MINOR_VERSION;')
  for c in "php-fpm$ver" "php$ver-fpm" php-fpm; do
    for d in /usr/sbin /usr/local/sbin /usr/bin; do
      if [ -x "$d/$c" ]; then FPM_BIN="$d/$c"; break 2; fi
    done
  done
fi

modules() {
  # lowercase module names, one per line, section headers removed
  "$1" -m 2>/dev/null | grep -v '^\[' | grep -v '^$' | tr '[:upper:]' '[:lower:]' | sed 's/^zend opcache$/opcache/' | sort -u
}

cli_mods=$(modules "$PHP_BIN")
fpm_mods=""
if [ -n "$FPM_BIN" ]; then
  if ! fpm_mods=$(modules "$FPM_BIN") || [ -z "$fpm_mods" ]; then
    echo "Warning: $FPM_BIN -m returned nothing; FPM column skipped." >&2
    FPM_BIN=""
  fi
fi

has() { # has "<module list>" "a|b|c"
  local alt
  IFS='|' read -r -a alts <<< "$2"
  for alt in "${alts[@]}"; do
    alt=$(printf '%s' "$alt" | tr '[:upper:]' '[:lower:]')
    if grep -qx -- "$alt" <<< "$1"; then return 0; fi
  done
  return 1
}

echo "CLI: $PHP_BIN ($("$PHP_BIN" -r 'echo PHP_VERSION;'))"
if [ -n "$FPM_BIN" ]; then
  echo "FPM: $FPM_BIN"
else
  echo "FPM: not found (only the CLI is checked)"
fi
printf '%-34s %-8s %s\n' "extension" "CLI" "FPM"

missing=0
declare -A seen=()
for w in "${wanted[@]}"; do
  [ -n "${seen[$w]:-}" ] && continue
  seen[$w]=1
  c="ok"; f="-"
  has "$cli_mods" "$w" || { c="MISSING"; missing=1; }
  if [ -n "$FPM_BIN" ]; then
    f="ok"
    has "$fpm_mods" "$w" || { f="MISSING"; missing=1; }
  fi
  printf '%-34s %-8s %s\n' "$w" "$c" "$f"
done

if [ "$missing" -eq 0 ]; then
  echo "Result: all required extensions are loaded."
else
  echo "Result: some extensions are missing (see MISSING above)."
fi
exit "$missing"
