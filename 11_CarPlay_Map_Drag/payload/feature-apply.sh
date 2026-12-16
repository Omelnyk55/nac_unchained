#!/bin/sh
# ============================================================================
# NAC UNCHAINED - 11 CarPlay map drag - feature-apply.sh (version 1)
# Idempotent. Run by install.sh and at every boot by nac-unchained.service.
#     sh feature-apply.sh            apply / undo according to ./config
#     sh feature-apply.sh --status   only report, change nothing
#     sh feature-apply.sh --check    only check that the place is the known
#                                    one (exit 0) or not (exit 3); used by
#                                    install.sh before anything is written
#     sh feature-apply.sh --undo     undo, whatever ./config says (used by
#                                    uninstall.sh when the feature folder is gone)
# MAP_DRAG=1 in ./config applies, 0 undoes; a file named DISABLED next to this
# script undoes everything.
#
# What it changes: 1 instruction.
#   /usr/lib/ovip/Conn/libCarPlayAL.so.1.0.0
#     0x5e978   mov r7, #4 -> #8    the iPhone is told that the touch screen
#                                   is of high fidelity (stock: low), so maps
#                                   can be dragged and swiped with one finger.
#                                   Pinch stays impossible: the touch screen
#                                   is described with one finger only.
# The CarPlay service takes it when it starts: reboot.
# Feature 03 (CarPlay across the whole screen) changes 3 other places of the
# same file (0x514a0, 0x958b0, 0x96548); each feature checks and writes only
# its own place, so both work together, installed in any order.
#
# The way of patching is the one of NAC UNCHAINED feature 03 (version 3.11,
# used on a NAC with 44.07.33.32): the place is checked by the size of the
# file and the md5 of the 32 bytes of code around it; the bytes are written
# into a copy next to the file, the copy is checked and swapped in with mv.
# Only our own bytes are ever written back on undo; a place that is neither
# the stock code nor ours is left alone and reported. The whole-file copy in
# /opt/nac-unchained/backup/11-carplay-drag is for emergencies only.
# NACU_ROOT / NACU_TMP / NACU_MOUNTS are only for tests on a PC (empty on the NAC).
# ============================================================================
R=${NACU_ROOT:-}
ID=11-carplay-drag
D=$R/opt/nac-unchained/features/$ID
BKP=$R/opt/nac-unchained/backup/$ID
MOUNTS=${NACU_MOUNTS:-/proc/mounts}

# binary patch: size, start of the 32-byte window, its md5 in the original and
# patched state, and "offset:new-bytes:original-bytes" (as in 03)
CPAL=$R/usr/lib/ovip/Conn/libCarPlayAL.so.1.0.0
CPAL_SIZE=1374068
CPAL_W1=387436; CPAL_O1=fd8318eb0574cf2dfae86f98fa9c369b; CPAL_N1=2bd6cc33245c01c0e7974662e9df26eb
CPAL_S1='387448:\010\160\240\343:\004\160\240\343'     # 0x5e978: mov r7, #8 (stock: #4 - low fidelity)

MAP_DRAG=1
[ -r "$D/config" ] && . "$D/config"
DIS=no
if [ -e "$D/DISABLED" ] || [ "$1" = "--undo" ]; then MAP_DRAG=0; DIS=yes; fi

say() { echo "$ID: $*"; }
fail() { echo "$ID: !! $*"; FAILS=$((FAILS + 1)); }   # a requested part was not applied
ROOT_RW=0; ROOT_BACK_RO=0; FAILS=0
root_is_ro() {   # the last entry for / in the mount table says ro
    awk '$2 == "/" { o = $4 } END { n = split(o, a, ","); for (i = 1; i <= n; i++) if (a[i] == "ro") r = 1; exit !r }' "$MOUNTS" 2>/dev/null
}
root_rw() {   # remount / rw once; put it back to ro at the end only if it was ro before
    [ "$ROOT_RW" = 1 ] && return
    root_is_ro && ROOT_BACK_RO=1
    mount -o remount,rw / 2>/dev/null; ROOT_RW=1
}
backup() {   # emergency copy of the file as first seen; non-zero = could not save it
    b="$BKP/$(basename "$1")"
    [ -f "$b" ] && return 0
    root_rw
    # via a temporary name: a copy cut short (a full /opt) never counts as made
    if mkdir -p "$BKP" && cp -p "$1" "$b.new" && mv -f "$b.new" "$b"; then return 0; fi
    rm -f "$b.new"
    fail "cannot save a copy of $1 - left unchanged"; return 1
}

