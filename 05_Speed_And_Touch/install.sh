#!/bin/sh
# ============================================================================
# NAC UNCHAINED - 05 Speed and touch - installer (version 2: + Android Auto at 60)
# Run as root ON THE NAC, from the copied NAC_UNCHAINED folder:
#     sh 05_Speed_And_Touch/install.sh [--reset] [--no-reboot]
# What it does (switches in /opt/nac-unchained/features/05-speed-touch/config):
#  - FULL_FRAME_RATE: the NAC screen shows every refresh of its 49 Hz
#    instead of every 2nd (24.5 -> 49 pictures per second; Android Auto no
#    longer loses frames) - one line of the stock frame-rate script; at once;
#  - FAST_TOUCH: touches reach the NAC user interface without the touch
#    driver's 9-frame queue (90 ms -> at once with HOLD_FRAMES=0) - our relay
#    nacu05-touchd, our udev rule and unit; after a reboot;
#  - AA_60FPS: Android Auto asks the phone for 60 pictures per second
#    instead of 30 - one byte of /usr/lib/ovip/Android/libAndroidAutoAppLogic.so;
#    after a reboot.
# Safe to run again (update / repair), also over an older 05: the uninstaller
# always puts back the stock values (they are written in feature-apply.sh),
# not what was there before. Keeps your edited config unless --reset; a
# version 1 config keeps your values and gets the new switch AA_60FPS=1.
# Independent of every other NAC UNCHAINED feature, in any combination and
# order.
# Needs a reboot at the end for the touch part and Android Auto (--no-reboot:
# do not ask, used by install-all.sh).
# NACU_ROOT is only for tests on a PC (empty on the NAC).
# ============================================================================
R=${NACU_ROOT:-}
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/.." && pwd)
FEAT=$R/opt/nac-unchained/features/05-speed-touch
RESET=0; ASK=1
for a in "$@"; do
    case "$a" in
        --reset) RESET=1 ;;
        --no-reboot) ASK=0 ;;
    esac
done

say() { echo "[NAC UNCHAINED/05] $*"; }
die() { echo "[NAC UNCHAINED/05] ERROR: $*" >&2; exit 1; }

[ -n "$R" ] || [ "$(id -u)" = 0 ] || die "run as root"
[ -f "$HERE/payload/feature-apply.sh" ] || die "payload/ not found next to install.sh"
[ -f "$HERE/bin/nacu05-touchd" ] || die "bin/nacu05-touchd missing"
[ -f "$ROOT/_framework/install-framework.sh" ] || die "_framework/ not found - copy the whole NAC_UNCHAINED folder"

# which firmware this NAC runs: shown, and the yes asked (run by install-all.sh: only checked against
# the version that got the yes there) - _framework/fw-detect.sh. Nothing is written before this.
[ -f "$ROOT/_framework/fw-detect.sh" ] || die "_framework/fw-detect.sh not found - copy the whole current NAC_UNCHAINED folder"
. "$ROOT/_framework/fw-detect.sh"
fw_confirm 05 "$ROOT" 05 || exit 1

sh "$ROOT/_framework/install-framework.sh" || die "framework install failed"

mkdir -p "$FEAT" || die "cannot make $FEAT"
for f in "$HERE"/payload/*; do
    n=$(basename "$f")
    if [ "$n" = config ] && [ -f "$FEAT/config" ] && [ "$RESET" = 0 ]; then
        if grep -q '^CONFIG_VERSION=2' "$FEAT/config"; then
            say "keeping your existing $FEAT/config (use --reset to overwrite)"; continue
        fi
        if grep -q '^CONFIG_VERSION=1' "$FEAT/config"; then
            # version 1 (before Android Auto at 60): your values stay, the new switch is added
            sed -i 's/\r$//; s/^CONFIG_VERSION=1$/CONFIG_VERSION=2/' "$FEAT/config"
            grep -q '^AA_60FPS=' "$FEAT/config" ||
                { echo; sed -n '/^# Android Auto at 60/,$p' "$f" | sed 's/\r$//'; } >> "$FEAT/config"
            say "your $FEAT/config kept and updated to version 2: added AA_60FPS (use --reset to overwrite)"; continue
        fi
        say "your $FEAT/config is from another version - replacing it"
    fi
    cp "$f" "$FEAT/$n" || die "cannot copy $n"
    sed -i 's/\r$//' "$FEAT/$n"      # Windows line endings break shell scripts, units and rules
done
cp "$HERE/bin/nacu05-touchd" "$FEAT/nacu05-touchd.new" && mv -f "$FEAT/nacu05-touchd.new" "$FEAT/nacu05-touchd" ||
    die "cannot copy nacu05-touchd"
chmod 755 "$FEAT" "$FEAT/feature-apply.sh" "$FEAT/touchd-run.sh" "$FEAT/nacu05-touchd"
rm -f "$FEAT/DISABLED"
say "feature files copied to $FEAT"

sh "$FEAT/feature-apply.sh"; rc=$?
systemctl daemon-reload
udevadm control --reload 2>/dev/null
sync
sh "$FEAT/feature-apply.sh" --status

if [ "$rc" != 0 ]; then
    say "!! NOT INSTALLED COMPLETELY - see the lines with !! above (that part stays stock)."
    say "!! Send this whole output. Undo the rest: sh 05_Speed_And_Touch/uninstall.sh"
    exit 1
fi
say "done. The frame rate is full now; the fast touch and Android Auto at 60 start with the next REBOOT."
say "check after the reboot: sh /opt/nac-unchained/features/05-speed-touch/feature-apply.sh --status"
say "log of the touch relay: /tmp/nacu05-touchd.log; settings: $FEAT/config"
say "undo: sh 05_Speed_And_Touch/uninstall.sh"
[ "$ASK" = 1 ] || exit 0
printf "[NAC UNCHAINED/05] Reboot the NAC now? [y/N] "
read -r a
# over telnet the answer may arrive as "y" + carriage return: anything that starts with y counts
case "$a" in [yY]*) say "rebooting..."; sync; reboot ;; esac
exit 0
