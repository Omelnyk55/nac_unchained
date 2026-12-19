#!/bin/sh
# ============================================================================
# NAC UNCHAINED - 12 CarPlay cover - check-clean.sh (version 1)
# READ-ONLY: does feature 12 leave anything on this NAC? Run as root after
# uninstall.sh and a reboot (or any time - it only reports):
#     sh 12_CarPlay_Cover/check-clean.sh
# - our 2 places (ExportProtocol, libiap.so): the stock code (md5 of the 32 bytes around it);
# - each file as a whole against the 44.07.33.32 dump (md5);
# - mode and owner against the emergency copy (ls -l: the NAC has no stat);
# - our temporary copies, the feature folder;
# - kept by design: the emergency copy in /opt/nac-unchained/backup/12-carplay-cover.
# Lines: OK / LEFT (a trace of 12) / KEPT (by design) / INFO.
# NACU_ROOT is only for tests on a PC (empty on the NAC).
# ============================================================================
R=${NACU_ROOT:-}
ID=12-carplay-cover
BKP=$R/opt/nac-unchained/backup/$ID
FEAT=$R/opt/nac-unchained/features/$ID
EXP=$R/usr/bin/ExportProtocol
EXP_MD5=30394b984350c23e04e26fe40846b4d1       # stock, 44.07.33.32 dump
EXP_MD5_OURS=45ec41852b5ef3461aa19fa207c74d12  # with our byte only
IAP=$R/usr/lib/libiap.so
IAP_MD5=c3030c073c98c469413db80498e0ca38       # stock, 44.07.33.32 dump
IAP_MD5_OURS=b3870005c4dcb9afabd06f0f1a6e8ef4  # with our byte only
LEFT=0
ok()   { echo "  OK    $*"; }
left() { echo "  LEFT  $*"; LEFT=$((LEFT + 1)); }
kept() { echo "  KEPT  $*"; }
info() { echo "  INFO  $*"; }
md5()  { md5sum "$1" 2>/dev/null | cut -c1-32; }
win_md5() { dd if="$1" bs=1 skip="$2" count=32 2>/dev/null | md5sum | cut -d' ' -f1; }

[ -n "$R" ] || [ "$(id -u)" = 0 ] || { echo "run as root"; exit 1; }
echo "NAC UNCHAINED / 12 - traces of feature 12 on this NAC, $(date '+%Y-%m-%d %H:%M:%S') (read-only)"
chk_file() {   # FILE BACKUP-NAME SITE WINDOW-OFFSET STOCK-WINDOW-MD5 OURS-WINDOW-MD5 STOCK-FILE-MD5 OURS-FILE-MD5 TMP-SUFFIX
    cf_f=$1; cf_n=$2
    cf_w=$(win_md5 "$cf_f" "$4")
    if [ "$cf_w" = "$5" ]; then ok "$cf_f $3: stock code"
    elif [ "$cf_w" = "$6" ]; then left "$cf_f $3: OUR byte is still there"
    else info "$cf_f $3: neither the stock code nor ours (another change, not of feature 12)"; fi
    cf_m=$(md5 "$cf_f")
    if [ "$cf_m" = "$7" ]; then ok "$cf_f = stock as a whole (md5 as in the 44.07.33.32 dump)"
    elif [ "$cf_m" = "$8" ]; then left "$cf_f = exactly the file with our patch"
    else info "$cf_f: md5 ${cf_m:-none} is neither the stock one nor ours (another firmware, or another change)"; fi
    cf_a=$(ls -ld "$cf_f" 2>/dev/null | awk '{ print $1, $3, $4 }')
    if [ -f "$BKP/$cf_n" ]; then
        cf_b=$(ls -ld "$BKP/$cf_n" 2>/dev/null | awk '{ print $1, $3, $4 }')
        if [ "$cf_a" = "$cf_b" ]; then ok "$cf_f mode and owner as before the first change: $cf_a"
        else left "$cf_f mode and owner: $cf_a - before the first change: $cf_b (the emergency copy)"; fi
    else
        info "$cf_f mode and owner: $cf_a (no emergency copy to compare with)"
    fi
    for cf_t in "$cf_f.nacu12-tmp" "$BKP/$cf_n.new"; do
        if [ -e "$cf_t" ]; then left "$cf_t: a temporary copy of ours"; else ok "$cf_t absent"; fi
    done
}
echo "== ExportProtocol (cover to the cluster)"
chk_file "$EXP" ExportProtocol 0x4930 18720 f8245dceed35193091318d42bb65600b 507b1dccbea282437ad529dd0b53e96d "$EXP_MD5" "$EXP_MD5_OURS"
echo "== libiap.so (current cover)"
chk_file "$IAP" libiap.so 0x8694 34432 d1b2be185b3ae56be4847ae3aa7d9a47 88d0c68dfadab470348f64d23ba9bfbd "$IAP_MD5" "$IAP_MD5_OURS"
echo "== the feature"
if [ -e "$FEAT" ]; then left "$FEAT is still there (installed$([ -e "$FEAT/DISABLED" ] && echo ", switched off"))"
else ok "$FEAT absent"; fi
if [ -d "$BKP" ]; then kept "$BKP (emergency copy, kept on purpose): $(ls "$BKP" | tr '\n' ' ')"; fi
echo "== $LEFT trace(s) of feature 12 left"
[ "$LEFT" = 0 ]
