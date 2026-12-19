#!/bin/sh
# ============================================================================
# NAC UNCHAINED - 10 CarPlay track on the cluster - check-clean.sh (version 2)
# READ-ONLY: does feature 10 leave anything on this NAC? Run as root after
# uninstall.sh and a reboot (or any time - it only reports):
#     sh 10_CarPlay_Cluster_Info/check-clean.sh
# - our 4 places: the stock code (md5 of the 32 bytes around each);
# - the 2 files as a whole against the 44.07.33.32 dump (md5); no other
#   NAC UNCHAINED feature changes them, so they should be stock as a whole;
# - mode and owner against the emergency copies (ls -l: the NAC has no stat);
# - our temporary copies next to the files, the feature folder;
# - kept by design: the emergency copies in
#   /opt/nac-unchained/backup/10-carplay-cluster-info.
# Lines: OK / LEFT (a trace of 10) / KEPT (by design) / INFO.
# NACU_ROOT is only for tests on a PC (empty on the NAC).
# ============================================================================
R=${NACU_ROOT:-}
ID=10-carplay-cluster-info
BKP=$R/opt/nac-unchained/backup/$ID
FEAT=$R/opt/nac-unchained/features/$ID
MAL=$R/usr/lib/ovip/Media/libMediaAppLogic.so.1.0.0
MAL_MD5=4ab8771d576a698446ff72fd02a44711      # stock, 44.07.33.32 dump
MAL_MD5_OURS=6917eba8e42a02a847b7dfe8287989c4 # with our 3 places
EXC=$R/usr/bin/ExportController
EXC_MD5=d74c097dc718c89786f5826bbf99cb6b      # stock
EXC_MD5_OURS=e315c3caebf7d48b424a758ccdb54b08 # with our place (version 2: source 3)
EXC_MD5_V1=9214814b5207cced78935f714841e234   # with our place as version 1 left it (source 10)
LEFT=0
ok()   { echo "  OK    $*"; }
left() { echo "  LEFT  $*"; LEFT=$((LEFT + 1)); }
kept() { echo "  KEPT  $*"; }
info() { echo "  INFO  $*"; }
md5()  { md5sum "$1" 2>/dev/null | cut -c1-32; }
win_md5() { dd if="$1" bs=1 skip="$2" count=32 2>/dev/null | md5sum | cut -d' ' -f1; }
place() {   # FILE WIN ORIG NEW WHAT [V1]
    w=$(win_md5 "$1" "$2")
    if [ "$w" = "$3" ]; then ok "$1 $5: stock code"
    elif [ "$w" = "$4" ] || { [ -n "$6" ] && [ "$w" = "$6" ]; }; then left "$1 $5: OUR code is still there"
    else info "$1 $5: neither the stock code nor ours (another change, not of feature 10)"; fi
}
whole() {   # FILE STOCK-MD5 OURS-MD5 [OURS-V1-MD5]
    m=$(md5 "$1")
    if [ "$m" = "$2" ]; then ok "$1 = stock as a whole (md5 as in the 44.07.33.32 dump)"
    elif [ "$m" = "$3" ] || { [ -n "$4" ] && [ "$m" = "$4" ]; }; then left "$1 = exactly the file with our patch"
    else info "$1: md5 ${m:-none} is neither the stock one nor ours (another firmware, or another change)"; fi
}
attrs() {   # FILE EMERGENCY-COPY
    a=$(ls -ld "$1" 2>/dev/null | awk '{ print $1, $3, $4 }')
    if [ -f "$2" ]; then
        b=$(ls -ld "$2" 2>/dev/null | awk '{ print $1, $3, $4 }')
        if [ "$a" = "$b" ]; then ok "$1 mode and owner as before the first change: $a"
        else left "$1 mode and owner: $a - before the first change: $b (the emergency copy)"; fi
    else
        info "$1 mode and owner: $a (no emergency copy to compare with)"
    fi
}

[ -n "$R" ] || [ "$(id -u)" = 0 ] || { echo "run as root"; exit 1; }
echo "NAC UNCHAINED / 10 - traces of feature 10 on this NAC, $(date '+%Y-%m-%d %H:%M:%S') (read-only)"
echo "== our places"
place "$MAL" 1443376 c0e407b6519bbc2ce16e4c91cf4ca5a0 cc7be4208993090d9a09637c3891210a "0x16063c"
place "$MAL" 1219848 0daa6043c31a3d389e4bfcf130cab9d6 38297e2f6056f3e5b1bb1f4f95a3b76d "0x129d14"
place "$MAL" 1219936 99f972aa5f5c0426c11d05ffc71cb701 6944998d64ba6b3e863b14cd41b82a28 "0x129d6c"
place "$EXC" 101340 98181394ebd05cfb379fe88d7b6ce405 4a4136a2ff051b5b6d712b47e00d7ebe "0x18be8" ebe4ec26e9d4e212312aa2aef9050dac
echo "== the files"
whole "$MAL" $MAL_MD5 $MAL_MD5_OURS
whole "$EXC" $EXC_MD5 $EXC_MD5_OURS $EXC_MD5_V1
attrs "$MAL" "$BKP/libMediaAppLogic.so.1.0.0"
attrs "$EXC" "$BKP/ExportController"
for t in "$MAL.nacu10-tmp" "$EXC.nacu10-tmp" "$BKP/libMediaAppLogic.so.1.0.0.new" "$BKP/ExportController.new"; do
    if [ -e "$t" ]; then left "$t: a temporary copy of ours"; else ok "$t absent"; fi
done
echo "== the feature"
if [ -e "$FEAT" ]; then left "$FEAT is still there (installed$([ -e "$FEAT/DISABLED" ] && echo ", switched off"))"
else ok "$FEAT absent"; fi
if [ -d "$BKP" ]; then kept "$BKP (emergency copies, kept on purpose): $(ls "$BKP" | tr '\n' ' ')"; fi
echo "== $LEFT trace(s) of feature 10 left"
[ "$LEFT" = 0 ]
