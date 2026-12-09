#!/bin/sh
# initqueue finished hook. The initqueue keeps looping, so the udev settled hooks of dracut (lvm_scan, crypt-run-generator) run,
# until Ansible is done and wrote /tmp/ansible-finished.
[ -f /tmp/ansible-finished ] && exit 0

# /run/incubator-storage-ready is touched on every loop while dracut has nothing left to do for the storage: no settled hook
# waits, no passphrase is asked, udev is idle. A stale file (older than a few seconds) means the loop is busy or blocked.
# (the settled hooks that dracut modules install have a number in front of their name, the ones udev queues have not)
if ls "${hookdir:-/lib/dracut/hooks}"/initqueue/settled/ 2> /dev/null | grep -qv '^[0-9][0-9]-' \
  || ls /run/systemd/ask-password/ask.* > /dev/null 2>&1 \
  || ! udevadm settle --timeout=0 > /dev/null 2>&1; then
  rm -f /run/incubator-storage-ready
else
  : > /run/incubator-storage-ready
fi

# no awk: the initramfs of version 8 has none
read -r now _ < /proc/uptime
now=${now%.*}
last=$(cat /run/incubator-last-msg 2>/dev/null || echo 0)
if [ $((now - last)) -ge 5 ]; then
  echo "$now" > /run/incubator-last-msg
  MSG=$(cat /tmp/message 2>/dev/null)
  echo "$(date -u -d @"$now" +'%T'): Waiting for Ansible; $MSG" > /dev/console
fi
exit 1