# ---- binary helpers (as in feature 03) ---------------------------------------------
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
    t="$1.nacu11-tmp"
    cp -p "$1" "$t" || { rm -f "$t"; say "   cannot make a temporary copy next to $1 (read-only or full?)"; return 1; }
    for s in $2; do
        o=${s%%:*}; rest=${s#*:}
        if [ "$3" = new ]; then b=${rest%%:*}; else b=${rest#*:}; fi
        # BusyBox 1.21.1 dd has no conv=notrunc, and of= with seek= cuts the
        # file there. So no of=: dd writes to its stdout, which is the copy
        # opened read-write (1<>, never truncated), after seeking to the offset.
        printf "$b" | dd bs=1 seek="$o" 1<>"$t" 2>/dev/null
    done
    if [ "$(win_md5 "$t" "$4")" = "$5" ] && [ "$(fsize "$t")" = "$(fsize "$1")" ]; then
        mv -f "$t" "$1" && return 0
        rm -f "$t"; say "   cannot swap the patched copy in for $1"; return 1
    fi
    rm -f "$t"; say "   the new bytes did not land in the temporary copy of $1"; return 1
}
bin_apply() {   # WANT FILE SIZE WIN ORIG NEW SITES [WHAT]
    st=$(bin_state "$2" "$3" "$4" "$5" "$6")
    if [ "$1" = 1 ]; then
        case "$st" in
            patched) ;;
            original)
                # room for a temporary copy of the whole file, and 1 MB more
                need=$(( $3 / 1024 + 1024 ))
                free=$(df -k "$(dirname "$2")" 2>/dev/null | tail -n 1 | awk '{print $(NF-2)}')
                if ! [ "${free:-0}" -gt "$need" ] 2>/dev/null; then fail "less than $need KB free next to $2 - not patched"; return 1; fi
                backup "$2" || return 1
                root_rw
                if bin_write "$2" "$7" new "$4" "$6"; then say "patched $2${8:+ ($8)} (reboot to apply)"
                else fail "patching $2${8:+ ($8)} failed - file unchanged"; return 1; fi ;;
            missing) fail "$2 not found"; return 1 ;;
            *) fail "$2${8:+ ($8)}: the code at our place is not the known 44.07.33.32 original (other firmware, or another change there) - not patched"; return 1 ;;
        esac
    elif [ "$st" = patched ]; then
        root_rw
        if bin_write "$2" "$7" old "$4" "$5"; then say "restored the original code in $2${8:+ ($8)} (reboot to apply)"
        else fail "restoring $2${8:+ ($8)} failed - left patched"; return 1; fi
    fi
}

# ---- the one place ----------------------------------------------------------------
st1() { bin_state "$CPAL" $CPAL_SIZE $CPAL_W1 $CPAL_O1 $CPAL_N1; }

# ---- --status / --check ----------------------------------------------------------------
if [ "$1" = "--status" ]; then
    echo "$ID status (version 1):"
    echo "  switch: MAP_DRAG=$MAP_DRAG (DISABLED: $DIS)"
    echo "  libCarPlayAL.so.1.0.0, the place 0x5e978: $(st1)"
    exit 0
fi
if [ "$1" = "--check" ]; then
    case "$(st1)" in
        original|patched) echo "$ID: the place is the known one: $(st1)"; exit 0 ;;
        *) echo "$ID: !! the place 0x5e978 is not the known 44.07.33.32 one: $(st1)"; exit 3 ;;
    esac
fi

case "$MAP_DRAG" in
    0|1) ;;
    *) fail "MAP_DRAG in $D/config must be 0 or 1 (it is \"$MAP_DRAG\") - taken as 0"; MAP_DRAG=0 ;;
esac
bin_apply "$MAP_DRAG" "$CPAL" $CPAL_SIZE $CPAL_W1 $CPAL_O1 $CPAL_N1 "$CPAL_S1" "touch screen of high fidelity"

sync
[ "$ROOT_BACK_RO" = 1 ] && mount -o remount,ro / 2>/dev/null
# exit 2 = something asked for in ./config was not applied (see the !! lines);
# install.sh / uninstall.sh report it, boot-apply.sh only logs it
[ "$FAILS" = 0 ] && exit 0
say "$FAILS part(s) not applied - see the lines with !!"
exit 2
