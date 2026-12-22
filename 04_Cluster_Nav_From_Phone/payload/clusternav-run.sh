#!/bin/sh
# ============================================================================
# NAC UNCHAINED - 04 Cluster navigation from the phone - clusternav-run.sh
# Started by nacu-clusternav.service. Waits until the NAC window manager runs
# and the frame tap in the Android Auto service has made its frame file (when
# the Android Auto video started for the first time), then runs nacu-clusternav
# with ./config until the NAC stops. If the program ends, systemd starts this
# script again after 5 s.
# NACU_TMP is only for tests on a PC (empty on the NAC).
# ============================================================================
D=$(cd "$(dirname "$0")" && pwd)
T=${NACU_TMP:-/tmp}
ZOOM=0.71; EDGE=clamp; KEEP_VIDEO=1; ONLY_OFF_SCREEN=1; HIDE_UNMAPPED=1; EXTRA=""
[ -r "$D/config" ] && eval "$(tr -d '\r' < "$D/config")"     # it may have been edited on Windows
# switched off: also on the boot that switches it off (the start of this unit
# may already be planned before the boot hook removed it)
[ -e "$D/DISABLED" ] && exit 0

while [ ! -e "$T/window_manager_started" ] || [ ! -e "$T/nacu04-aa-frame" ]; do
    sleep 2
done

set -- --seconds 0 --stream-only --zoom "$ZOOM" --edge "$EDGE" --log "$T/nacu-clusternav.log"
[ "$KEEP_VIDEO" = 0 ] && set -- "$@" --no-keepfocus
[ "$ONLY_OFF_SCREEN" = 0 ] && set -- "$@" --always
# the flag the navigation hook reads: "1" while our map is on the cluster
rm -f "$T/nacu04-nomap"
[ "$HIDE_UNMAPPED" = 1 ] && set -- "$@" --nomap-flag "$T/nacu04-nomap"
# shellcheck disable=SC2086
exec "$D/nacu-clusternav" "$@" $EXTRA
