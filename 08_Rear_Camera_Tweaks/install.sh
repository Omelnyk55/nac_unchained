#!/bin/sh
# ============================================================================
# NAC UNCHAINED - 08 Rear Camera Tweaks - installer (version 1, 08.12.2026)
# Run as root ON THE NAC, from the copied NAC_UNCHAINED folder:
#     sh 08_Rear_Camera_Tweaks/install.sh [--reset] [--no-reboot]
# What it does (firmware 44.07.33.32): the rear camera picture is drawn by our
# programs inside parkaid, the NAC's parking aid program that draws the camera
# screen:
#  - the views drawn at the size they are shown at, with a smooth (bilinear)
#    filter - no small picture stretched up;
#  - the camera on the whole wide screen (full=1): the main view 1539 points wide
#    instead of 819, with the sensor panel next to it - with our QML of the camera
#    screen (DRIVE_0158SkinLogic.qml) for that boot;
#  - about 25 frames a second on the whole screen (the stock view: 29.5 on its
#    small part of it).
# What it looks like is set by WORDS in the config
# (/opt/nac-unchained/features/08-rear-camera/config) - the words of the bench
# probe cam-try.sh; a change takes effect with the next reboot.
# How: our library is in parkaid's shared LD_PRELOAD list; at every boot our unit
# writes its switch (and lays our QML over the stock one for that boot) before
# parkaid starts - only when every check passes. Without the switch the library
# changes nothing. No stock file is ever written. Uninstalling and a reboot bring
# the NAC back to stock.
# Before it switches anything on, it checks the payload (MD5) and the stock files
# of this NAC (parkaid's five files, the camera screen's QML).
# A guard switches 08 off by itself after 3 boots in a row that were not
# confirmed, or after 2 failures of parkaid / DriveApplication on one boot.
# Safe to run again (update / repair). Keeps your edited config unless --reset;
# clears the guard (a new try).
# Independent of every other NAC UNCHAINED feature, in any combination and order:
# only files with our own names are added (our part of the shared LD_PRELOAD list
# of parkaid, two units and their links in the stock oip-cpi-mandatory.target.wants,
# /opt/nac-unchained/features/08-rear-camera).
# Needs a reboot at the end (--no-reboot: do not ask, used by install-all.sh): our
# library gets into parkaid only when parkaid starts, our QML only at boot.
# NACU_ROOT / NACU_TMP are only for tests on a PC (empty on the NAC).
# ============================================================================
R=${NACU_ROOT:-}
T=${NACU_TMP:-/tmp}
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/.." && pwd)
ID=08-rear-camera
FEAT=$R/opt/nac-unchained/features/$ID
PL=$HERE/payload
SYSD=$R/etc/systemd/system
QPATH=/mnt/mmc_ovip/media/datastore/ui/HMIApplications/Vehicle/DriveHMILib/qml/DriveHMILib/DRIVE_0158SkinLogic.qml
TEXT="feature-apply.sh camera-boot.sh nacu08-camera.service nacu08-guard.service DRIVE_0158SkinLogic.qml stock.md5"
RESET=0; ASK=1
for a in "$@"; do
    case "$a" in
        --reset) RESET=1 ;;
        --no-reboot) ASK=0 ;;
    esac
done

say() { echo "[NAC UNCHAINED/08] $*"; }
die() { echo "[NAC UNCHAINED/08] ERROR: $*" >&2; exit 1; }
md5() { { md5sum < "$1"; } 2>/dev/null | cut -c1-32; }
md5t() { sed 's/\r$//' "$1" 2>/dev/null | md5sum | cut -c1-32; }     # a text file, without CR line ends
listed() { awk -v n="$2" '$2 == n { print $1; exit }' "$1" 2>/dev/null; }
bound() { awk -v p="$QPATH" '$5 == p { f = 1 } END { exit !f }' "$R/proc/self/mountinfo" 2>/dev/null; }

