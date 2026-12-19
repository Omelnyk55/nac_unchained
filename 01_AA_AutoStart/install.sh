#!/bin/sh
# ============================================================================
# NAC UNCHAINED - 01 AA AutoStart - installer
# Run as root ON THE NAC, from the copied NAC_UNCHAINED folder:
#     sh 01_AA_AutoStart/install.sh
# Safe to run again (update / repair). Keeps your edited config.
# Independent of every other NAC UNCHAINED feature. No reboot needed
# (the option --no-reboot is accepted for install-all.sh and ignored).
# NACU_ROOT is only for tests on a PC (empty on the NAC).
# ============================================================================
R=${NACU_ROOT:-}
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/.." && pwd)
BASE=$R/opt/nac-unchained
FEAT=$BASE/features/01-aa-autostart
BKP=$BASE/backup/01-aa-autostart

say() { echo "[NAC UNCHAINED/01] $*"; }
die() { echo "[NAC UNCHAINED/01] ERROR: $*" >&2; exit 1; }

[ -n "$R" ] || [ "$(id -u)" = 0 ] || die "run as root"
[ -f "$HERE/payload/aa-connect.sh" ] || die "payload/ not found next to install.sh"
[ -f "$ROOT/_framework/install-framework.sh" ] || die "_framework/ not found - copy the whole NAC_UNCHAINED folder"

# which firmware this NAC runs: shown, and the yes asked (run by install-all.sh: only checked against
# the version that got the yes there) - _framework/fw-detect.sh. Nothing is written before this.
[ -f "$ROOT/_framework/fw-detect.sh" ] || die "_framework/fw-detect.sh not found - copy the whole current NAC_UNCHAINED folder"
. "$ROOT/_framework/fw-detect.sh"
fw_confirm 01 "$ROOT" 01 || exit 1

# ---- 1. framework (shared by every NAC UNCHAINED feature; also remounts / rw) --
sh "$ROOT/_framework/install-framework.sh" || die "framework install failed"

# ---- 2. feature files -----------------------------------------------------------
mkdir -p "$FEAT"
for f in "$HERE"/payload/*; do
    n=$(basename "$f")
    if [ "$n" = "config" ] && [ -f "$FEAT/config" ]; then
        say "keeping your existing $FEAT/config"
        continue
    fi
    cp "$f" "$FEAT/$n"
    sed -i 's/\r$//' "$FEAT/$n"      # Windows line endings break shell scripts
done
chmod 755 "$FEAT/aa-connect.sh" "$FEAT/feature-apply.sh"
rm -f "$FEAT/DISABLED"
say "feature files copied to $FEAT"

# ---- 3. the previous fix does the same job - retire it so both don't fire --------
if [ -f "$R/etc/udev/rules.d/90-aa-autoconnect.rules" ]; then
    say "previous fix found (90-aa-autoconnect.rules): backing it up and removing it"
    mkdir -p "$BKP/vendor-aa-autoconnect"
    cp "$R/etc/udev/rules.d/90-aa-autoconnect.rules" "$BKP/vendor-aa-autoconnect/"
    [ -d "$R/opt/aa-autoconnect" ] && cp -r "$R/opt/aa-autoconnect" "$BKP/vendor-aa-autoconnect/"
    rm -f "$R/etc/udev/rules.d/90-aa-autoconnect.rules"
fi

# ---- 4. put the hooks into /etc and reload --------------------------------------
sh "$FEAT/feature-apply.sh"
systemctl daemon-reload
udevadm control --reload
sync

say "done."
say "test : unplug and re-plug the phone, Android Auto should start by itself"
say "check: sh $FEAT/aa-connect.sh --scan"
say "log  : cat /tmp/nacu-aa-connect.log"
