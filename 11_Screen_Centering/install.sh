#!/bin/sh
# Install the fbvshift screen-centering watcher.
# Run as root from the folder that contains this script (copied onto the NAC):
#     sh install.sh [VSHIFT] [HSHIFT]      (defaults: 4 8)
#   VSHIFT = lines up (upper-=N, lower+=N); HSHIFT = px left (left-=N, right+=N)
#
# Recovery (SSH stays up even if the display is wrong):
#   touch /Data/mnt-wt/fbvshift/DISABLED && sync && reboot -f     # temporary off
#   sh uninstall.sh && reboot -f                                  # full removal

set -e
HERE=$(cd "$(dirname "$0")" && pwd)
D=/Data/mnt-wt/fbvshift
VSHIFT="${1:-4}"
HSHIFT="${2:-8}"

mkdir -p "$D"
cp "$HERE/bin/fbvshift" "$D/fbvshift"
chmod +x "$D/fbvshift"
echo "$VSHIFT" > "$D/shift"
echo "$HSHIFT" > "$D/hshift"

cat > "$D/run.sh" <<'EOF'
#!/bin/sh
[ -e /Data/mnt-wt/fbvshift/DISABLED ] && exit 0
V=$(cat /Data/mnt-wt/fbvshift/shift 2>/dev/null || echo 4)
H=$(cat /Data/mnt-wt/fbvshift/hshift 2>/dev/null || echo 8)
exec /Data/mnt-wt/fbvshift/fbvshift --watch --shift "$V" --hshift "$H" --interval 500 >/tmp/fbvshift.log 2>&1
EOF
chmod +x "$D/run.sh"

mount -o remount,rw / 2>/dev/null || true

cat > /etc/systemd/system/nacu-fbvshift.service <<'EOF'
[Unit]
Description=fb timing shift watcher (screen centering)
After=local-fs.target

[Service]
Type=simple
ExecStart=/Data/mnt-wt/fbvshift/run.sh
Restart=on-failure

[Install]
WantedBy=basic.target
EOF

# start early so the picture is centered by the first frame
rm -f /etc/systemd/system/unfocussed.target.wants/nacu-fbvshift.service
mkdir -p /etc/systemd/system/basic.target.wants
ln -sf /etc/systemd/system/nacu-fbvshift.service \
       /etc/systemd/system/basic.target.wants/nacu-fbvshift.service
sync

echo "=== installed; vshift=$(cat "$D/shift") hshift=$(cat "$D/hshift") ==="
echo "reboot to apply. Tune: edit $D/shift and $D/hshift, then reboot."
