# Apache server on Ubuntu, Debian and AlmaLinux

Files for the Hostry Labs article https://hostry.com/blog/apache-reliable-http-server/

Reproduced with Apache httpd 2.4.58 (Ubuntu 24.04), 2.4.66 (Ubuntu 26.04), 2.4.72 (Debian 13), 2.4.62 (AlmaLinux 9.9) and 2.4.63 (AlmaLinux 10.3), in systemd-booted containers, on 20 December 2026.

| File | What it is |
|---|---|
| switch-to-event-fpm.sh | Debian/Ubuntu: moves Apache from prefork + mod_php to event + PHP-FPM, runs configtest before a full restart and rolls back on failure. Run as `sudo bash switch-to-event-fpm.sh <php version>`. Take a snapshot first. |
| zz-hardening.conf | Hides the version, turns off TRACE and denies dotfiles while keeping /.well-known reachable |
| example.com.debian.conf | Example name-based virtual host for /etc/apache2/sites-available |
| example.com.rhel.conf | Example virtual host for /etc/httpd/conf.d on AlmaLinux/Rocky |
