# Screen Centering (fbvshift)

Re-centers the whole NAC picture on units where it sits a few pixels off
(too low and/or too far right). The offset is in the panel's **video timing**
(scanout), not in any app — so it affects **everything**: the native UI, Apple
CarPlay, Android Auto and the reversing camera. This feature nudges the
framebuffer timing so the image lands where it should, and keeps it nudged.

Tested on a Peugeot 5008 (P87) with NAC Wave 4 WHD (1920×720), firmware
`44.07.33.32_NAC-r0`. The mechanism is generic; the shift amounts are
unit/panel specific and are meant to be tuned (see **Tuning**).

## The problem

On some WHD units the factory screen calibration (`Calibration_Fct_VIDEOTIMING`,
applied at boot by `DisplayConfigurationService`) uses a vertical back porch that
is a few lines too large, so the picture is pushed down (and on this unit also a
little to the right). Because it is the scanout, it is global:

```
fb0 content is full 1920×720, but on the glass:
  - a few unused pixels at the top / left
  - the picture clipped at the bottom / right
```

Only the whole-screen timing can move it — no per-app patch (CarPlay fullscreen,
etc.) can, because the picture is already drawn correctly in the framebuffer.

## What it does

A tiny static ARM binary, `fbvshift`, reads the fb0 `fb_var_screeninfo` and
re-applies it with:

```
upper_margin -= VSHIFT   lower_margin += VSHIFT    # move the picture UP
left_margin  -= HSHIFT   right_margin += HSHIFT    # move the picture LEFT
```

Total H/V lines are unchanged, so **pixel clock and refresh rate do not change** —
only the active region's position on the panel moves. The change is runtime-only:
a reboot always restores the factory timing.

### Why a watcher, started early

Two facts about this platform (i.MX6, `mxc_sdc_fb`):

1. The NAC **re-sets the stock timing on display events** (boot, CarPlay/AA
   connect, the reversing camera). A one-shot apply does not survive them.
2. Re-applying the timing **while the compositor is actively drawing tears/rolls
   the image**. Applying it right after a reset — before/while the display
   re-initialises — is clean.

So `fbvshift --watch` runs as a service that, every 0.5 s, checks the timing and
re-applies the shift whenever it finds the stock values again. It locks its
target from the first stock read, and only writes when the timing differs from
the target (it does not spam the controller). The service is wanted by
`basic.target` so it starts early and the correction is in place by the time the
first frame is shown.

## Install

Copy this folder onto the NAC (FTP, USB or `tar | ssh`) and run, as root:

```sh
sh install.sh [VSHIFT] [HSHIFT]      # defaults: 4 8
```

Then reboot. `VSHIFT` moves the picture up that many lines, `HSHIFT` moves it
left that many pixels. The maximum is the current `upper_margin` / `left_margin`
(0 can destabilise sync on this driver — stay ≥1).

A prebuilt `bin/fbvshift` (ARM, static, musl) is included. To rebuild from
`src/fbvshift.c` with [zig](https://ziglang.org/):

```sh
zig cc -target arm-linux-musleabihf -mcpu=cortex_a9 -static -Os -o bin/fbvshift src/fbvshift.c
```

## Tuning

Check the current timing first:

```sh
/Data/mnt-wt/fbvshift/fbvshift --show
```

Change the amounts without reinstalling — edit the two files and reboot:

```sh
echo 4  > /Data/mnt-wt/fbvshift/shift     # vertical (lines up)
echo 8  > /Data/mnt-wt/fbvshift/hshift    # horizontal (px left)
sync && reboot -f
```

## Disable / remove

```sh
# temporary off (keeps everything, factory timing on next boot):
touch /Data/mnt-wt/fbvshift/DISABLED && sync && reboot -f

# full removal:
sh uninstall.sh && reboot -f
```

Recovery is always possible over SSH even if the display is wrong, because the
system and SSH keep running — only the picture is affected, and any bad value is
undone by a reboot.

## Limits

- Max shift is bounded by the stock `upper_margin` / `left_margin`.
- The amounts are unit/panel specific — read `--show` and tune.
- Runtime-only by design: never writes the signed calibration store, never
  touches the bootloader/kernel. A reboot without the service = stock timing.

## Bonus: `tools/shot.sh`

A read-only framebuffer screenshot helper (dumps `/dev/fb0..fb3` + geometry to
`/tmp/nacshot/`, convert to PNG on a PC). Handy for diagnosing display issues —
it is what was used to measure the offset here.
