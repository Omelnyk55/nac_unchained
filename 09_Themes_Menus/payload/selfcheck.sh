#!/bin/sh
# ============================================================================
# NAC UNCHAINED - 09 Themes Menus - selfcheck.sh (version 1.0.1, 07.12: two lines
# on the screen when it passes - what it saw goes into its log and is shown only
# when it fails; version 1, 01.12)
# The whole chain of 09 on the running NAC, without touching anything the
# interface sees. Run as
#     unshare -m sh selfcheck.sh
# (install.sh does it before it switches the feature on; by hand:
#  sh feature-apply.sh --selfcheck). In that mount namespace of its own:
#  1. refuses to do anything unless it really is in a namespace of its own;
#  2. cuts the namespace off (mount --make-rprivate /) so that no mount made
#     here can reach the real system, then makes it shared again inside
#     (--make-rshared /) so that mounts propagate here the way they do at boot;
#  3. takes off what it inherited of ours (when 09 is active on this boot) -
#     only in this namespace - and runs apply.sh as the boot does (the stop
#     "interface already running" is skipped only in a namespace of its own;
#     the boot guard and its state are never touched);
#  4. preloads nacu09-nscall.so into /bin/true: it opens the theme module at the
#     stock path (the wrapper here) with RTLD_NOW and asks for slots 7, 8, 3 and
#     5 the way an interface process does; the wrapper loads the stock copy,
#     registers the style colours of 7 and 8 and works on a real BLUE object.
#     Every one of those lines must be in the wrapper log.
# When this shell ends, the namespace and every mount in it are gone.
# Log: ${NACU_TMP:-/tmp}/nacu09-selfcheck.log - the two namespaces, the lines of
# apply.sh and of the wrapper; on the screen only when something failed.
# Exit code 0 = "selfcheck OK". NACU_ROOT / NACU_TMP / NACU09_TRUE /
# NACU_PRELOAD_VAR are only for tests on a PC.
# ============================================================================
R=${NACU_ROOT:-}
TMPD=${NACU_TMP:-/tmp}
ID=09-themes-menus
D=$R/opt/nac-unchained/features/$ID
WRAPLOG=$TMPD/nacu09-pixelwrap.log
SCLOG=$TMPD/nacu09-selfcheck.log
details() {   # when it fails: everything the selfcheck saw (its log)
    sed "s/^/$ID:   /" "$SCLOG" 2>/dev/null
}

a=$(readlink "$R/proc/self/ns/mnt" 2>/dev/null)
b=$(readlink "$R/proc/1/ns/mnt" 2>/dev/null)
if [ -z "$a" ] || [ -z "$b" ] || [ "$a" = "$b" ]; then
    echo "$ID: !! selfcheck: not in a mount namespace of its own ('$a' / '$b') - stopped, nothing done"
    exit 1
fi
if ! mount --make-rprivate /; then
    echo "$ID: !! selfcheck: cannot cut this namespace off (make-rprivate) - stopped, nothing done"
    exit 1
fi
if ! mount --make-rshared /; then
    echo "$ID: !! selfcheck: cannot make this namespace shared (make-rshared) - stopped, nothing done"
    exit 1
fi
: > "$SCLOG"
echo "selfcheck in a mount namespace of its own ($a, the system: $b), cut off" >> "$SCLOG"

sh "$D/apply.sh" undo > /dev/null          # what we inherited of ours: off, here only
NACU09_IGNORE_UI=1 sh "$D/apply.sh" selfcheck > /dev/null
if ! grep -q "done - a reboot" "$SCLOG"; then
    details
    echo "$ID: !! selfcheck: the mounts of 09 did NOT apply"
    exit 1
fi

before=$(wc -l < "$WRAPLOG" 2>/dev/null)
before=${before:-0}
env "${NACU_PRELOAD_VAR:-LD_PRELOAD}=$D/nacu09-nscall.so" ${NACU09_TRUE:-/bin/true}
rc=$?
new=$(tail -n +$((before + 1)) "$WRAPLOG" 2>/dev/null)
{ echo "the wrapper in the selfcheck helper (exit code $rc):"; [ -z "$new" ] || echo "$new"; } >> "$SCLOG"
bad=
[ "$rc" = 0 ] || bad="$bad helper-exit-$rc"
echo "$new" | grep -q "stock module loaded and checked" || bad="$bad stock-module"
echo "$new" | grep -q "style colours 7/8 registered" || bad="$bad style-colours"
echo "$new" | grep -E -q "getAmbiance\(6\) -> BLUE as SAPPHIRE: folders ambiance_7/ \(10\), colours [1-9][0-9]* of [1-9][0-9]* recoloured" || bad="$bad slot-7"
echo "$new" | grep -E -q "getAmbiance\(7\) -> BLUE as CASHMERE: folders ambiance_8/ \(10\), colours [1-9][0-9]* of [1-9][0-9]* recoloured" || bad="$bad slot-8"
echo "$new" | grep -q "getAmbiance(2) -> stock 4" || bad="$bad slot-3"
echo "$new" | grep -q "getAmbiance(4) -> stock 2" || bad="$bad slot-5"
echo "$new" | grep -q "!!" && bad="$bad wrapper-complains"
if [ -n "$bad" ]; then
    details
    echo "$ID: !! selfcheck: the wrapper did not do everything:$bad"
    exit 1
fi
echo "$ID: selfcheck: our 4 mounts laid over and checked; the wrapper: the stock module loaded, slots 3/5 swapped, 7 SAPPHIRE, 8 CASHMERE"
echo "$ID: selfcheck OK - the whole chain works (in a mount namespace of its own; nothing the interface sees was changed); log: $SCLOG"
exit 0
