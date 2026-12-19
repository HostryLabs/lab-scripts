# nginx -t passed but reload failed: what config checks miss

Article: <https://hostry.com/blog/config-test-before-reload-nginx-sshd-visudo/>

Config validators (`nginx -t`, `sshd -t`, `visudo -c`, `postfix check`) parse a file; they do not prove the running service accepted it. The lab broke nginx, OpenSSH, sudo and Postfix configs in known ways and recorded what the validator said, what `systemctl reload` returned, and what the service actually served afterwards.

## Tested on

| System | Packages |
|---|---|
| Debian 13.8 (trixie) | nginx 1.26.3-3+deb13u10, openssh-server 1:10.0p1-7+deb13u4 (OpenSSH_10.0p2), sudo 1.9.16p2-3+deb13u5, postfix 3.10.13-0+deb13u1, systemd 257.13-1~deb13u1 |
| AlmaLinux 9.9 | nginx 1.20.1-32.el9_9.2.alma.2, openssh-server 9.9p1-17.el9_9.alma.1, sudo 1.9.17p2-4.el9_9.3, postfix 3.5.25-3.el9_8, systemd 252-79.el9_9.1.alma.1 |

Both in containers booted with systemd as PID 1 (`podman run --systemd=always --rootfs ... /sbin/init`), December 2026.

## Files

| File | What it is |
|---|---|
| `safe-apply.sh` | The wrapper from the article: back up the target, install the new file, validate, reload, check the reload took effect and the service is healthy; restore the backup on any failure. Exit codes: 2 validator or copy failed, 3 reload failed, 4 service not running, 5 nginx kept its old workers, 6 health check failed, 7 the rollback could not copy the backup back (nothing reloaded, restore by hand), 64-66 usage errors. |
| `tests/test-restore-failure.sh` | Regression run on both stands (bind conflict, missing root, good change, symlinked target, bad arguments) plus a rollback whose backup is gone, which must end with exit 7. |
| `tests/test-safe-apply.sh` | Runs `safe-apply.sh` against a bad `bind` listen, a missing root, a good change, an sshd `ListenAddress` that does not exist, and a Postfix size limit. Needs the matrices below to have run first (they create the baseline configs and the test key). |
| `lab/setup-env.sh` | Builds the two root filesystems (debootstrap and `dnf --installroot`). |
| `lab/nginx-matrix.sh` | 18 broken nginx edits: validator, `systemctl reload`, `nginx -s reload`, which revision serves, new error.log lines. |
| `lab/sshd-matrix.sh` | sshd drop-in mistakes: `sshd -t`, `sshd -T -C`, reload, a real key login. |
| `lab/sudoers-matrix.sh` | `visudo -c` against the sudoers cases our [sudoers article](https://hostry.com/blog/ai-agent-ssh-access-sudoers-allowlist/) does not cover: ignored drop-in names, file mode and owner, strict mode, a missing include. |
| `lab/postfix-matrix.sh`, `lab/postfix-noreload.sh` | Bad main.cf/master.cf edits: `postfix check`, `postconf -n` warnings, reload, a real SMTP dialogue; and whether a main.cf edit reaches new smtpd processes without any reload. |
| `lab/nginx-t-bind.sh`, `lab/nginx-async.sh` | Why `nginx -t` passes a bind conflict and why `systemctl reload` returns before workers change. |
| `lab/ssh-reload-rc.sh`, `lab/sshd-autorestart.sh`, `lab/sshd-session.sh` | What `systemctl reload` returns when `sshd -t` passes but `ListenAddress` cannot bind; whether AlmaLinux's `Restart=on-failure` brings sshd back after a bad reload; whether an open session survives a dead listener. |

The lab and test scripts expect to live in `/root/lab` inside the booted container (copy the folder there; `safe-apply.sh` too). The test user `deploy` and its password in `lab/sshd-matrix.sh` exist only inside the disposable lab containers.
