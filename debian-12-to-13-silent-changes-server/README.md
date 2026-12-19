# Debian 12 to 13 Upgrade: 8 Server Changes apt Does Not Warn About

Article: <https://hostry.com/blog/debian-12-to-13-silent-changes-server/>

## Tested on

- Debian 12.15, Debian 13.8, systemd 257, OpenSSH 10.0p1, apt 3.0.4

Stands are containers or chroots built by the setup script in `lab/` (no real VPS unless the article says so). Versions differ on your system; the article explains which differences matter.

## Files

| File | What it is |
|---|---|
| `lab/labboot.sh` | labboot <dir> <name>: boot rootfs with systemd as PID 1 (no network). |
| `lab/setup-env.sh` | Lab environment only (Ubuntu 24.04 cloud container as host). |

Scripts in `lab/` build or change disposable test systems; read them before running anything, and do not run them on a production server.
