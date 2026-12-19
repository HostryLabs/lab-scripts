# PHP 8.2 End of Life on December 31: Is Your Server Still Patched?

Article: <https://hostry.com/blog/php-8-2-end-of-life-security-fixes/>

## Tested on

- PHP 8.3.6, PHP 8.5.4, Apache 2.4.58, Ubuntu 24.04, Ubuntu 26.04

Stands are containers or chroots built by the setup script in `lab/` (no real VPS unless the article says so). Versions differ on your system; the article explains which differences matter.

## Files

| File | What it is |
|---|---|
| `lab/run-samples.sh` | Run every sample under the given php binary three ways; print output and exit codes. |
| `lab/setup-stands.sh` | PHP lab stands: Ubuntu 24.04 (noble, php8.3) and 26.04 (resolute, php8.5) in |

Scripts in `lab/` build or change disposable test systems; read them before running anything, and do not run them on a production server.
