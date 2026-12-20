# Lynis on Ubuntu and Debian

Files for the Hostry Labs article https://hostry.com/blog/superlative-lynis-tool-for-security-on-ubuntu-22-04/

Reproduced with Lynis 3.1.7 (GitHub tag) and the distro packages 3.0.7, 3.0.9, 3.1.4 and 3.1.6 on fresh Ubuntu 22.04, 24.04, 26.04 and Debian 13 systems booted with systemd in containers.

| File | What it is |
|---|---|
| lynis-audit.service, lynis-audit.timer | Weekly audit that keeps dated copies of the report |
| lynis-audit-keep.sh | Helper the service runs: audit, then copy log and report with a date |
| custom.prf | Example /etc/lynis/custom.prf with skip-test lines |
| 10-lynis-ssh-hardening.conf | sshd drop-in used in the article (test in a second session before closing the first) |
| nftables.conf | Minimal Debian firewall: policy drop, SSH on port 22 allowed (change the port if yours differs) |
| lynis-disable-protocols.conf | /etc/modprobe.d file that disables dccp, sctp, rds and tipc |
| cisofy-lynis.sources | deb822 file for CISOfy's APT repository with signed-by |
