#!/bin/sh
# ============================================================================
# NAC UNCHAINED - 03 True fullscreen - uninstaller
# Run as root ON THE NAC:   sh 03_True_Fullscreen/uninstall.sh [--no-reboot]
# Undoes only this feature, at the same small scale it was applied: our bytes
# in the Android Auto and CarPlay programs, our block in the side panel QML,
# our cfg and watcher.
# Other NAC UNCHAINED features keep working (changes they made in the same
# files stay). Also cleans up versions 1 and 2.
# The shared framework goes too only when no feature is left.
# Needs a reboot at the end (--no-reboot: do not ask, used by uninstall-all.sh).
# NACU_ROOT is only for tests on a PC (empty on the NAC).
# ============================================================================
R=${NACU_ROOT:-}
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/.." && pwd)
BASE=$R/opt/nac-unchained
FEAT=$BASE/features/03-fullscreen
ASK=1; [ "$1" = "--no-reboot" ] && ASK=0
say() { echo "[NAC UNCHAINED/03] $*"; }

[ -n "$R" ] || [ "$(id -u)" = 0 ] || { echo "run as root" >&2; exit 1; }
mount -o remount,rw /

rc=0
if [ -f "$FEAT/feature-apply.sh" ]; then
    touch "$FEAT/DISABLED"
    sh "$FEAT/feature-apply.sh"; rc=$?   # undoes every part, only our own changes
    sh "$FEAT/feature-apply.sh" --status
fi
if [ "$rc" != 0 ]; then
    # keep the feature (marked DISABLED): the boot hook retries the undo at every
    # start, and running this uninstaller again finishes the job
    systemctl daemon-reload
    sync
    say "!! NOT everything could be undone - see the lines with !! above."
    say "!! The feature stays registered as DISABLED: the NAC retries the undo at every boot."
    say "!! Send this whole output; run this uninstaller again to finish."
    exit 1
fi
rm -rf "$FEAT"
say "feature removed (emergency copies kept in $BASE/backup/03-fullscreen)"

if [ -f "$ROOT/_framework/uninstall-framework.sh" ]; then
    sh "$ROOT/_framework/uninstall-framework.sh"
elif [ -z "$(ls -A "$BASE/features" 2>/dev/null)" ]; then
    rm -f "$R/etc/systemd/system/basic.target.wants/nac-unchained.service" "$R/etc/systemd/system/nac-unchained.service" "$BASE/boot-apply.sh"
    say "no NAC UNCHAINED feature left - framework removed"
fi
systemctl daemon-reload
sync

[ "$ASK" = 1 ] || exit 0
printf "[NAC UNCHAINED/03] Reboot the NAC now? [y/N] "
read -r a
# over telnet the answer may arrive as "y" + carriage return: anything that starts with y counts
case "$a" in [yY]*) say "rebooting..."; sync; reboot ;; esac
exit 0