[ -n "$R" ] || [ "$(id -u)" = 0 ] || die "run as root"
for f in $TEXT config payload.md5; do
    [ -f "$PL/$f" ] || die "payload/$f not found next to install.sh - copy the whole folder"
done
[ -f "$HERE/bin/libnacu08cam.so" ] || die "bin/libnacu08cam.so missing"
[ -f "$ROOT/_framework/install-framework.sh" ] && [ -f "$ROOT/_framework/preload-sync.sh" ] ||
    die "_framework/ (with preload-sync.sh) not found - copy the whole NAC_UNCHAINED folder"
grep -q 'preload-order' "$ROOT/_framework/preload-sync.sh" ||
    die "_framework/preload-sync.sh is older than its version 2 - copy the whole current NAC_UNCHAINED folder"

# ---- 1. the payload as built (FTP in ASCII mode breaks binaries) --------------------
for f in $TEXT config; do
    want=$(listed "$PL/payload.md5" "$f"); got=$(md5t "$PL/$f")
    [ -n "$want" ] && [ "$got" = "$want" ] ||
        die "payload/$f is not as built (MD5 $got, expected $want) - copy the folder again. Nothing installed."
done
want=$(listed "$PL/payload.md5" libnacu08cam.so); got=$(md5 "$HERE/bin/libnacu08cam.so")
[ -n "$want" ] && [ "$got" = "$want" ] ||
    die "bin/libnacu08cam.so is not as built (MD5 $got, expected $want) - copy the folder again (FTP: binary mode). Nothing installed."

# ---- 2. a bench probe of 08 that still runs would fight with the feature until the reboot
for td in "$R/run/systemd/system/ovip-parking-aid.service.d/zzz-nacu08-cam.conf" "$T/libnacu08cam.so" "$T/nacu08-qml"; do
    [ -e "$td" ] || continue
    say "!! the bench probe of 08 is running (${td##*/}) - stop it first (sh cam-try.sh stop, the camera off) or reboot the NAC. Nothing was changed."
    exit 1
done

# ---- 3. the NAC this feature was made for (firmware 44.07.33.32) ---------------------
[ -f "$SYSD/ovip-parking-aid.service" ] || die "parkaid's unit (ovip-parking-aid.service) not found on this NAC"
[ -f "$SYSD/ovip-sys-veh-drive-app.service" ] || die "DriveApplication's unit (ovip-sys-veh-drive-app.service) not found on this NAC"
[ -d "$SYSD/oip-cpi-mandatory.target.wants" ] || die "$SYSD/oip-cpi-mandatory.target.wants not found on this NAC"
while read -r s f; do
    [ -n "$f" ] || continue
    if [ "$f" = "$QPATH" ] && bound; then
        if [ -f "$R/run/nacu08/applied" ]; then
            say "08 is active on this boot: the camera screen's QML is ours until the reboot (the stock one was checked at boot)"
            continue
        fi
        die "the camera screen's QML ($QPATH) is a mount point, not of 08 - a bench probe? sh cam-try.sh stop (the camera off) or reboot. Nothing installed."
    fi
    [ "$(md5 "$R$f")" = "$s" ] || die "$f of this NAC is not the one of firmware 44.07.33.32 - nothing installed"
done < "$PL/stock.md5"

# ---- 4. the framework and our files (never written into a file that may be in use:
#      a new file and mv - parkaid keeps the library it has, the boot's mount the QML) ---
sh "$ROOT/_framework/install-framework.sh" || die "framework install failed"
mkdir -p "$FEAT/state" || die "cannot make $FEAT"
# off from here until everything is copied and checked: if anything below fails, the
# framework's boot hook finds the feature DISABLED and switches nothing of it on
touch "$FEAT/DISABLED" || die "cannot write in $FEAT"
die() { echo "[NAC UNCHAINED/08] ERROR: $* - 08 stays switched off (DISABLED); run install.sh again or uninstall.sh" >&2; exit 1; }
for f in $TEXT payload.md5; do
    cp "$PL/$f" "$FEAT/$f.nacu08-new" && sed -i 's/\r$//' "$FEAT/$f.nacu08-new" && mv -f "$FEAT/$f.nacu08-new" "$FEAT/$f" ||
        { rm -f "$FEAT/$f.nacu08-new"; die "cannot copy $f"; }
