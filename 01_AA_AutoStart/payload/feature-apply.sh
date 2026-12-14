#!/bin/sh
# ============================================================================
# NAC UNCHAINED - 01 AA AutoStart - feature-apply.sh
# Idempotent. Run by install.sh and at every boot by nac-unchained.service.
#  - normal:   makes sure the udev rule and the systemd template in /etc are
#              present and identical to the copies in this folder
#  - DISABLED: a file named DISABLED in this folder -> removes them from /etc
# ============================================================================
R=${NACU_ROOT:-}       # only for tests on a PC (empty on the NAC)
D=$R/opt/nac-unchained/features/01-aa-autostart
RULE=$R/etc/udev/rules.d/90-nacu-aa-autoconnect.rules
UNIT=$R/etc/systemd/system/nacu-aa-connect@.service
changed=0

rw() { [ "$changed" = 1 ] || mount -o remount,rw / 2>/dev/null; changed=1; }

put() {   # put <source> <target> <mode>
    cmp -s "$1" "$2" 2>/dev/null && return 0
    rw
    cp "$1" "$2" && chmod "$3" "$2" && echo "01-aa-autostart: installed $2"
}

if [ -e "$D/DISABLED" ]; then
    for f in "$RULE" "$UNIT"; do
        [ -e "$f" ] || continue
        rw; rm -f "$f"; echo "01-aa-autostart: DISABLED - removed $f"
    done
else
    put "$D/90-nacu-aa-autoconnect.rules" "$RULE" 644
    put "$D/nacu-aa-connect@.service"     "$UNIT" 644
fi

if [ "$changed" = 1 ]; then
    sync
    systemctl daemon-reload 2>/dev/null
    udevadm control --reload 2>/dev/null
fi
exit 0
