#!/bin/bash
# Alma 9: sshd.service has Restart=on-failure, RestartSec=42s. Does it come back after a bad reload?
echo 'PermitRootLogn no' > /etc/ssh/sshd_config.d/40-lab.conf
systemctl reload sshd 2>/dev/null; echo "reload exit=$?"
for t in 1 30 50; do sleep $((t==1?1:(t==30?29:20))); echo "t+${t}s: $(systemctl is-active sshd) NRestarts=$(systemctl show -p NRestarts --value sshd) listening22=$(ss -Htln | grep -c ':22 ')"; done
journalctl -u sshd --since -60s -o cat --no-pager | grep -E 'Scheduled restart|terminating|Failed' | tail -4
rm -f /etc/ssh/sshd_config.d/40-lab.conf; systemctl restart sshd; echo "restored: $(systemctl is-active sshd)"