done
if [ -f "$FEAT/config" ] && [ "$RESET" = 0 ] && tr -d '\r' < "$FEAT/config" | grep -q '^CONFIG_VERSION=1$'; then
    say "keeping your existing $FEAT/config (use --reset to overwrite)"
else
    [ -f "$FEAT/config" ] && [ "$RESET" = 0 ] && say "your $FEAT/config is from another version - replacing it"
    cp "$PL/config" "$FEAT/config.nacu08-new" && sed -i 's/\r$//' "$FEAT/config.nacu08-new" && mv -f "$FEAT/config.nacu08-new" "$FEAT/config" ||
        { rm -f "$FEAT/config.nacu08-new"; die "cannot copy config"; }
fi
cp "$HERE/bin/libnacu08cam.so" "$FEAT/libnacu08cam.so.nacu08-new" && mv -f "$FEAT/libnacu08cam.so.nacu08-new" "$FEAT/libnacu08cam.so" ||
    { rm -f "$FEAT/libnacu08cam.so.nacu08-new"; die "cannot copy libnacu08cam.so"; }
# parkaid (user stdOVIPuser) reads our library, DriveApplication our QML
chmod 755 "$FEAT" "$FEAT/state" "$FEAT/feature-apply.sh" "$FEAT/camera-boot.sh"
chmod 644 "$FEAT/libnacu08cam.so" "$FEAT/DRIVE_0158SkinLogic.qml" "$FEAT/config" "$FEAT/nacu08-camera.service" "$FEAT/nacu08-guard.service" \
    "$FEAT/stock.md5" "$FEAT/payload.md5"
# the copies, checked where they lie (the boot checks them the same way)
for f in $TEXT libnacu08cam.so; do
    [ "$(md5 "$FEAT/$f")" = "$(listed "$FEAT/payload.md5" "$f")" ] || die "$FEAT/$f is not as built after the copy (space on /opt?)"
done
rm -f "$FEAT/parkaid-verified"                         # parkaid's files checked again with this payload's list
rm -f "$FEAT/state/pending" "$FEAT/state/tripped"      # a new try, also after the guard
sync
say "feature files copied to $FEAT"

# ---- 5. switched on: our units start at the next boot ----------------------------
rm -f "$FEAT/DISABLED"
sh "$FEAT/feature-apply.sh"; rc=$?
systemctl daemon-reload
sync
sh "$FEAT/feature-apply.sh" --status

if [ "$rc" != 0 ]; then
    say "!! NOT INSTALLED COMPLETELY - see the lines with !! above."
    say "!! Send this whole output. Undo the rest: sh 08_Rear_Camera_Tweaks/uninstall.sh"
    exit 1
fi
say "done. A REBOOT is needed: at the next boot our unit switches our library in parkaid on (and lays"
say "our QML of the camera screen over the stock one) before parkaid starts; nothing has changed before."
say "after the reboot: reverse gear - the rear camera on the whole screen (WORDS in the config)."
say "status: sh /opt/nac-unchained/features/$ID/feature-apply.sh --status"
say "Logs: /tmp/nacu08-boot.log (the boot and the guard), /tmp/nacu08-cam.log (the library); a line per boot: $FEAT/state/boots.log"
say "undo: sh 08_Rear_Camera_Tweaks/uninstall.sh"
[ "$ASK" = 1 ] || exit 0
printf "[NAC UNCHAINED/08] Reboot the NAC now? [y/N] "
read -r a
# over telnet the answer may arrive as "y" + carriage return: anything that starts with y counts
case "$a" in [yY]*) say "rebooting..."; sync; reboot ;; esac
exit 0
