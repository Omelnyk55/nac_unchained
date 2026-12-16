#!/bin/sh
# ============================================================================
# NAC UNCHAINED - 09 Themes Menus - confirm.sh (version 1.0.4, 16.12: also deletes
# the picture trees an update left behind, after the boot is confirmed; version 1, 01.12)
# Run at every boot by nacu09-confirm.service, after the interface master has
# started (Type=simple: nothing waits for it). For the boot guard of apply.sh:
# when this boot applied 09 (our mounts are there and state/pending counts this
# boot) and the interface master is alive at CONFIRM_AT seconds of uptime, the
# boot is healthy - state/pending is cleared. The master restarts the whole NAC
# when it fails (OnFailure=recovery@...:1), so a master that is still there then
# did not fail. Otherwise nothing is cleared, and apply.sh switches 09 off after
# GUARD_MAX such boots in a row.
# A confirmed boot also deletes the picture trees an update left behind
# (images.old-*: install.sh moves a tree in use aside) - here, not before the
# mounts, where deleting thousands of files held up the boot; a tree that is
# still mounted (an install during the first 45 s) is kept for a later boot.
# Writes one line into state/boots.log. NACU_ROOT / NACU_TMP / NACU09_SLEEP are
# only for tests on a PC.
# ============================================================================
R=${NACU_ROOT:-}
TMPD=${NACU_TMP:-/tmp}
ID=09-themes-menus
D=$R/opt/nac-unchained/features/$ID
ST=$D/state
CONFIRM_AT=45
LOG=$TMPD/nacu09-apply.log
up() { cut -d' ' -f1 "$R/proc/uptime" 2>/dev/null | cut -d. -f1; }
say() { echo "$(up) confirm: $*" >> "$LOG"; echo "$ID: confirm: $*"; }
ours() { grep -E 'nacu09|libUniversePlugin_Pixel|SETTINGS_0013SkinLogic|Pixel_hd/assets/images' "$R/proc/mounts" 2>/dev/null; }
record() {
    { tail -n 29 "$ST/boots.log" 2>/dev/null; echo "$(date '+%F %T') up $(up) s: $*"; } > "$ST/boots.log.new" 2>/dev/null &&
        mv -f "$ST/boots.log.new" "$ST/boots.log" 2>/dev/null
}

[ -d "$ST" ] || exit 0
[ -n "$(ours)" ] || exit 0              # this boot applied nothing: nothing to confirm
[ -e "$ST/pending" ] || exit 0          # ... or it is not counted
k=0
while [ "$(up)" -lt "$CONFIRM_AT" ] 2>/dev/null && [ "$k" -lt 200 ]; do
    sleep "${NACU09_SLEEP:-5}"
    k=$((k + 1))
done
p=$(pidof UIFwkMasterProcess 2>/dev/null)
if [ -z "$p" ]; then
    say "!! no interface master at $(up) s - this boot is not confirmed"
    record "not confirmed: no interface master"
    exit 0
fi
w=no
grep -q "/usr/lib/ovip/Universes/libUniversePlugin_Pixel.so" "$R/proc/${p%% *}/maps" 2>/dev/null &&
    grep -q "$ID/stock/libUniversePlugin_Pixel.so" "$R/proc/${p%% *}/maps" 2>/dev/null && w=yes
c=0
for m in "$R"/proc/[0-9]*/maps; do
    grep -q "$ID/stock/libUniversePlugin_Pixel.so" "$m" 2>/dev/null && c=$((c + 1))
done
rm -f "$ST/pending"
sync
say "healthy at $(up) s: interface master pid ${p%% *} (wrapper and stock module in it: $w), processes with the wrapper: $c - the boot guard count is cleared"
record "confirmed: master alive, wrapper in it: $w, processes with the wrapper: $c"
# the picture trees an update left behind; a mount made from one names it in mountinfo
for old in "$D"/images.old-*; do
    [ -d "$old" ] || continue
    if grep -q -F "/$ID/${old##*/}" "$R/proc/self/mountinfo" 2>/dev/null; then
        say "${old##*/} is still mounted - kept for a later boot"
    else
        rm -rf "$old" && say "old picture tree ${old##*/} deleted"
    fi
done
exit 0
