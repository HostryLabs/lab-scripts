# CentOS Stream 9 End of Life: Which Replacement Your CPU Can Run

Article: <https://hostry.com/blog/centos-stream-9-eol-x86-64-v3-migration/>

## Tested on

- CentOS Stream 9 (glibc 2.34-290.el9), CentOS Stream 10 (glibc 2.39-148.el10), AlmaLinux 9.9 and Rocky Linux 9.9 (glibc 2.34-290.el9_9.2), AlmaLinux 10.3 x86_64 and x86_64_v2 (glibc 2.39-147.el10_3.2.alma.1), Rocky Linux 10.3 (glibc 2.39-147.el10_3.2), qemu-x86_64 8.2.2 user-mode, GNU readelf 2.42, leapp-upgrade-el9toel10 0.25.0-2, leapp-data-centos 0.14-3

Stands are containers or chroots built by the setup script in `lab/` (no real VPS unless the article says so). Versions differ on your system; the article explains which differences matter.

## Files

| File | What it is |
|---|---|
| `lab/matrix.sh` | matrix.sh: run each rootfs's bash and ld.so --help under qemu-user CPU models (emulated CPU, qemu TCG) |
| `lab/setup-env.sh` | Lab environment for EL9/EL10 ISA-level checks (environment only, nothing from the article). |

Scripts in `lab/` build or change disposable test systems; read them before running anything, and do not run them on a production server.
