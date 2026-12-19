# SSH Not Using a Post-Quantum Key Exchange Algorithm: Find and Fix It

Article: <https://hostry.com/blog/ssh-post-quantum-key-exchange-warning/>

## Tested on

- OpenSSH 8.9p1, OpenSSH 9.6p1, OpenSSH 10.2p1, OpenSSH 10.5p1, Dropbear 2022.83, Dropbear 2025.89, Ubuntu 22.04, Ubuntu 24.04, Ubuntu 26.04, Ubuntu 26.10

Stands are containers or chroots built by the setup script in `lab/` (no real VPS unless the article says so). Versions differ on your system; the article explains which differences matter.

## Files

| File | What it is |
|---|---|
| `lab/setup-stands.sh` | Build OpenSSH test stands from real Ubuntu packages in debootstrap chroots |

Scripts in `lab/` build or change disposable test systems; read them before running anything, and do not run them on a production server.
