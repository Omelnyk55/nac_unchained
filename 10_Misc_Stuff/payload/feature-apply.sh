#!/bin/sh
# ============================================================================
# NAC UNCHAINED - 10 Misc stuff - feature-apply.sh (version 1)
#
# Small improvements, each with its own switch in ./config, all off by default:
#
#  AA_TRACK_TEXT  /usr/bin/ExportProtocol, 1 byte: this program turns the NAC's
#             source number into a one-byte code for the instrument cluster (a
#             table of 16 bytes at 0x8f40). Android Auto is code 0x14; older
#             clusters have no label and no text lines for it and show only the
#             cover. Patched: 0x06, the code of "USB". Android Auto keeps its
#             own source and its own data in the NAC.
#
#     sh feature-apply.sh            apply / undo what ./config says (also at every boot)
#     sh feature-apply.sh --status   only report, change nothing
# A file named DISABLED next to this script = undo everything.
#
# A new switch: its default below, its line in ./config, its rows in the two
# sections "the switches" and "status".
#
# How a binary is patched (as in 03): size and md5 of a 32-byte window around our
# place must be the known ones; a copy next to the file gets our bytes, is
# checked and takes the file's place - never half of it.
# NACU_ROOT is only for tests on a PC (empty on the NAC).
# Plain BusyBox 1.21.1 ash.
# ============================================================================
R=${NACU_ROOT:-}
ID=10-misc-stuff
D=$R/opt/nac-unchained/features/$ID
BKP=$R/opt/nac-unchained/backup/$ID

# binary patches: size, start of the 32-byte signature window, its md5 in the
# original and patched state, and "offset:new-bytes:original-bytes" per place
EXPR=$R/usr/bin/ExportProtocol
EXPR_SIZE=49512; EXPR_WIN=36672
EXPR_ORIG=9d714aa1707024ab4bdcea46e1950a4b; EXPR_NEW=78c29f4c88cd13d8c2952e01272d5257
EXPR_SITES='36682:\006:\024'

AA_TRACK_TEXT=0                # a switch that is missing in ./config is off
# without carriage returns (a config edited on Windows)
[ -r "$D/config" ] && eval "$(tr -d '\r' < "$D/config")"
DIS=no
if [ -e "$D/DISABLED" ]; then AA_TRACK_TEXT=0; DIS=yes; fi

say() { echo "$ID: $*"; }
fail() { echo "$ID: !! $*"; FAILS=$((FAILS + 1)); }   # a requested part was not applied
ROOT_RW=0; FAILS=0
root_rw() { [ "$ROOT_RW" = 1 ] || { mount -o remount,rw / 2>/dev/null; ROOT_RW=1; }; }
backup() {   # emergency copy of the file as first seen, whole or none; non-zero = could not save it
    b="$BKP/$(basename "$1")"
    [ -f "$b" ] && return 0
    root_rw; mkdir -p "$BKP" && cp -p "$1" "$b.part" && cmp -s "$1" "$b.part" && sync && mv -f "$b.part" "$b" && return 0
    rm -f "$b.part"; fail "cannot save a copy of $1 - left unchanged"; return 1
}

# ---- binary helpers (the same as in 03) ------------------------------------------------
win_md5() { dd if="$1" bs=1 skip="$2" count=32 2>/dev/null | md5sum | cut -d' ' -f1; }
fsize()   { wc -c < "$1" 2>/dev/null | tr -d ' '; }
bin_state() {   # FILE SIZE WIN ORIG NEW -> original | patched | other | missing
    [ -f "$1" ] || { echo missing; return; }
    [ "$(fsize "$1")" = "$2" ] || { echo other; return; }
    w=$(win_md5 "$1" "$3")
    if [ "$w" = "$4" ]; then echo original
    elif [ "$w" = "$5" ]; then echo patched
    else echo other; fi
}
bin_write() {   # FILE SITES new|old WIN EXPECTED-MD5: copy, write our bytes, check, swap in
    t="$1.nacu10-tmp"
    cp -p "$1" "$t" || { rm -f "$t"; say "   cannot make a temporary copy next to $1 (read-only or full?)"; return 1; }
    for s in $2; do
        o=${s%%:*}; rest=${s#*:}
        if [ "$3" = new ]; then b=${rest%%:*}; else b=${rest#*:}; fi
        # the NAC's BusyBox dd has no conv=notrunc: it writes to its stdout, which
        # is the copy opened read-write (1<>, never truncated)
        printf "$b" | dd bs=1 seek="$o" 1<>"$t" 2>/dev/null
    done
    if [ "$(win_md5 "$t" "$4")" = "$5" ] && [ "$(fsize "$t")" = "$(fsize "$1")" ]; then
        sync; mv -f "$t" "$1" && return 0
        rm -f "$t"; say "   cannot swap the patched copy in for $1"; return 1
    fi
    rm -f "$t"; say "   the new bytes did not land in the temporary copy of $1"; return 1
}
bin_apply() {   # WANT FILE SIZE WIN ORIG NEW SITES
    st=$(bin_state "$2" "$3" "$4" "$5" "$6")
    if [ "$1" = 1 ]; then
        case "$st" in
            patched) ;;
            original)
                free=$(df -k "$(dirname "$2")" 2>/dev/null | tail -n 1 | awk '{print $(NF-2)}')
                if ! [ "${free:-0}" -gt 4096 ] 2>/dev/null; then fail "less than 4 MB free - $2 not patched"; return 1; fi
                backup "$2" || return 1
                root_rw
                if bin_write "$2" "$7" new "$4" "$6"; then say "patched $2 (reboot to apply)"
                else fail "patching $2 failed - file unchanged"; return 1; fi ;;
            missing) fail "$2 not found"; return 1 ;;
            *) fail "$2: the code at our place is not the known original (firmware 44.07.33.32; other firmware, or another change there) - not patched"; return 1 ;;
        esac
    elif [ "$st" = patched ]; then
        root_rw
        if bin_write "$2" "$7" old "$4" "$5"; then say "restored the original code in $2 (reboot to apply)"
        else fail "restoring $2 failed - left patched"; return 1; fi
    fi
}

# ---- status -----------------------------------------------------------------------------
if [ "$1" = "--status" ]; then
    echo "$ID status (version 1):"
    echo "  switches: AA_TRACK_TEXT=$AA_TRACK_TEXT (DISABLED: $DIS)"
    echo "  AA_TRACK_TEXT: ExportProtocol: $(bin_state "$EXPR" $EXPR_SIZE $EXPR_WIN $EXPR_ORIG $EXPR_NEW)"
    exit 0
fi

# ---- the switches -----------------------------------------------------------------------
bin_apply "$AA_TRACK_TEXT" "$EXPR" $EXPR_SIZE $EXPR_WIN $EXPR_ORIG $EXPR_NEW "$EXPR_SITES"

sync
# exit 2 = something asked for in ./config was not applied (see the !! lines);
# install.sh / uninstall.sh report it, boot-apply.sh only logs it
[ "$FAILS" = 0 ] && exit 0
say "$FAILS part(s) not applied - see the lines with !!"
exit 2
