# AI Agent SSH Access Without Root: sudoers Lines That Give Root Away

Article: <https://hostry.com/blog/ai-agent-ssh-access-sudoers-allowlist/>

## Tested on

- sudo 1.9.15p5, sudo 1.9.16p2, sudo-rs 0.2.13, sudo-rs 0.2.5, OpenSSH 9.6p1, OpenSSH 10.2p1

Stands are containers or chroots built by the setup script in `lab/` (no real VPS unless the article says so). Versions differ on your system; the article explains which differences matter.

## Files

| File | What it is |
|---|---|
| `lab/setup-env.sh` | Lab environment only (no tests): builds three throwaway rootfs stands and boots |

Scripts in `lab/` build or change disposable test systems; read them before running anything, and do not run them on a production server.
