#!/bin/sh
# ============================================================================
# NAC UNCHAINED - 10 Misc stuff - check-clean.sh (version 1)
# READ-ONLY: does feature 10 leave anything on this NAC? Run as root after
# uninstall.sh and a reboot (or any time - it only reports):
#     sh 10_Misc_Stuff/check-clean.sh
# - the file 10 changes and gives back: /usr/bin/ExportProtocol (md5 against the
#   44.07.33.32 dump), its mode and owner against the emergency copy;
# - the feature folder, half-written copies;
# - running now: does ExportProtocol still run with a file replaced since it started;
# - kept by design (like the backups of every NAC UNCHAINED feature): the
#   emergency copy in /opt/nac-unchained/backup/10-misc-stuff.
# Lines: OK / LEFT (a trace of 10) / KEPT (by design) / INFO.
# Report: nacu-check10-<time>.txt next to this script. Exit code: 0 = no trace.
# NACU_ROOT / NACU_TMP are only for tests on a PC (empty on the NAC).
# ============================================================================
R=${NACU_ROOT:-}
HERE=$(cd "$(dirname "$0")" && pwd)
OUT=${NACU_TMP:-/tmp}/nacu-check10-$(date +%Y%m%d-%H%M%S).txt
ID=10-misc-stuff
FEAT=$R/opt/nac-unchained/features/$ID
BKP=$R/opt/nac-unchained/backup/$ID
EXPR=$R/usr/bin/ExportProtocol
EXPR_STOCK=30394b984350c23e04e26fe40846b4d1
EXPR_OURS=b9eb6f24343f5f2e233d6afe5c434997
LEFT=0
ok()   { echo "  OK    $*"; }
left() { echo "  LEFT  $*"; LEFT=$((LEFT + 1)); }
kept() { echo "  KEPT  $*"; }
info() { echo "  INFO  $*"; }
md5()  { md5sum "$1" 2>/dev/null | cut -c1-32; }
perm() { ls -ln "$1" 2>/dev/null | awk '{print $1, $3, $4}'; }

[ -n "$R" ] || [ "$(id -u)" = 0 ] || { echo "run as root"; exit 1; }
{
echo "NAC UNCHAINED / 10 - traces of feature 10 on this NAC, $(date '+%Y-%m-%d %H:%M:%S') (read-only)"
echo "== files"
case "$(md5 "$EXPR")" in
    "$EXPR_STOCK") ok "$EXPR = stock 44.07.33.32" ;;
    "$EXPR_OURS") left "$EXPR has our byte (AA_TRACK_TEXT)" ;;
    "") info "$EXPR not found" ;;
    *) info "$EXPR differs from the 44.07.33.32 dump, and not by our byte alone" ;;
esac
if [ -f "$BKP/ExportProtocol" ]; then
    if [ "$(perm "$EXPR")" = "$(perm "$BKP/ExportProtocol")" ]; then ok "$EXPR: mode and owner as in the emergency copy"
    else left "$EXPR: mode or owner ($(perm "$EXPR")) not as in the emergency copy ($(perm "$BKP/ExportProtocol"))"; fi
fi
if [ -e "$EXPR.nacu10-tmp" ]; then left "$EXPR.nacu10-tmp (a half-written copy)"; else ok "no half-written copy next to it"; fi
if [ -e "$FEAT" ]; then left "$FEAT is still there (the feature folder)"; else ok "$FEAT absent (the feature folder)"; fi
if [ -d "$BKP" ]; then kept "$BKP: $(ls "$BKP" | tr '\n' ' ')"; else ok "$BKP absent (nothing was ever patched)"; fi

echo "== running now"
if [ -n "$R" ]; then info "a test on a PC - not checked"
else
    p=$(pidof ExportProtocol 2>/dev/null | cut -d' ' -f1)
    if [ -z "$p" ]; then info "ExportProtocol does not run now"
    else
        case "$(readlink "/proc/$p/exe" 2>/dev/null)" in
            *"(deleted)"*) left "ExportProtocol (pid $p) runs with the file as it was before our last change - gone after a reboot" ;;
            *) ok "ExportProtocol (pid $p) runs with the file above" ;;
        esac
    fi
fi

echo
if [ "$LEFT" = 0 ]; then echo "RESULT: no trace of feature 10 (KEPT lines are by design)"
else echo "RESULT: $LEFT trace(s) of feature 10 - see the LEFT lines"; fi
} > "$OUT" 2>&1
cat "$OUT"
if cp "$OUT" "$HERE/" 2>/dev/null; then
    sync; echo "[NAC UNCHAINED/10] report saved next to this script: $HERE/${OUT##*/}"
else
    echo "[NAC UNCHAINED/10] report stays in $OUT"
fi
grep -q '^RESULT: no trace' "$OUT"
