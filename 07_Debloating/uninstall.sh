#!/bin/sh
# ============================================================================
# NAC UNCHAINED - 07 Debloating - uninstaller (version 1, 22.11)
# Run as root ON THE NAC:   sh 07_Debloating/uninstall.sh [--no-reboot]
# Removes only this feature's own files: our drop-ins next to the six stock
# "thermometer" units and next to CeaService (and the drop-in folders this
# feature made, when nothing else is in them), our unit nacu-dlt-levels.service
# and its link, /opt/nac-unchained/features/07-debloat. If our DLT unit runs,
# the contexts go back to the default level at once. No stock file is touched
# by 07, so after the reboot the NAC is as before it. Other NAC UNCHAINED
# features keep working. The shared framework goes too only when no feature is
# left. The six services start again, and CeaService uses the stock top again,
# with the reboot (--no-reboot: do not ask, used by uninstall-all.sh).
# Check afterwards (read-only): sh 07_Debloating/check-clean.sh
# NACU_ROOT is only for tests on a PC (empty on the NAC).
# ============================================================================
R=${NACU_ROOT:-}
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/.." && pwd)
BASE=$R/opt/nac-unchained
FEAT=$BASE/features/07-debloat
ASK=1; [ "$1" = "--no-reboot" ] && ASK=0
say() { echo "[NAC UNCHAINED/07] $*"; }

[ -n "$R" ] || [ "$(id -u)" = 0 ] || { echo "run as root" >&2; exit 1; }
mount -o remount,rw /

# a damaged installation (no feature-apply.sh there): undo with the scripts of this folder
for s in feature-apply.sh dlt-levels.sh; do
    if [ ! -f "$FEAT/$s" ]; then
        mkdir -p "$FEAT" && cp "$HERE/payload/$s" "$FEAT/$s" && sed -i 's/\r$//' "$FEAT/$s"
    fi
done
touch "$FEAT/DISABLED"
sh "$FEAT/feature-apply.sh"; rc=$?        # removes our files from /etc, our unit stops
sh "$FEAT/feature-apply.sh" --status
if [ "$rc" != 0 ]; then
    # keep the feature (marked DISABLED): the boot hook retries the undo at every
    # start, and running this uninstaller again finishes the job
    systemctl daemon-reload
    sync
    say "!! NOT everything could be undone - see the lines with !! above."
    say "!! The feature stays registered as DISABLED: the NAC retries the undo at every boot."
    exit 1
fi
rm -rf "$FEAT"
say "feature removed"

if [ -f "$ROOT/_framework/uninstall-framework.sh" ]; then
    sh "$ROOT/_framework/uninstall-framework.sh"
elif [ -z "$(ls -A "$BASE/features" 2>/dev/null)" ]; then
    rm -f "$R/etc/systemd/system/basic.target.wants/nac-unchained.service" "$R/etc/systemd/system/nac-unchained.service" "$BASE/boot-apply.sh"
    say "no NAC UNCHAINED feature left - framework removed"
fi
systemctl daemon-reload
sync
say "the six services start again, and CeaService uses the stock top again, with the next reboot"

[ "$ASK" = 1 ] || exit 0
printf "[NAC UNCHAINED/07] Reboot the NAC now? [y/N] "
read -r a
# over telnet the answer may arrive as "y" + carriage return: anything that starts with y counts
case "$a" in [yY]*) say "rebooting..."; sync; reboot ;; esac
exit 0
