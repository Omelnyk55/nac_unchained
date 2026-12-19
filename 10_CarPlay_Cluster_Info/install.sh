#!/bin/sh
# ============================================================================
# NAC UNCHAINED - 10 CarPlay track on the cluster - installer (version 2)
# Run as root ON THE NAC, from the copied NAC_UNCHAINED folder:
#     sh 10_CarPlay_Cluster_Info/install.sh [--reset] [--no-reboot]
# Safe to run again; on a NAC that has version 1 it updates it in place (the
# one value that changed: CarPlay's export source 10 -> 3). Independent of every
# other NAC UNCHAINED feature: no other
# feature changes libMediaAppLogic.so.1.0.0 or ExportController.
# Refuses before anything is written when the 4 places are not the known
# 44.07.33.32 ones.
# Keeps your edited config in /opt/nac-unchained/features/10-carplay-cluster-info
# unless you pass --reset.
# Needs a reboot at the end (--no-reboot: do not ask, used by install-all.sh).
# Made after the installer of feature 03 (version 3.11).
# NACU_ROOT is only for tests on a PC (empty on the NAC).
# ============================================================================
R=${NACU_ROOT:-}
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/.." && pwd)
FEAT=$R/opt/nac-unchained/features/10-carplay-cluster-info
RESET=0; ASK=1
for a in "$@"; do
    case "$a" in
        --reset) RESET=1 ;;
        --no-reboot) ASK=0 ;;
    esac
done

say() { echo "[NAC UNCHAINED/10] $*"; }
die() { echo "[NAC UNCHAINED/10] ERROR: $*" >&2; exit 1; }

[ -n "$R" ] || [ "$(id -u)" = 0 ] || die "run as root"
[ -f "$HERE/payload/feature-apply.sh" ] || die "payload/ not found next to install.sh"
[ -f "$ROOT/_framework/install-framework.sh" ] || die "_framework/ not found - copy the whole NAC_UNCHAINED folder"
[ -f "$R/usr/lib/ovip/Media/libMediaAppLogic.so.1.0.0" ] || die "the media library is not on this NAC"
[ -f "$R/usr/bin/ExportController" ] || die "ExportController is not on this NAC"

# before anything is written: are the 4 places the known ones?
sh "$HERE/payload/feature-apply.sh" --check || die "nothing was changed: the places to patch are not the known 44.07.33.32 ones (other firmware, or another change there)"

sh "$ROOT/_framework/install-framework.sh" || die "framework install failed"

mkdir -p "$FEAT"
for f in "$HERE"/payload/*; do
    n=$(basename "$f")
    if [ "$n" = config ] && [ -f "$FEAT/config" ] && [ "$RESET" = 0 ]; then
        if grep -q '^CONFIG_VERSION=1' "$FEAT/config"; then
            say "keeping your existing $FEAT/config (use --reset to overwrite)"; continue
        fi
        say "your $FEAT/config is from another version - replacing it"
    fi
    cp "$f" "$FEAT/$n"
    sed -i 's/\r$//' "$FEAT/$n"
done
chmod 755 "$FEAT/feature-apply.sh"
rm -f "$FEAT/DISABLED"
say "feature files copied to $FEAT"

sh "$FEAT/feature-apply.sh"; rc=$?
sync
sh "$FEAT/feature-apply.sh" --status

if [ "$rc" != 0 ]; then
    say "!! NOT INSTALLED COMPLETELY - see the lines with !! above."
    say "!! What failed was left stock (unchanged); a reboot does not help it."
    say "!! Send this whole output. Undo the rest: sh 10_CarPlay_Cluster_Info/uninstall.sh"
    exit 1
fi
say "done. A REBOOT is needed: the patched program and library load at start-up."
say "after the reboot: play music in CarPlay and look at the media view of the cluster (it may be titled iPod)"
say "undo: sh 10_CarPlay_Cluster_Info/uninstall.sh"
[ "$ASK" = 1 ] || exit 0
printf "[NAC UNCHAINED/10] Reboot the NAC now? [y/N] "
read -r a
# over telnet the answer may arrive as "y" + carriage return: anything that starts with y counts
case "$a" in [yY]*) say "rebooting..."; sync; reboot ;; esac
exit 0
