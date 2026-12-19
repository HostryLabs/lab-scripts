#!/bin/bash
# Run every sample under the given php binary three ways; print output and exit codes.
# Usage (inside the stand): run-samples.sh <php-binary> <samples-dir>
PHP=${1:-php}; D=${2:-/root/samples}
echo "## $($PHP -r 'echo PHP_VERSION;')  binary: $PHP"
echo "## ini: $($PHP --ini | grep 'Loaded Configuration')"
echo "## default ini: error_reporting=$($PHP -r 'echo error_reporting();') display_errors=$($PHP -r 'var_export(ini_get("display_errors"));') log_errors=$($PHP -r 'var_export(ini_get("log_errors"));') error_log=$($PHP -r 'var_export(ini_get("error_log"));')"
for f in "$D"/*.php; do
  n=$(basename "$f")
  echo; echo "=== $n"
  echo "--- \$ php -l $n"; $PHP -d error_reporting=-1 -d display_errors=stderr -l "$f" 2>&1; echo "[exit $?]"
  echo "--- \$ php $n   (distro php.ini)"; $PHP "$f" 2>&1; echo "[exit $?]"
  echo "--- \$ php -d error_reporting=-1 -d display_errors=stderr -d log_errors=0 $n"; $PHP -d error_reporting=-1 -d display_errors=stderr -d log_errors=0 "$f" 2>&1; echo "[exit $?]"
done
