#!/bin/sh
# Remove the fbvshift screen-centering watcher. Reboot afterwards to restore the
# factory timing. (A reboot alone also restores it, since the shift is runtime-only.)

mount -o remount,rw / 2>/dev/null || true
rm -f /etc/systemd/system/basic.target.wants/nacu-fbvshift.service
rm -f /etc/systemd/system/unfocussed.target.wants/nacu-fbvshift.service
rm -f /etc/systemd/system/nacu-fbvshift.service
rm -rf /Data/mnt-wt/fbvshift
sync

echo "=== removed. Reboot to restore the factory timing. ==="
