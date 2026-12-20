# Port knocking for SSH: knockd, nftables and fwknop

Files for the Hostry Labs article https://hostry.com/blog/mighty-securing-your-server-with-port-knocking/

Reproduced with knockd 0.8 and nftables 1.1.3 on Debian 13, nftables 1.0.9 on Ubuntu 24.04 and nftables 1.1.6 on Ubuntu 26.04 (systemd containers, IPv4 only), and fwknop 2.6.11 / 2.6.10.

| File | What it is |
|---|---|
| nftables-base.nft | Ruleset: SSH closed except for addresses in the ssh_allow4/ssh_allow6 sets (elements expire) |
| knockd.conf | knockd 0.8 adding the knocking address to ssh_allow4 for 30 s |
| knockd-onetime.conf | One-time sequences variant (replaces the fixed door; read the article about refilling) |
| knockd-v4v6.conf | IPv4 + IPv6 variant (IPv6 untested here) |
| knockd-restart.conf | systemd drop-in: Restart=on-failure for knockd.service |
| nftables-pure-knock.nft | Knocking with nftables alone, no daemon |
| nftables-fwknop.nft | Ruleset for fwknop SPA (UDP 62201 accepted, ssh_allow4 set) |
| fwknop-access.conf | /etc/fwknop/access.conf with key placeholders |
| nft-safe-apply.sh | Applies a ruleset with `nft -c` first and a timed rollback |

The example knock sequences are examples: pick your own ports. Apply firewall changes with the rollback script and keep a second session open.
