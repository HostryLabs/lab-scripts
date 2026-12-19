# ansible-core End of Life: Which Distro Builds Still Get Fixes

Article: <https://hostry.com/blog/ansible-core-distro-version-eol/>

## Tested on

- ansible-core distro builds 2.12.0-1ubuntu0.1 (Ubuntu 22.04, Python 3.10.12), 2.16.3-0ubuntu2 (Ubuntu 24.04, Python 3.12.3), 2.20.1-1ubuntu0.1 (Ubuntu 26.04, Python 3.14.4), 2.14.18-0+deb12u2 (Debian 12, Python 3.11.2), 2.19.11-0+deb13u1 (Debian 13, Python 3.13.5), 1:2.14.18-5.el9 (AlmaLinux 9, Python 3.9.25), 1:2.16.19-2.el10 (AlmaLinux 10, Python 3.12.16)
- ansible 2.10.7+merged+base+2.10.8+dfsg-1 (Ubuntu 22.04)
- pip results ansible-core 2.15.13, 2.17.14, 2.19.15, 2.21.7, 2.22.1
- pipx 1.0.0, 1.1.0, 1.4.3, 1.7.1, 1.8.0
- controller test ansible-core 2.22.1 on Python 3.13.18

Stands are containers or chroots built by the setup script in `lab/` (no real VPS unless the article says so). Versions differ on your system; the article explains which differences matter.

## Files

| File | What it is |
|---|---|
| `lab/setup-env.sh` | Environment only: builds minimal rootfs for the ansible-core distro matrix. |

Scripts in `lab/` build or change disposable test systems; read them before running anything, and do not run them on a production server.
