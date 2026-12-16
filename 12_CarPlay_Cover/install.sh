#!/bin/sh
# ============================================================================
# NAC UNCHAINED - 12 CarPlay cover - installer (version 1)
# Run as root ON THE NAC, from the copied NAC_UNCHAINED folder:
#     sh 12_CarPlay_Cover/install.sh [--reset] [--no-reboot]
# Safe to run again. Independent of every other NAC UNCHAINED feature. It
# changes other files than feature 10 (CarPlay track text on the cluster), so
# the two work together, installed in any order; the cover on the cluster needs
# both. Two places in two files (ExportProtocol, libiap.so), each with its own
# switch in config.
# Refuses before anything is written when a place is not the known
# 44.07.33.32 one.
# Keeps your edited config in /opt/nac-unchained/features/12-carplay-cover
# unless you pass --reset.
# Needs a reboot at the end (--no-reboot: do not ask, used by install-all.sh).
# Made after the installer of feature 03 (version 3.11).
# NACU_ROOT is only for tests on a PC (empty on the NAC).
# ============================================================================
R=${NACU_ROOT:-}
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/.." && pwd)
FEAT=$R/opt/nac-unchained/features/12-carplay-cover
RESET=0; ASK=1
for a in "$@"; do
    case "$a" in
        --reset) RESET=1 ;;
        --no-reboot) ASK=0 ;;
    esac
done

say() { echo "[NAC UNCHAINED/12] $*"; }
die() { echo "[NAC UNCHAINED/12] ERROR: $*" >&2; exit 1; }

[ -n "$R" ] || [ "$(id -u)" = 0 ] || die "run as root"
[ -f "$HERE/payload/feature-apply.sh" ] || die "payload/ not found next to install.sh"
[ -f "$ROOT/_framework/install-framework.sh" ] || die "_framework/ not found - copy the whole NAC_UNCHAINED folder"
[ -f "$R/usr/bin/ExportProtocol" ] || die "ExportProtocol is not on this NAC"
[ -f "$R/usr/lib/libiap.so" ] || die "libiap.so is not on this NAC"

# before anything is written: are both places the known ones?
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
    say "!! Send this whole output. Undo the rest: sh 12_CarPlay_Cover/uninstall.sh"
    exit 1
fi
say "done. A REBOOT is needed: the cluster export service and the player load them at start-up."
say "after the reboot: change a track in CarPlay (another album) and look at the cluster and at the Music screen"
say "undo: sh 12_CarPlay_Cover/uninstall.sh"
[ "$ASK" = 1 ] || exit 0
printf "[NAC UNCHAINED/12] Reboot the NAC now? [y/N] "
read -r a
# over telnet the answer may arrive as "y" + carriage return: anything that starts with y counts
case "$a" in [yY]*) say "rebooting..."; sync; reboot ;; esac
exit 0
