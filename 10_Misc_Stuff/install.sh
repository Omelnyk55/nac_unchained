#!/bin/sh
# ============================================================================
# NAC UNCHAINED - 10 Misc stuff - installer (version 1)
# Run as root ON THE NAC, from the copied NAC_UNCHAINED folder:
#     sh 10_Misc_Stuff/install.sh [--reset] [--no-reboot]
# Small improvements, each with its own switch in
# /opt/nac-unchained/features/10-misc-stuff/config. ALL ARE OFF at first: after
# the installation nothing has changed until you switch something on there.
# Safe to run again. Keeps your edited config unless --reset.
# Independent of every other NAC UNCHAINED feature.
# --no-reboot: do not ask for a reboot at the end (used by install-all.sh).
# NACU_ROOT is only for tests on a PC (empty on the NAC).
# ============================================================================
R=${NACU_ROOT:-}
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/.." && pwd)
FEAT=$R/opt/nac-unchained/features/10-misc-stuff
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

# which firmware this NAC runs: shown, and the yes asked (run by install-all.sh: only checked against
# the version that got the yes there) - _framework/fw-detect.sh. Nothing is written before this.
[ -f "$ROOT/_framework/fw-detect.sh" ] || die "_framework/fw-detect.sh not found - copy the whole current NAC_UNCHAINED folder"
. "$ROOT/_framework/fw-detect.sh"
fw_confirm 10 "$ROOT" 10 || exit 1

sh "$ROOT/_framework/install-framework.sh" || die "framework install failed"

mkdir -p "$FEAT" || die "cannot make $FEAT"
for f in "$HERE"/payload/*; do
    n=$(basename "$f")
    if [ "$n" = config ] && [ -f "$FEAT/config" ] && [ "$RESET" = 0 ]; then
        if grep -q '^CONFIG_VERSION=1' "$FEAT/config"; then
            say "keeping your existing $FEAT/config (use --reset to overwrite)"; continue
        fi
        say "your $FEAT/config is from another version - replacing it"
    fi
    # into a file next to it, then swapped in: half a script must never run at the next boot
    # (compared: the NAC's sed does not report a write that failed on a full disk)
    to=${FEAT:?}/$n
    cp "$f" "$to.new" && sed -i 's/\r$//' "$to.new" && sed 's/\r$//' "$f" | cmp -s - "$to.new" && mv -f "$to.new" "$to" ||
        { rm -f "$to.new"; die "cannot copy $n (no room in /opt?)"; }
done
chmod 755 "$FEAT/feature-apply.sh"
rm -f "$FEAT/DISABLED"
say "feature files copied to $FEAT"

sh "$FEAT/feature-apply.sh"; rc=$?
systemctl daemon-reload
sync
sh "$FEAT/feature-apply.sh" --status

if [ "$rc" != 0 ]; then
    say "!! NOT INSTALLED COMPLETELY - see the lines with !! above."
    say "!! What failed was left as it was; a reboot does not help it."
    say "!! Send this whole output. Undo the rest: sh 10_Misc_Stuff/uninstall.sh"
    exit 1
fi
say "done. The switches are in $FEAT/config - all off at first."
say "after a change there: sh $FEAT/feature-apply.sh   and a REBOOT"
say "undo: sh 10_Misc_Stuff/uninstall.sh"
[ "$ASK" = 1 ] || exit 0
printf "[NAC UNCHAINED/10] Reboot the NAC now? [y/N] "
read -r a
# over telnet the answer may arrive as "y" + carriage return: anything that starts with y counts
case "$a" in [yY]*) say "rebooting..."; sync; reboot ;; esac
exit 0
