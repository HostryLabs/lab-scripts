# PHP extensions: what a fresh install has and what apps need

Files for the Hostry Labs article https://hostry.com/blog/top-most-useful-php-extensions/

Reproduced with apt/dnf packages on clean Ubuntu 24.04, Ubuntu 26.04, Debian 13, AlmaLinux 9.9 and AlmaLinux 10.3 root filesystems (December 2026).

| File | What it is |
|---|---|
| php-ext-check.sh | Compares the PHP CLI and PHP-FPM module lists with the required extensions of WordPress, Laravel, Nextcloud, Drupal or Magento. Run `./php-ext-check.sh -h` for usage. |

Limits: it reads the FPM ini files on disk, not the running pool (reload PHP-FPM after changes); per-pool `php_admin_value[extension]` lines are not seen; app lists are the "required" sections only; needs bash 4+.
