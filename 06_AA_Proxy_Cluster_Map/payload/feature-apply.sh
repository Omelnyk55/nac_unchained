#!/bin/sh
# ============================================================================
# NAC UNCHAINED - 06 AA Proxy Cluster Map - feature-apply.sh (version 9, 20.12:
# CARPLAY_CLUSTER_WINDOW, CARPLAY_CLUSTER_TCP_KB and CARPLAY_CLUSTER_CATCHUP_MS
# of the config - how far the CarPlay map on the cluster may fall behind the
# iPhone (the window to the decoder, the room of the stream, the catch-up with
# a key picture); version 8, 18.12:
# the navigation libraries and the CarPlay receiver of firmware 44.06.44.22 are
# known too - the same functions for our libraries; version 7, 16.12:
# CARPLAY_CLUSTER_FPS and CARPLAY_MAIN_FPS of the config - the pictures a second
# of the cluster and of the main screen as the iPhone is told; version 6, 13.12:
# FULL_HEIGHT of the config in the --status report, nothing else; version 5, 04.12:
# CARPLAY in the config - the map of the iPhone on the cluster; version 4, 03.12:
# TURNS in the config - the phone's maneuvers on the cluster's own navigation
# widget; version 3, 23.11: CLUSTER_PICTURE=2 - decoded but not drawn;
# version 2, 23.11: CLUSTER_PICTURE=0 in the config - the link alone;
# version 1, 22.11)
# Idempotent. Run by install.sh and at every boot by nac-unchained.service.
#     sh feature-apply.sh            apply / undo
#     sh feature-apply.sh --status   only report, change nothing
#  - normal:
#      in /tmp (RAM - written at every boot, before the Android Auto service
#      starts; our library reads them when a phone session begins):
#        nacu06-mode            "link cluster nofile": the link with the cluster
#                               display; no video kept in /tmp without a decoder;
#                               then "turns17" (TURNS=17 in the config, the
#                               default) or "turns" (TURNS=15): the phone's
#                               maneuvers go to the cluster's own widget
#        nacu06-cluster-video   PICTURE of the config: what the phone is told
#                               about the cluster display
#        nacu06-ca.crt, nacu06-ca.key, nacu06-leaf.key
#                               copies of our own keys (made by install.sh in
#                               this folder, keys/; nothing of the car's own
#                               certificate or key is read, copied or written)
#      preload/oip-pi-androidauto.service (in this folder): our part of the
#        shared LD_PRELOAD list - the Android Auto service loads libnacu06usb.so.
#        preload-order/oip-pi-androidauto.service: 10 - our library goes BEFORE
#        the transport of feature 02 ("06 02"), so that a phone over Wi-Fi gets
#        the link too. The framework's preload-sync.sh writes the one drop-in
#        (oip-pi-androidauto.service.d/zz-nacu-preload.conf).
#      /etc/systemd/system/nacu06-decoder.service, nacu06-clustermap.service
#        + their links in multi-user.target.wants
#      /etc/systemd/system/navapp.service.d/nacu06-nomap.conf
#        our own drop-in next to the stock ones (written here; its text is kept
#        in this folder as navapp-dropin.made): the NAC navigation loads
#        libnacu06nomap.so (no "Area not mapped" on the cluster while our
#        picture is there; HIDE_UNMAPPED=1 in the config) and libnacu06nav.so
#        (the phone's maneuvers on the cluster's own navigation widget; TURNS=15
#        or 17) - each only when its setting asks for it, and only when the two
#        navigation libraries are a known pair (md5, NAC 44.07.33.32 or
#        44.06.44.22);
#        with neither it is removed and the navigation stays stock.
#      CarPlay (CARPLAY=1 in the config, the default; only with
#      CLUSTER_PICTURE=1 and only when the CarPlay receiver is the known one -
#      md5 of /usr/lib/cinemo/libNmeCarPlay.so, NAC 44.07.33.32 or 44.06.44.22):
#        /tmp/nacu06-cpalt      "on WORDS fps=N mfps=M win=A tq=B key=C": what
#                               our library in the CarPlay service reads when
#                               that service starts (WORDS: CARPLAY_PICTURE of
#                               the config without fps; empty = the part of
#                               SRC_FULL; N: CARPLAY_CLUSTER_FPS, M:
#                               CARPLAY_MAIN_FPS - no mfps with
#                               CARPLAY_MAIN_FPS=0; A, B, C: CARPLAY_CLUSTER_
#                               WINDOW, _TCP_KB, _CATCHUP_MS, 0 = that part off)
#        preload/oip-pi-dipo.service (in this folder): our part of the shared
#          LD_PRELOAD list of the CarPlay service - it loads libnacu06cpalt.so
#          (no order: any place in the list will do). The framework's
#          preload-sync.sh writes the one drop-in
#          (oip-pi-dipo.service.d/zz-nacu-preload.conf).
#        /etc/systemd/system/nacu06-cpdecoder.service + its link in
#          multi-user.target.wants: the decoder of the iPhone's picture.
#      With CARPLAY=0 (or CLUSTER_PICTURE not 1, or another receiver) none of
#      the three is there: the CarPlay service stays stock.
#  - CLUSTER_PICTURE=0 in the config: the link alone - nacu06-mode is "link" (the
#      phone is not told about a cluster display), the two units and the drop-in
#      for the navigation are stopped and removed; the library stays in the
#      Android Auto service. For the search for what makes the NAC restart
#      (bench 23.11: our decoder next to the service's own one).
#      No maneuvers either (TURNS counts only with CLUSTER_PICTURE=1).
#  - CLUSTER_PICTURE=2 in the config: the phone sends its cluster picture and our
#      decoder decodes it, but nothing is drawn: the display program and the
#      drop-in for the navigation are stopped and removed. It tells the second
#      user of the hardware decoder from the drawing on the cluster.
#  - DISABLED: a file named DISABLED in this folder -> stops the programs,
#              removes those files, our parts and the files in /tmp (without
#              nacu06-mode a library that is still loaded leaves the phone's
#              node completely alone - at once, before the reboot).
# Independence: no stock or other feature's file is changed; only files with
# our own names are added and removed; the shared drop-in is written only by
# the framework. Feature 04 is the one exception: 04 and 06 both draw on the
# cluster, so the installers refuse the second of them.
# Our library reaches the Android Auto service - and the hook the navigation,
# and the CarPlay library the CarPlay service - when that service starts: a
# reboot.
# Exit code: 0 when everything asked for is done, 1 otherwise (lines with !!).
# NACU_ROOT / NACU_TMP are only for tests on a PC (empty on the NAC).
# ============================================================================
R=${NACU_ROOT:-}
T=${NACU_TMP:-/tmp}
ID=06-aa-cluster-map
D=$R/opt/nac-unchained/features/$ID
SYSD=$R/etc/systemd/system
AAUNIT=oip-pi-androidauto.service
SHARED=$SYSD/$AAUNIT.d/zz-nacu-preload.conf
PART=$D/preload/$AAUNIT
ORDER=$D/preload-order/$AAUNIT
ORDER_N=10                                 # before feature 02 (50 when not set): "06 02"
USBLIB=/opt/nac-unchained/features/$ID/libnacu06usb.so      # as the Android Auto service sees it
SYNC=$R/opt/nac-unchained/preload-sync.sh
UNITS="nacu06-decoder.service nacu06-clustermap.service"
CPUNIT=oip-pi-dipo.service                 # the stock CarPlay service
CPSHARED=$SYSD/$CPUNIT.d/zz-nacu-preload.conf
CPPART=$D/preload/$CPUNIT
CPLIB=/opt/nac-unchained/features/$ID/libnacu06cpalt.so     # as the CarPlay service sees it
CPDECUNIT=nacu06-cpdecoder.service
CP_RECV=$R/usr/lib/cinemo/libNmeCarPlay.so
# the receivers our library was made for: NAC 44.07.33.32 (made and tested there) and 44.06.44.22 (only
# 11 bytes of Cinemo's version texts differ: the 31 places and 3 texts library 7 checks are the same bytes
# at the same places - tools/build-06cp.sh compares both files)
MD5S_RECV="f944a481571ccb373f229974fb779cc0 e57a4f9d929fcae6952f7523e10549dc"
CP_OK=$D/carplay-verified                  # "ls -l" of the receiver when its md5 was right
CPSWITCH=$T/nacu06-cpalt                   # what our library in the CarPlay service reads at its start
CP_NAMES="w h pw ph sx sy sw sh fps"          # fps: taken, but not used since version 7 (CARPLAY_CLUSTER_FPS)
WANTSDIR=$SYSD/multi-user.target.wants
MADE_WANTS=$D/made-wants-dir               # we made multi-user.target.wants (the stock NAC has it)
NAVDROPDIR=$SYSD/navapp.service.d
NAVDROP=$NAVDROPDIR/nacu06-nomap.conf
MADE_NAVDIR=$D/made-navdropin-dir          # ... and navapp.service.d (the stock NAC has it)
NAV_AFW=$R/usr/lib/ovip/AppFwk/Domains/libAfwNavExport.so.1.0.0
NAV_LOGIC=$R/usr/lib/ovip/Nav/libNavigationAppLogicLib.so.1.0.0
# the pairs "libAfwNavExport:libNavigationAppLogicLib" the hooks were made for: NAC 44.07.33.32 (made and
# tested there) and 44.06.44.22 (other numbers of the signals - libnacu06nomap.so has both - the same logic)
NAV_MD5S="17660b0deb6e9508039bb94ce841ec92:466f047bce460465b91eb0a34a732bd7 05126425ceeee826524617b7554b2f73:e940611bc8a16904625422ebfbdbeb7f"
NAV_OK=$D/nomap-verified                   # "ls -l" of the two libraries when their md5 was right
NAVMADE=$D/navapp-dropin.made              # the text of our drop-in for the navigation, as written last
NOMAPLIB=/opt/nac-unchained/features/$ID/libnacu06nomap.so   # as the navigation sees them
NAVLIB=/opt/nac-unchained/features/$ID/libnacu06nav.so
TURNSFILE=$T/nacu06-turns                  # the link's command file for libnacu06nav.so (written by the link)
MODE=$T/nacu06-mode
MODE_WORDS="link cluster nofile"
VIDEO=$T/nacu06-cluster-video
VIDEO_NAMES="width_margin height_margin density theme inset_top inset_bottom inset_left inset_right ui stable_top stable_bottom stable_left stable_right"
KEYS="nacu06-ca.crt nacu06-ca.key nacu06-leaf.key"
FLAG=$T/nacu06-nomap
changed=0; FAILS=0

