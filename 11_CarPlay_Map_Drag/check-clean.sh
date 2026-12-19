#!/bin/sh
# ============================================================================
# NAC UNCHAINED - 11 CarPlay map drag - check-clean.sh (version 1)
# READ-ONLY: does feature 11 leave anything on this NAC? Run as root after
# uninstall.sh and a reboot (or any time - it only reports):
#     sh 11_CarPlay_Map_Drag/check-clean.sh
# - our place: the stock code (md5 of the 32 bytes around it);
# - the file as a whole against the 44.07.33.32 dump (md5) - only INFO when it
#   differs while feature 03 is installed: 03 changes 3 other places of it;
# - mode and owner against the emergency copy (ls -l: the NAC has no stat);
# - our temporary copies, the feature folder;
# - kept by design: the emergency copy in /opt/nac-unchained/backup/11-carplay-drag.
# Lines: OK / LEFT (a trace of 11) / KEPT (by design) / INFO.
# NACU_ROOT is only for tests on a PC (empty on the NAC).
# ============================================================================
R=${NACU_ROOT:-}
ID=11-carplay-drag
BKP=$R/opt/nac-unchained/backup/$ID
FEAT=$R/opt/nac-unchained/features/$ID
CPAL=$R/usr/lib/ovip/Conn/libCarPlayAL.so.1.0.0
CPAL_MD5=9b8537aac3f4f0e2a573d0fdd3a500a4      # stock, 44.07.33.32 dump
CPAL_MD5_OURS=43b28e625dbb1d09c499ea5fda8cec95 # with our place only
LEFT=0
ok()   { echo "  OK    $*"; }
left() { echo "  LEFT  $*"; LEFT=$((LEFT + 1)); }
kept() { echo "  KEPT  $*"; }
info() { echo "  INFO  $*"; }
md5()  { md5sum "$1" 2>/dev/null | cut -c1-32; }
win_md5() { dd if="$1" bs=1 skip="$2" count=32 2>/dev/null | md5sum | cut -d' ' -f1; }

[ -n "$R" ] || [ "$(id -u)" = 0 ] || { echo "run as root"; exit 1; }
echo "NAC UNCHAINED / 11 - traces of feature 11 on this NAC, $(date '+%Y-%m-%d %H:%M:%S') (read-only)"
echo "== our place"
w=$(win_md5 "$CPAL" 387436)
if [ "$w" = fd8318eb0574cf2dfae86f98fa9c369b ]; then ok "$CPAL 0x5e978: stock code"
elif [ "$w" = 2bd6cc33245c01c0e7974662e9df26eb ]; then left "$CPAL 0x5e978: OUR code is still there"
else info "$CPAL 0x5e978: neither the stock code nor ours (another change, not of feature 11)"; fi
echo "== the file"
m=$(md5 "$CPAL")
if [ "$m" = "$CPAL_MD5" ]; then ok "$CPAL = stock as a whole (md5 as in the 44.07.33.32 dump)"
elif [ "$m" = "$CPAL_MD5_OURS" ]; then left "$CPAL = exactly the file with our patch"
elif [ -d "$R/opt/nac-unchained/features/03-fullscreen" ]; then info "$CPAL differs from the stock file as a whole - feature 03 is installed and changes 3 other places of it"
else info "$CPAL: md5 ${m:-none} is neither the stock one nor ours (another firmware, or another change)"; fi
a=$(ls -ld "$CPAL" 2>/dev/null | awk '{ print $1, $3, $4 }')
if [ -f "$BKP/libCarPlayAL.so.1.0.0" ]; then
    b=$(ls -ld "$BKP/libCarPlayAL.so.1.0.0" 2>/dev/null | awk '{ print $1, $3, $4 }')
    if [ "$a" = "$b" ]; then ok "$CPAL mode and owner as before the first change: $a"
    else left "$CPAL mode and owner: $a - before the first change: $b (the emergency copy)"; fi
else
    info "$CPAL mode and owner: $a (no emergency copy to compare with)"
fi
for t in "$CPAL.nacu11-tmp" "$BKP/libCarPlayAL.so.1.0.0.new"; do
    if [ -e "$t" ]; then left "$t: a temporary copy of ours"; else ok "$t absent"; fi
done
echo "== the feature"
if [ -e "$FEAT" ]; then left "$FEAT is still there (installed$([ -e "$FEAT/DISABLED" ] && echo ", switched off"))"
else ok "$FEAT absent"; fi
if [ -d "$BKP" ]; then kept "$BKP (emergency copy, kept on purpose): $(ls "$BKP" | tr '\n' ' ')"; fi
echo "== $LEFT trace(s) of feature 11 left"
[ "$LEFT" = 0 ]
