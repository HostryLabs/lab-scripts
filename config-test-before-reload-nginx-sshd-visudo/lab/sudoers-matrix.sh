#!/bin/bash
# Runs inside the container. Only cases that post 3328 does not cover:
# ignored drop-in names, file mode/owner, strict mode, missing include.
D=/etc/sudoers.d
RULE='deploy ALL=(root) NOPASSWD: /usr/bin/id'
clean() { rm -f $D/90-lab* $D/91-lab*; }
show() { # $1 = label
  echo "### $1"; ls -l $D | grep -E 'lab' | sed 's/^/   /'
  echo "-- visudo -c:";    visudo -c 2>&1 | sed 's/^/   /';    echo "   exit=${PIPESTATUS[0]}"
  echo "-- visudo -c -s:"; visudo -c -s 2>&1 | sed 's/^/   /'; echo "   exit=${PIPESTATUS[0]}"
  echo "-- sudo -l -U deploy (rule lines):"; sudo -l -U deploy 2>&1 | grep -E 'NOPASSWD|not allowed|error|parse|syntax|warn|insecure|ignor' | sed 's/^/   /'
  echo "-- as deploy: sudo -n /usr/bin/id -u:"; su -s /bin/sh deploy -c 'sudo -n /usr/bin/id -u' 2>&1 | sed 's/^/   /'
  clean; echo; }
clean
echo "$RULE" > $D/90-lab; chmod 0440 $D/90-lab; show "control: 90-lab, 0440"
echo "$RULE" > $D/90-lab.conf; chmod 0440 $D/90-lab.conf; show "name with dot: 90-lab.conf"
echo "$RULE" > $D/90-lab~; chmod 0440 $D/90-lab~; show "name ending in ~: 90-lab~"
printf 'deploy ALL=(root) NOPASSWD /usr/bin/id\n' > $D/90-lab.conf; chmod 0440 $D/90-lab.conf; show "SYNTAX ERROR inside ignored 90-lab.conf"
echo "$RULE" > $D/90-lab; chmod 0644 $D/90-lab; show "mode 0644"
echo "$RULE" > $D/90-lab; chmod 0666 $D/90-lab; show "mode 0666 (world-writable)"
echo "$RULE" > $D/90-lab; chmod 0440 $D/90-lab; chown deploy:deploy $D/90-lab; show "owner deploy:deploy"
printf 'deploy ALL=(root) NOPASSWD: LAB_CMDS\n' > $D/90-lab; chmod 0440 $D/90-lab; show "undefined Cmnd_Alias LAB_CMDS"
printf 'Cmnd_Alias LAB_UNUSED = /usr/bin/id\n%s\n' "$RULE" > $D/90-lab; chmod 0440 $D/90-lab; show "unused Cmnd_Alias"
printf '@include /etc/sudoers.lab-missing\n%s\n' "$RULE" > $D/90-lab; chmod 0440 $D/90-lab; show "@include of a missing file"
printf '%s\n' "$RULE" > $D/90-lab; printf 'deploy ALL=(root) PASSWD: ALL\n' > $D/91-lab; chmod 0440 $D/90-lab $D/91-lab; show "later file overrides NOPASSWD (last match wins)"