say() { echo "$ID: $*"; }
fail() { echo "$ID: !! $*"; FAILS=$((FAILS + 1)); }
rw() { [ "$changed" = 1 ] || mount -o remount,rw / 2>/dev/null; changed=1; }
present() { if [ -e "$1" ] || [ -L "$1" ]; then echo present; else echo absent; fi; }
put() {   # put <source> <target> <mode>
    cmp -s "$1" "$2" 2>/dev/null && return 0
    rw
    if cp "$1" "$2" 2>/dev/null && chmod "$3" "$2"; then say "installed $2"
    else fail "cannot install $2"; fi
}
video_ok() {    # WORDS: every word "name=number" with a name the library knows (the library checks the numbers)
    set -f      # no file names from a "*"
    vo=0
    for vw in $1; do
        vn=${vw%%=*}; vv=${vw#*=}
        if [ "$vn" = "$vw" ]; then vo=1; break; fi
        case " $VIDEO_NAMES " in *" $vn "*) ;; *) vo=1; break ;; esac
        case "$vv" in ''|*[!0-9]*) vo=1; break ;; esac
    done
    set +f
    [ "$vo" = 0 ]
}
tmp_put() {     # tmp_put <text> <file>: a small file in /tmp the service's user can read; written only when it differs
    [ -f "$2" ] && [ "$(cat "$2" 2>/dev/null)" = "$1" ] && return 0
    if echo "$1" > "$2.new" && chmod 644 "$2.new" && mv -f "$2.new" "$2"; then return 0; fi
    rm -f "$2.new"
    fail "cannot write $2"
}
runtime_on() {  # what our library reads when a phone session begins
    tmp_put "$MODE_WORDS" "$MODE"
    if [ -z "$PICTURE" ]; then
        rm -f "$VIDEO"                                  # no words: the whole 800x480 frame
    elif video_ok "$PICTURE"; then
        tmp_put "$PICTURE" "$VIDEO"
    else
        rm -f "$VIDEO"
        fail "PICTURE in $D/config is not words name=number with the names: $VIDEO_NAMES - the phone draws the whole 800x480 frame"
    fi
    for k in $KEYS; do
        if [ ! -s "$D/keys/$k" ]; then fail "$D/keys/$k is missing - run install.sh again (without our keys Android Auto works as stock, with no cluster picture)"; continue; fi
        cmp -s "$D/keys/$k" "$T/$k" 2>/dev/null && continue
        if cp "$D/keys/$k" "$T/$k.new" 2>/dev/null && chmod 644 "$T/$k.new" && mv -f "$T/$k.new" "$T/$k"; then :
        else rm -f "$T/$k.new"; fail "cannot write $T/$k"; fi
    done
}
runtime_off() {
    rm -f "$MODE" "$VIDEO" "$FLAG" "$TURNSFILE" "$CPSWITCH"
    for k in $KEYS; do rm -f "$T/$k"; done
}
nav_known() {  # are the navigation libraries the ones the hook was made for?
    [ -f "$NAV_AFW" ] && [ -f "$NAV_LOGIC" ] || return 1
    sig=$(ls -l "$NAV_AFW" "$NAV_LOGIC" 2>/dev/null)
    # checked before and neither size nor time changed since: no md5 of 13 MB at every boot
    [ -f "$NAV_OK" ] && [ "$(cat "$NAV_OK" 2>/dev/null)" = "$sig" ] && return 0
    case " $NAV_MD5S " in
        *" $(md5sum "$NAV_AFW" 2>/dev/null | cut -c1-32):$(md5sum "$NAV_LOGIC" 2>/dev/null | cut -c1-32) "*) ;;
        *) return 1 ;;
    esac
    echo "$sig" > "$NAV_OK" 2>/dev/null
    return 0
}
cp_known() {   # is the CarPlay receiver the one our library was made for (and is there a CarPlay service)?
    [ -f "$CP_RECV" ] || return 1
    [ -f "$SYSD/$CPUNIT" ] || [ -f "$R/lib/systemd/system/$CPUNIT" ] || return 1
    cp_sig=$(ls -l "$CP_RECV" 2>/dev/null)
    # checked before and neither size nor time changed since: no md5 at every boot
    [ -f "$CP_OK" ] && [ "$(cat "$CP_OK" 2>/dev/null)" = "$cp_sig" ] && return 0
    case " $MD5S_RECV " in
        *" $(md5sum "$CP_RECV" 2>/dev/null | cut -c1-32) "*) ;;
        *) return 1 ;;
    esac
    echo "$cp_sig" > "$CP_OK" 2>/dev/null
    return 0
}
cp_words_ok() { # WORDS: every word "name=number" with a name our CarPlay library knows (the library checks the numbers)
    set -f      # no file names from a "*"
    cw=0
    for cw_w in $1; do
        cw_n=${cw_w%%=*}; cw_v=${cw_w#*=}
        if [ "$cw_n" = "$cw_w" ]; then cw=1; break; fi
        case " $CP_NAMES " in *" $cw_n "*) ;; *) cw=1; break ;; esac
        case "$cw_v" in ''|*[!0-9]*) cw=1; break ;; esac
    done
    set +f
    [ "$cw" = 0 ]
}
cp_nofps() {    # cp_nofps WORDS: CP_WORDS = WORDS without fps=N - the cluster's pictures a second are
                # CARPLAY_CLUSTER_FPS since version 7; CP_FPSWORD=1 when there was such a word
    set -f      # no file names from a "*"
    CP_WORDS=""; CP_FPSWORD=0
    for cn_w in $1; do
        case "$cn_w" in fps=*) CP_FPSWORD=1 ;; *) CP_WORDS="$CP_WORDS${CP_WORDS:+ }$cn_w" ;; esac
    done
    set +f
}
# CARPLAY_CLUSTER_FPS and CARPLAY_MAIN_FPS of the config: pictures a second 1...60 - at most two digits,
# no zero in front (CARPLAY_MAIN_FPS=0 is checked before)
fps_ok() {
    case "$1" in ''|0*|*[!0-9]*|???*) return 1 ;; esac
    [ "$1" -le 60 ]
}
# version 9: CARPLAY_CLUSTER_WINDOW, CARPLAY_CLUSTER_TCP_KB and CARPLAY_CLUSTER_CATCHUP_MS - 0 (that part
# off) or a number MIN...MAX: at most five digits, no zero in front
lag_ok() {      # lag_ok VALUE MIN MAX
    case "$1" in 0) return 0 ;; ''|0*|*[!0-9]*|??????*) return 1 ;; esac
    [ "$1" -ge "$2" ] && [ "$1" -le "$3" ]
}
lag_word() {    # lag_word VALUE MIN MAX DEFAULT: LW = VALUE when it is right, else DEFAULT and LW_BAD=1
    LW_BAD=0; LW=$1
    lag_ok "$1" "$2" "$3" || { LW=$4; LW_BAD=1; }
}
lag_status() {  # lag_status NAME VALUE MIN MAX DEFAULT: what --status says of one of them
    lag_word "$2" "$3" "$4" "$5"
    if [ "$LW_BAD" = 1 ]; then ls_t="\"$2\" (not 0 or a number $3...$4: $5 is used)"
    elif [ "$LW" = 0 ]; then ls_t="0 (off)"
    else ls_t=$LW; fi
    grep -q "^$1=" "$D/config" 2>/dev/null || ls_t="$ls_t (the line is not in the config: the default)"
    printf '%s=%s' "$1" "$ls_t"
}
cp_src() {      # "X,Y,WIDTH,HEIGHT" (SRC_FULL) -> the words for the seen part; nothing when it is not four numbers
    case "$1" in ''|*[!0-9,]*) return 1 ;; esac
    cs_ifs=$IFS; IFS=,
    # shellcheck disable=SC2086
    set -- $1
    IFS=$cs_ifs
    [ $# = 4 ] && [ -n "$1" ] && [ -n "$2" ] && [ -n "$3" ] && [ -n "$4" ] || return 1
    echo "sx=$1 sy=$2 sw=$3 sh=$4"
}
cppart_on() {  # our part of the shared LD_PRELOAD list of the CarPlay service (no order of its own)
    if [ ! -f "$CPPART" ] || [ "$(cat "$CPPART")" != "$CPLIB" ]; then
        if mkdir -p "$D/preload" && echo "$CPLIB" > "$CPPART"; then say "our part of the shared LD_PRELOAD list of the CarPlay service: $CPPART"
        else fail "cannot write $CPPART"; fi
    fi
}
cppart_off() {
    if [ -e "$CPPART" ]; then
        rm -f "$CPPART"
        if [ -e "$CPPART" ]; then fail "cannot remove $CPPART"; else say "our part of the shared LD_PRELOAD list of the CarPlay service removed"; fi
    fi
    rmdir "$D/preload" 2>/dev/null
    return 0
}
drop_dir() {   # drop_dir <folder> <marker>: only a folder this feature made, and only when empty
    [ -e "$2" ] || return 0
    if [ ! -d "$1" ]; then
        rm -f "$2"
    elif [ -z "$(ls -A "$1" 2>/dev/null)" ]; then
        rw; rmdir "$1" && rm -f "$2" && say "removed $1 (made by this feature, now empty)"
    fi
}
nomap_off() {  # our drop-in for the navigation away, and the flag (without it the hook changes nothing)
    if [ -e "$NAVDROP" ] || [ -L "$NAVDROP" ]; then
        rw; rm -f "$NAVDROP"
        if [ -e "$NAVDROP" ] || [ -L "$NAVDROP" ]; then fail "cannot remove $NAVDROP"
        else say "removed $NAVDROP (the navigation is stock again after a reboot)"; fi
    fi
    drop_dir "$NAVDROPDIR" "$MADE_NAVDIR"
    rm -f "$FLAG" "$NAVMADE"
}
navdrop_on() {  # navdrop_on <libraries, as the navigation sees them>: our drop-in for the navigation with exactly these
    nd_text="# NAC UNCHAINED - 06 AA Proxy Cluster Map (feature 06-aa-cluster-map)
# A drop-in of our own for navapp.service (the NAC navigation), next to the
# stock navapp-patch.conf and restrict.conf (which stay untouched). Written by
# feature-apply.sh of this feature from its config:
#   libnacu06nomap.so (HIDE_UNMAPPED=1)  no \"Area not mapped\" on the cluster
#                                        while our picture is drawn there
#   libnacu06nav.so   (TURNS=15 or 17)   the phone's maneuvers on the cluster's
#                                        own navigation widget
# Only for the navigation libraries of NAC 44.07.33.32 and 44.06.44.22. Removed again by
# uninstall.sh / DISABLED / the settings. Takes effect when the navigation
# starts (reboot). A library that is missing is only skipped by the loader.
[Service]
Environment=\"LD_PRELOAD=$1\""
    if [ ! -f "$NAVMADE" ] || [ "$(cat "$NAVMADE" 2>/dev/null)" != "$nd_text" ]; then
        if echo "$nd_text" > "$NAVMADE.new" && mv -f "$NAVMADE.new" "$NAVMADE"; then :
        else rm -f "$NAVMADE.new"; fail "cannot write $NAVMADE"; return 1; fi
    fi
    if [ ! -d "$NAVDROPDIR" ]; then
        rw; mkdir -p "$NAVDROPDIR" && : > "$MADE_NAVDIR" || fail "cannot make $NAVDROPDIR"
    fi
    [ -d "$NAVDROPDIR" ] && put "$NAVMADE" "$NAVDROP" 644
}
part_on() {    # our part of the shared LD_PRELOAD list of the Android Auto service, and its place in it
    if [ ! -f "$PART" ] || [ "$(cat "$PART")" != "$USBLIB" ]; then
        if mkdir -p "$D/preload" && echo "$USBLIB" > "$PART"; then say "our part of the shared LD_PRELOAD list: $PART"
        else fail "cannot write $PART"; fi
    fi
    if [ ! -f "$ORDER" ] || [ "$(cat "$ORDER")" != "$ORDER_N" ]; then
        if mkdir -p "$D/preload-order" && echo "$ORDER_N" > "$ORDER"; then say "its order in the list: $ORDER_N (before feature 02)"
        else fail "cannot write $ORDER"; fi
    fi
}
part_off() {
    if [ -e "$PART" ]; then
        rm -f "$PART"
        if [ -e "$PART" ]; then fail "cannot remove $PART"; else say "our part of the shared LD_PRELOAD list removed"; fi
    fi
    rm -f "$ORDER"
    rmdir "$D/preload" "$D/preload-order" 2>/dev/null
    return 0
}
sync_list() {  # the framework writes the shared drop-in from the parts of all features
    if [ -f "$SYNC" ]; then
        sh "$SYNC" || fail "the shared LD_PRELOAD list could not be written (the lines with !! above)"
    elif [ -e "$D/DISABLED" ] && ! grep -qF "$USBLIB" "$SHARED" 2>/dev/null && ! grep -qF "$CPLIB" "$CPSHARED" 2>/dev/null; then
        :   # switching off with no framework there (an uninstall when nothing is installed): no list names our libraries
    else
        fail "the framework's $SYNC is missing - run install.sh of this feature again"
    fi
}
units_off() {  # units_off <why> <unit>...: stopped (the cluster goes back to the NAC map now), units and links away
    uo_why=$1; shift
    for u in "$@"; do
        if [ -e "$SYSD/$u" ] || [ -L "$WANTSDIR/$u" ] || [ -e "$WANTSDIR/$u" ]; then
            systemctl stop "$u" 2>/dev/null
        fi
        for f in "$WANTSDIR/$u" "$SYSD/$u"; do
            [ -e "$f" ] || [ -L "$f" ] || continue
            rw; rm -f "$f"
            if [ -e "$f" ] || [ -L "$f" ]; then fail "cannot remove $f"; else say "$uo_why - removed $f"; fi
        done
    done
}
first_lib() { sed -n 's/^Environment="LD_PRELOAD=\([^ "]*\).*$/\1/p' "$SHARED" 2>/dev/null; }
# FULL_HEIGHT of the config: an even number 16...480 - at most three digits,
# no zero in front (the shells do not agree on what such a number is).
# The same lines are in cluster-run.sh, which hands the number to the display program.
full_height_ok() {
    case "$1" in ''|0*|*[!0-9]*|????*) return 1 ;; esac
    case "$1" in *[02468]) ;; *) return 1 ;; esac
    [ "$1" -ge 16 ] && [ "$1" -le 480 ]
}

