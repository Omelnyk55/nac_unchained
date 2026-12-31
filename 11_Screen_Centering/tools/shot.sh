#!/bin/sh
# NAC framebuffer screenshot helper (v2).
# Dumps ALL framebuffers (fb0..fb3, read-only) + graphics info into /tmp/nacshot/.
# Optional arg = a label, saved into label.txt (to tell captures apart on the PC).
# Convert each fbN.raw on a PC using info.txt (its virtual_size x bpp).
# Run over SSH while the screen you want (native UI, or CarPlay) is visible.

OUT=/tmp/nacshot
rm -rf "$OUT"
mkdir -p "$OUT"
INFO="$OUT/info.txt"
[ -n "$1" ] && echo "$1" > "$OUT/label.txt"

{
  echo "== date =="; date 2>/dev/null
  [ -n "$1" ] && echo "== label == $1"
  echo
  echo "== /dev/fb* =="; ls -la /dev/fb* 2>/dev/null
  echo "== /dev/dri =="; ls -la /dev/dri/* 2>/dev/null
  echo
  for fb in /sys/class/graphics/fb0 /sys/class/graphics/fb1 /sys/class/graphics/fb2 /sys/class/graphics/fb3; do
    [ -d "$fb" ] || continue
    echo "== $fb =="
    for k in virtual_size stride bits_per_pixel name modes state blank rotate; do
      printf '  %s=%s\n' "$k" "$(cat "$fb/$k" 2>/dev/null)"
    done
  done
} > "$INFO" 2>&1

# machine-readable geometry per fb + raw dumps (read-only; safe)
i=0
while [ $i -le 3 ]; do
  dev="/dev/fb$i"
  sys="/sys/class/graphics/fb$i"
  if [ -r "$dev" ]; then
    cat "$sys/virtual_size"   > "$OUT/fb${i}.virtual_size"   2>/dev/null
    cat "$sys/bits_per_pixel" > "$OUT/fb${i}.bits_per_pixel" 2>/dev/null
    cat "$sys/stride"         > "$OUT/fb${i}.stride"         2>/dev/null
    dd if="$dev" of="$OUT/fb${i}.raw" bs=1048576 2>>"$OUT/dd.log"
    printf 'fb%s.raw bytes: %s\n' "$i" "$(wc -c < "$OUT/fb${i}.raw" 2>/dev/null)" >> "$INFO"
  fi
  i=$((i + 1))
done

echo "=== done ==="
cat "$INFO"
echo
ls -la "$OUT"
