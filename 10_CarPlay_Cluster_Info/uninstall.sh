#!/bin/sh
# ============================================================================
# NAC UNCHAINED - 10 CarPlay track on the cluster - uninstaller (version 2)
# Run as root ON THE NAC:   sh 10_CarPlay_Cluster_Info/uninstall.sh [--no-reboot]
# Undoes only this feature, at the same small scale it was applied: our bytes
# at our 4 places. Other NAC UNCHAINED features keep working.
# When the feature folder on the NAC is gone, our places are still put back
# from this copy of the feature (feature-apply.sh --undo).
# The shared framework goes too only when no feature is left.
# Needs a reboot at the end (--no-reboot: do not ask, used by uninstall-all.sh).
# Made after the uninstaller of feature 03 (version 3.11).
# NACU_ROOT is only for tests on a PC (empty on the NAC).
# ============================================================================
R=${NACU_ROOT:-}
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/.." && pwd)
BASE=$R/opt/nac-unchained
FEAT=$BASE/features/10-carplay-cluster-info
ASK=1; [ "$1" = "--no-reboot" ] && ASK=0
say() { echo "[NAC UNCHAINED/10] $*"; }

[ -n "$R" ] || [ "$(id -u)" = 0 ] || { echo "run as root" >&2; exit 1; }
mount -o remount,rw /

rc=0
if [ -f "$FEAT/feature-apply.sh" ]; then
    touch "$FEAT/DISABLED"
    sh "$FEAT/feature-apply.sh"; rc=$?   # undoes our places only
    sh "$FEAT/feature-apply.sh" --status
elif [ -f "$HERE/payload/feature-apply.sh" ]; then
    say "the feature folder is not on this NAC - putting our places back from this copy"
    sh "$HERE/payload/feature-apply.sh" --undo; rc=$?
    sh "$HERE/payload/feature-apply.sh" --status
fi
if [ "$rc" != 0 ]; then
    # keep the feature (marked DISABLED): the boot hook retries the undo at every
    # start, and running this uninstaller again finishes the job
    sync
    say "!! NOT everything could be undone - see the lines with !! above."
    [ -d "$FEAT" ] && say "!! The feature stays registered as DISABLED: the NAC retries the undo at every boot."
    say "!! Send this whole output; run this uninstaller again to finish."
    exit 1
fi
rm -rf "$FEAT"
say "feature removed (emergency copies kept in $BASE/backup/10-carplay-cluster-info)"

if [ -f "$ROOT/_framework/uninstall-framework.sh" ]; then
    sh "$ROOT/_framework/uninstall-framework.sh"
elif [ -z "$(ls -A "$BASE/features" 2>/dev/null)" ]; then
    rm -f "$R/etc/systemd/system/basic.target.wants/nac-unchained.service" "$R/etc/systemd/system/nac-unchained.service" "$BASE/boot-apply.sh"
    say "no NAC UNCHAINED feature left - framework removed"
fi
systemctl daemon-reload
sync

[ "$ASK" = 1 ] || exit 0
printf "[NAC UNCHAINED/10] Reboot the NAC now? [y/N] "
read -r a
# over telnet the answer may arrive as "y" + carriage return: anything that starts with y counts
case "$a" in [yY]*) say "rebooting..."; sync; reboot ;; esac
exit 0