PICTURE=""; SRC_FULL=0,62,800,354; SRC_WINDOW=120,80,560,342; ONLY_OFF_SCREEN=0; HIDE_UNMAPPED=1; EXTRA=""; CLUSTER_PICTURE=1; TURNS=17
CARPLAY=1; CARPLAY_PICTURE=""; FULL_HEIGHT=354
CARPLAY_CLUSTER_FPS=15; CARPLAY_MAIN_FPS=25       # version 7; a config of an older package has no such lines
CARPLAY_CLUSTER_WINDOW=2; CARPLAY_CLUSTER_TCP_KB=32; CARPLAY_CLUSTER_CATCHUP_MS=700   # version 9, as those
[ -r "$D/config" ] && . "$D/config"

if [ "$1" = "--status" ]; then
    say "state: $([ -e "$D/DISABLED" ] && echo "DISABLED (switched off)" || echo "on")$([ "$CLUSTER_PICTURE" = 0 ] && echo "; CLUSTER_PICTURE=0 - the link alone: no decoder, no display program, no navigation hook")$([ "$CLUSTER_PICTURE" = 2 ] && echo "; CLUSTER_PICTURE=2 - decoded but not drawn: no display program, no navigation hook")"
    say "  config: PICTURE=\"$PICTURE\" SRC_FULL=$SRC_FULL FULL_HEIGHT=$FULL_HEIGHT SRC_WINDOW=$SRC_WINDOW ONLY_OFF_SCREEN=$ONLY_OFF_SCREEN HIDE_UNMAPPED=$HIDE_UNMAPPED TURNS=$TURNS EXTRA=\"$EXTRA\" ($D/config)"
    if full_height_ok "$FULL_HEIGHT"; then
        [ "$FULL_HEIGHT" -eq 354 ] || say "  full view: FULL_HEIGHT=$FULL_HEIGHT - the picture takes $FULL_HEIGHT rows of the cluster's frame (354 without the setting)"
    else say "  full view: FULL_HEIGHT=$FULL_HEIGHT is not an even number 16...480 - taken as 354"; fi
    case "$TURNS" in
        0)  say "  maneuvers: TURNS=0 - the phone's maneuvers are not shown on the cluster's navigation widget" ;;
        15) say "  maneuvers: TURNS=15 - on the cluster's navigation widget, the phone is asked as the NAC's library asks (protocol 1.5: the arrow, the distance, the road)" ;;
        17) say "  maneuvers: TURNS=17 - on the cluster's navigation widget, the phone is told protocol 1.7 (also lanes and the arrival line with Google Maps)" ;;
        *)  say "  maneuvers: TURNS=$TURNS is not 0, 15 or 17 - taken as 0" ;;
    esac
    if [ -f "$SHARED" ] && grep -qF "$USBLIB" "$SHARED"; then
        if [ "$(first_lib)" = "$USBLIB" ]; then sh_t="in it, first"; else sh_t="in it, but NOT first (sh $D/feature-apply.sh puts it right)"; fi
    else sh_t="NOT in it"; fi
    say "  link library: our part $PART: $(present "$PART"), order $(cat "$ORDER" 2>/dev/null || echo "not set"); the shared drop-in $SHARED: $(present "$SHARED"), our library $sh_t"
    say "  in $T for the next phone session: mode \"$(cat "$MODE" 2>/dev/null)\"; picture \"$(cat "$VIDEO" 2>/dev/null)\"; our keys: $(for k in $KEYS; do [ -s "$T/$k" ] && printf 'yes ' || printf 'NO '; done)(kept in $D/keys: $(for k in $KEYS; do [ -s "$D/keys/$k" ] && printf 'yes ' || printf 'NO '; done))"
    for u in $UNITS; do
        say "  unit $SYSD/$u: $(present "$SYSD/$u"), enabled: $(present "$WANTSDIR/$u")"
    done
    say "  program files: $(present "$D/libnacu06usb.so") / $(present "$D/libnacu06dec.so") / $(present "$D/nacu06-clustermap") / $(present "$D/libnacu06nomap.so") / $(present "$D/libnacu06nav.so")"
    if [ "$HIDE_UNMAPPED" = 1 ] || [ "$TURNS" = 15 ] || [ "$TURNS" = 17 ] || [ -e "$NAVDROP" ]; then
        say "  navigation drop-in (no \"Area not mapped\" over our picture; the maneuvers)  $NAVDROP: $(present "$NAVDROP")$([ -f "$NAVDROP" ] && echo ", it loads: $(sed -n 's/^Environment="LD_PRELOAD=\(.*\)"$/\1/p' "$NAVDROP" | sed "s|/opt/nac-unchained/features/$ID/||g")")"
    else
        say "  navigation hooks: switched off in the config (HIDE_UNMAPPED=$HIDE_UNMAPPED, TURNS=$TURNS), the drop-in is not there"
    fi
    case "$CARPLAY" in
        0) say "  CarPlay: CARPLAY=0 - the CarPlay service stays stock, no map of the iPhone on the cluster" ;;
        1) if [ "$CLUSTER_PICTURE" = 1 ]; then say "  CarPlay: CARPLAY=1 - the map of the iPhone on the cluster (CARPLAY_PICTURE=\"$CARPLAY_PICTURE\"$([ -z "$CARPLAY_PICTURE" ] && echo ": the seen part is SRC_FULL"))"
           else say "  CarPlay: CARPLAY=1, but CLUSTER_PICTURE=$CLUSTER_PICTURE - nothing is drawn on the cluster, the CarPlay service stays stock"; fi ;;
        *) say "  CarPlay: CARPLAY=$CARPLAY is not 0 or 1 - taken as 0" ;;
    esac
    if [ "$CARPLAY" = 1 ] && [ "$CLUSTER_PICTURE" = 1 ]; then
        if fps_ok "$CARPLAY_CLUSTER_FPS"; then st_c=$CARPLAY_CLUSTER_FPS; else st_c="\"$CARPLAY_CLUSTER_FPS\" (not a number 1...60: 15 is used)"; fi
        grep -q '^CARPLAY_CLUSTER_FPS=' "$D/config" 2>/dev/null || st_c="$st_c (the line is not in the config: the default)"
        if [ "$CARPLAY_MAIN_FPS" = 0 ]; then st_m="0 (as the receiver tells it: 30)"
        elif fps_ok "$CARPLAY_MAIN_FPS"; then st_m=$CARPLAY_MAIN_FPS
        else st_m="\"$CARPLAY_MAIN_FPS\" (not 0 or a number 1...60: 25 is used)"; fi
        grep -q '^CARPLAY_MAIN_FPS=' "$D/config" 2>/dev/null || st_m="$st_m (the line is not in the config: the default)"
        say "  CarPlay pictures a second at most, as the iPhone is told: the cluster CARPLAY_CLUSTER_FPS=$st_c, the main screen CARPLAY_MAIN_FPS=$st_m"
        say "  CarPlay map on the cluster kept close to the iPhone - A (the window to the decoder, the room of the stream): $(lag_status CARPLAY_CLUSTER_WINDOW "$CARPLAY_CLUSTER_WINDOW" 1 32 2), $(lag_status CARPLAY_CLUSTER_TCP_KB "$CARPLAY_CLUSTER_TCP_KB" 16 4096 32); B (the catch-up): $(lag_status CARPLAY_CLUSTER_CATCHUP_MS "$CARPLAY_CLUSTER_CATCHUP_MS" 200 10000 700)"
    fi
    if [ -f "$CPSHARED" ] && grep -qF "$CPLIB" "$CPSHARED"; then cp_t="in it"; else cp_t="NOT in it"; fi
    say "  CarPlay library: our part $CPPART: $(present "$CPPART"); the shared drop-in $CPSHARED: $(present "$CPSHARED"), our library $cp_t; in $T for the CarPlay service: \"$(cat "$CPSWITCH" 2>/dev/null)\""
    say "  CarPlay decoder: unit $SYSD/$CPDECUNIT: $(present "$SYSD/$CPDECUNIT"), enabled: $(present "$WANTSDIR/$CPDECUNIT"); files: $(present "$D/libnacu06cpalt.so") / $(present "$D/nacu06-cpdec")"
    if [ -z "$R" ]; then
        cp_p=""
        for cp_d in /proc/[0-9]*; do
            cp_c=""; { read -r cp_c < "$cp_d/comm"; } 2>/dev/null
            [ "$cp_c" = conn_DigitalIPo ] && cp_p=${cp_d##*/}
        done
        if [ -z "$cp_p" ]; then cp_t="the CarPlay service does not run"
        elif grep -q libnacu06cpalt "/proc/$cp_p/maps" 2>/dev/null; then cp_t="loaded in the CarPlay service"
        else cp_t="NOT loaded in the CarPlay service (it gets it when the service starts - reboot)"; fi
        say "  running now: CarPlay library $cp_t; CarPlay decoder $(systemctl is-active $CPDECUNIT 2>&1)"
        [ -f "$T/nacu06-cpalt.log" ] && grep -E "the receiver is|words not understood|could not put" "$T/nacu06-cpalt.log" | tail -n 1 | sed "s/^/$ID:   the CarPlay library's last words: /"
        [ -f "$T/nacu06-cpalt.log" ] && grep -E "since the last line|in all: the most behind" "$T/nacu06-cpalt.log" | tail -n 1 | sed "s/^/$ID:   the CarPlay map's last measure: /"
        p=$(pidof conn_AndroidAutoProjection.out 2>/dev/null | cut -d' ' -f1)
        if [ -z "$p" ]; then t="the Android Auto service does not run"
        elif grep -q libnacu06usb "/proc/$p/maps" 2>/dev/null; then t="loaded in the Android Auto service"
        else t="NOT loaded in the Android Auto service (it gets it when the service starts - reboot)"; fi
        say "  running now: link library $t"
        say "  running now: decoder $(systemctl is-active nacu06-decoder.service 2>&1), display program $(pidof nacu06-clustermap >/dev/null 2>&1 && echo running || echo "not running"); frame file $T/nacu06-cluster-frame $(present "$T/nacu06-cluster-frame")"
        n=$(pidof NavigationApp 2>/dev/null | cut -d' ' -f1)
        if [ -z "$n" ]; then h="the navigation does not run"
        elif grep -q libnacu06nomap "/proc/$n/maps" 2>/dev/null; then h="loaded in the navigation"
        else h="NOT loaded in the navigation (it gets it when the navigation starts - reboot)"; fi
        say "  running now: navigation hook $h; flag $FLAG: $(cat "$FLAG" 2>/dev/null || echo "none (our picture is not on the cluster)")"
        if [ -z "$n" ]; then h="the navigation does not run"
        elif grep -q libnacu06nav "/proc/$n/maps" 2>/dev/null; then h="loaded in the navigation"
        else h="NOT loaded in the navigation (it gets it when the navigation starts - reboot)"; fi
        say "  running now: maneuver hook $h; the link's command file $TURNSFILE: $(present "$TURNSFILE")"
        [ -f "$T/nacu06-usb.log" ] && grep -E "the cluster's picture|picture settings are refused|certificate authority and the key|cannot be read" "$T/nacu06-usb.log" | tail -n 2 | sed "s/^/$ID:   the link's last words: /"
    fi
    exit 0
fi

if [ -e "$D/DISABLED" ]; then
    units_off DISABLED $UNITS $CPDECUNIT
    part_off
    cppart_off
    sync_list
    drop_dir "$WANTSDIR" "$MADE_WANTS"
    nomap_off
    runtime_off
else
    [ "$CLUSTER_PICTURE" = 0 ] && MODE_WORDS="link"     # the link alone: the phone is not told about a cluster display
    # ---- the phone's maneuvers on the cluster's own navigation widget (TURNS): the link gets its word only when the
    # hook that draws them can be loaded into the navigation - otherwise the phone would be told of a widget nobody fills
    TURNS_ON=0
    case "$TURNS" in
        0) ;;
        15|17)
            if [ "$CLUSTER_PICTURE" != 1 ]; then :      # the link alone / decoded but not drawn: no maneuvers either
            elif [ ! -f "$D/libnacu06nav.so" ]; then fail "$D/libnacu06nav.so is missing - run install.sh again (no maneuvers on the cluster until then)"
            elif nav_known; then TURNS_ON=$TURNS
            else fail "the navigation libraries are not known ones (NAC 44.07.33.32 or 44.06.44.22) - no maneuvers on the cluster (TURNS=0 in the config ends this message)"
            fi ;;
        *) fail "TURNS in $D/config must be 0, 15 or 17 (it is \"$TURNS\") - no maneuvers on the cluster" ;;
    esac
    [ "$TURNS_ON" = 15 ] && MODE_WORDS="$MODE_WORDS turns"
    [ "$TURNS_ON" = 17 ] && MODE_WORDS="$MODE_WORDS turns17"
    [ "$TURNS_ON" = 0 ] && rm -f "$TURNSFILE"
    runtime_on                              # first: before the Android Auto service can start
    if [ -f "$D/libnacu06usb.so" ]; then part_on; else fail "$D/libnacu06usb.so is missing - run install.sh again"; fi
    # ---- CarPlay (CARPLAY): the map of the iPhone on the cluster. Our library goes into the CarPlay service only
    # when everything that shows its pictures is there and the receiver is the known one - otherwise the iPhone
    # would be told of a screen nobody shows (or a receiver we do not know would be touched)
    CP_ON=0
    case "$CARPLAY" in
        0) ;;
        1)
            if [ "$CLUSTER_PICTURE" != 1 ]; then :      # the link alone / decoded but not drawn: no CarPlay map either
            elif [ ! -f "$D/libnacu06cpalt.so" ] || [ ! -f "$D/nacu06-cpdec" ] || [ ! -f "$D/$CPDECUNIT" ]; then
                fail "$D/libnacu06cpalt.so, nacu06-cpdec or $CPDECUNIT is missing - run install.sh again (no CarPlay map on the cluster until then)"
            elif cp_known; then CP_ON=1
            else fail "the CarPlay receiver is not a known one (NAC 44.07.33.32 or 44.06.44.22) - no CarPlay map on the cluster, the CarPlay service stays stock (CARPLAY=0 in the config ends this message)"
            fi ;;
        *) fail "CARPLAY in $D/config must be 0 or 1 (it is \"$CARPLAY\") - no CarPlay map on the cluster" ;;
    esac
    if [ "$CP_ON" = 1 ]; then
        CP_WORDS=""
        if [ -n "$CARPLAY_PICTURE" ]; then
            if cp_words_ok "$CARPLAY_PICTURE"; then
                cp_nofps "$CARPLAY_PICTURE"
                [ "$CP_FPSWORD" = 1 ] && say "fps in CARPLAY_PICTURE is not used (since version 7 of feature-apply.sh) - the cluster's pictures a second are CARPLAY_CLUSTER_FPS"
            else fail "CARPLAY_PICTURE in $D/config is not words name=number with the names: $CP_NAMES - the part of SRC_FULL is used"; fi
        fi
        [ -n "$CP_WORDS" ] || CP_WORDS=$(cp_src "$SRC_FULL")
        # the pictures a second as the iPhone is told: the cluster's always, the main screen's unless it is 0
        if fps_ok "$CARPLAY_CLUSTER_FPS"; then CP_CF=$CARPLAY_CLUSTER_FPS
        else CP_CF=15; fail "CARPLAY_CLUSTER_FPS in $D/config must be a number 1...60 (it is \"$CARPLAY_CLUSTER_FPS\") - 15 is used"; fi
        CP_MF=""
        if [ "$CARPLAY_MAIN_FPS" = 0 ]; then :          # the main screen as the receiver tells it (30)
        elif fps_ok "$CARPLAY_MAIN_FPS"; then CP_MF=$CARPLAY_MAIN_FPS
        else CP_MF=25; fail "CARPLAY_MAIN_FPS in $D/config must be 0 or a number 1...60 (it is \"$CARPLAY_MAIN_FPS\") - 25 is used"; fi
        # how far the map on the cluster may fall behind the iPhone (version 9): A - the window to the decoder and
        # the room of the stream, B - the catch-up with a key picture; 0 = that part off
        lag_word "$CARPLAY_CLUSTER_WINDOW" 1 32 2; CP_WIN=$LW
        [ "$LW_BAD" = 1 ] && fail "CARPLAY_CLUSTER_WINDOW in $D/config must be 0 or a number 1...32 (it is \"$CARPLAY_CLUSTER_WINDOW\") - 2 is used"
        lag_word "$CARPLAY_CLUSTER_TCP_KB" 16 4096 32; CP_TQ=$LW
        [ "$LW_BAD" = 1 ] && fail "CARPLAY_CLUSTER_TCP_KB in $D/config must be 0 or a number 16...4096 (it is \"$CARPLAY_CLUSTER_TCP_KB\") - 32 is used"
        lag_word "$CARPLAY_CLUSTER_CATCHUP_MS" 200 10000 700; CP_KEY=$LW
        [ "$LW_BAD" = 1 ] && fail "CARPLAY_CLUSTER_CATCHUP_MS in $D/config must be 0 or a number 200...10000 (it is \"$CARPLAY_CLUSTER_CATCHUP_MS\") - 700 is used"
        tmp_put "on${CP_WORDS:+ $CP_WORDS} fps=$CP_CF${CP_MF:+ mfps=$CP_MF} win=$CP_WIN tq=$CP_TQ key=$CP_KEY" "$CPSWITCH"     # before the CarPlay service can start
        cppart_on
    else
        rm -f "$CPSWITCH"
        cppart_off
    fi
    sync_list
    # the framework of version 1 knows no order and would put feature 02 in front of us
    case "$(sed -n 's/^Environment="LD_PRELOAD=\(.*\)"$/\1/p' "$SHARED" 2>/dev/null)" in
        *02-wireless-aa*"$USBLIB"*)
            fail "in $SHARED the library of feature 02 stands before ours - a phone over Wi-Fi gets no link (and no cluster picture); is the framework older than its version 2? Copy the whole current NAC_UNCHAINED folder and run install.sh again" ;;
    esac
    ON_UNITS=$UNITS; DRAWN=1
    if [ "$CLUSTER_PICTURE" = 2 ]; then
        units_off "CLUSTER_PICTURE=2" nacu06-clustermap.service
        ON_UNITS=nacu06-decoder.service; DRAWN=0
    fi
    if [ "$CP_ON" = 1 ]; then ON_UNITS="$ON_UNITS $CPDECUNIT"
    else units_off "no CarPlay map" $CPDECUNIT; fi
    if [ "$CLUSTER_PICTURE" = 0 ]; then
        units_off "CLUSTER_PICTURE=0" $UNITS
        drop_dir "$WANTSDIR" "$MADE_WANTS"
        nomap_off
    else
    for u in $ON_UNITS; do
        [ -f "$D/$u" ] || { fail "$D/$u is missing - run install.sh again"; continue; }
        put "$D/$u" "$SYSD/$u" 644
        if [ ! -L "$WANTSDIR/$u" ] && [ ! -e "$WANTSDIR/$u" ]; then
            rw
            if [ ! -d "$WANTSDIR" ]; then mkdir -p "$WANTSDIR" && : > "$MADE_WANTS"; fi
            if ln -s "../$u" "$WANTSDIR/$u" 2>/dev/null; then say "enabled $u"
            else fail "cannot enable $u ($WANTSDIR/$u)"; fi
        fi
    done
    # ---- our drop-in for the navigation: no "Area not mapped" on the cluster while our picture is there
    # (libnacu06nomap.so), and the maneuvers (libnacu06nav.so) - each only when asked for ----
    NAVLIBS=""
    if [ "$DRAWN" = 1 ] && [ "$HIDE_UNMAPPED" = 1 ] && [ -f "$D/libnacu06nomap.so" ]; then
        if nav_known; then NAVLIBS=$NOMAPLIB
        else fail "the navigation libraries are not known ones (NAC 44.07.33.32 or 44.06.44.22) - \"Area not mapped\" stays as stock (HIDE_UNMAPPED=0 in the config ends this message)"
        fi
    fi
    [ "$TURNS_ON" != 0 ] && NAVLIBS="$NAVLIBS${NAVLIBS:+ }$NAVLIB"
    if [ -n "$NAVLIBS" ]; then navdrop_on "$NAVLIBS"; else nomap_off; fi
    [ "$DRAWN" = 1 ] && [ "$HIDE_UNMAPPED" = 1 ] || rm -f "$FLAG"
    fi
fi

if [ "$changed" = 1 ]; then
    sync
    systemctl daemon-reload 2>/dev/null
fi
[ "$FAILS" = 0 ]
