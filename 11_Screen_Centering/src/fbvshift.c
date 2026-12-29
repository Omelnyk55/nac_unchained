/*
 * fbvshift - read / nudge the vertical+horizontal timing of a Linux fbdev display,
 * and keep it nudged (--watch) because the NAC re-sets the stock timing on display
 * events (boot, CarPlay/AA connect, camera...).
 *
 * V: upper_margin (TVBP) -= N, lower_margin (TVFP) += N   -> picture up N lines
 * H: left_margin  -= N, right_margin += N                 -> picture left N px
 * Total H/V lines unchanged -> pixel clock / refresh unchanged.
 *
 * Runtime only: a reboot restores the factory timing.
 *
 *   fbvshift --show                        # print current timing, change nothing
 *   fbvshift --shift 4 --hshift 8          # apply once
 *   fbvshift --watch --shift 4 --hshift 8  # apply, then re-apply whenever the
 *                                          # timing is reset back to stock (~1/s)
 *   fbvshift --dev /dev/fb0 ...            # pick the fb (default /dev/fb0)
 *   fbvshift --interval 500 ...            # watch poll period in ms (default 1000)
 *
 * The target margins are computed from the FIRST read (which at boot is the stock
 * timing), so the watcher must start before anything shifts it. It only writes when
 * the current margins differ from the target, so it does not spam the controller.
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <fcntl.h>
#include <unistd.h>
#include <stdint.h>
#include <sys/ioctl.h>

struct bitfield { uint32_t offset, length, msb_right; };

struct varinfo {
    uint32_t xres, yres, xres_virtual, yres_virtual, xoffset, yoffset;
    uint32_t bits_per_pixel, grayscale;
    struct bitfield red, green, blue, transp;
    uint32_t nonstd, activate, height, width, accel_flags, pixclock;
    uint32_t left_margin, right_margin, upper_margin, lower_margin;
    uint32_t hsync_len, vsync_len, sync, vmode, rotate, colorspace;
    uint32_t reserved[4];
};

#define FBIOGET_VSCREENINFO 0x4600
#define FBIOPUT_VSCREENINFO 0x4601
#define FB_ACTIVATE_FORCE 128

static void dump(const char *tag, const struct varinfo *v)
{
    printf("%-8s xres=%u yres=%u pixclock=%u | H: left=%u right=%u hsync=%u | V: upper=%u lower=%u vsync=%u | yoff=%u\n",
           tag, v->xres, v->yres, v->pixclock,
           v->left_margin, v->right_margin, v->hsync_len,
           v->upper_margin, v->lower_margin, v->vsync_len, v->yoffset);
}

int main(int argc, char **argv)
{
    const char *dev = "/dev/fb0";
    int shift = 0, hshift = 0, apply = 0, watch = 0, interval = 1000;

    for (int i = 1; i < argc; i++) {
        if (!strcmp(argv[i], "--show")) apply = 0;
        else if (!strcmp(argv[i], "--shift") && i + 1 < argc) { shift = atoi(argv[++i]); apply = 1; }
        else if (!strcmp(argv[i], "--hshift") && i + 1 < argc) { hshift = atoi(argv[++i]); apply = 1; }
        else if (!strcmp(argv[i], "--watch")) { watch = 1; apply = 1; }
        else if (!strcmp(argv[i], "--interval") && i + 1 < argc) { interval = atoi(argv[++i]); }
        else if (!strcmp(argv[i], "--dev") && i + 1 < argc) { dev = argv[++i]; }
        else { fprintf(stderr, "usage: %s [--dev /dev/fbN] [--show | [--watch] --shift N --hshift N] [--interval ms]\n", argv[0]); return 2; }
    }

    int fd = open(dev, O_RDWR);
    if (fd < 0) { perror("open fb"); return 1; }

    struct varinfo v;
    if (ioctl(fd, FBIOGET_VSCREENINFO, &v) < 0) { perror("FBIOGET_VSCREENINFO"); return 1; }
    dump("current", &v);
    if (!apply) return 0;

    /* The target margins are locked lazily from the first STOCK read (xres==1920
     * and the margins not already shifted), so the watcher can be started very
     * early in boot and will simply wait until the real mode is up. */
    int locked = 0;
    long tU = 0, tL = 0, tLf = 0, tRt = 0;

    for (;;) {
        struct varinfo c;
        if (ioctl(fd, FBIOGET_VSCREENINFO, &c) == 0 && c.xres == 1920) {
            if (!locked) {
                /* a sane stock read: not yet shifted (margins big enough to shift) */
                if ((long)c.upper_margin >= shift && (long)c.left_margin >= hshift &&
                    ((int)c.upper_margin != 0 || shift == 0)) {
                    tU = (long)c.upper_margin - shift;
                    tL = (long)c.lower_margin + shift;
                    tLf = (long)c.left_margin - hshift;
                    tRt = (long)c.right_margin + hshift;
                    locked = 1;
                    printf("locked target: upper=%ld lower=%ld left=%ld right=%ld (from stock upper=%u left=%u)\n",
                           tU, tL, tLf, tRt, c.upper_margin, c.left_margin);
                }
            }
            if (locked &&
                (c.upper_margin != (uint32_t)tU || c.lower_margin != (uint32_t)tL ||
                 c.left_margin != (uint32_t)tLf || c.right_margin != (uint32_t)tRt)) {
                c.upper_margin = (uint32_t)tU; c.lower_margin = (uint32_t)tL;
                c.left_margin  = (uint32_t)tLf; c.right_margin = (uint32_t)tRt;
                c.activate = FB_ACTIVATE_FORCE;
                if (ioctl(fd, FBIOPUT_VSCREENINFO, &c) == 0)
                    printf("applied up=%ld lo=%ld lf=%ld rt=%ld\n", tU, tL, tLf, tRt);
                else perror("FBIOPUT_VSCREENINFO");
            }
        }
        if (!watch) break;
        usleep((useconds_t)interval * 1000);
    }
    return 0;
}
