# FFmpeg 9.1 in `06_AA_Proxy_Cluster_Map/bin/nacu06-cpdec`

`06_AA_Proxy_Cluster_Map/bin/nacu06-cpdec`, the decoder of the CarPlay map on the instrument cluster, is linked statically with two libraries of FFmpeg 9.1: libavcodec, with only its H.264 decoder and H.264 parser enabled, and libavutil. FFmpeg's source was modified on 29 December 2026, see [Modifications](#modifications).

## Files here

| File | What it is |
|---|---|
| `ffmpeg-9.1.tar.xz` | the complete source code, the release archive byte for byte |
| `ffmpeg-9.1.tar.xz.asc` | FFmpeg's signature of the archive, byte for byte |
| `COPYING.LGPLv2.1` | the GNU Lesser General Public License 2.1, byte for byte from the archive |
| `LICENSE.md` | FFmpeg's own notes on its licensing, byte for byte from the archive |
| `nacu-wide.patch` | the changes made to that source |
| `relink/nacu06-cpdec.o` | NAC UNCHAINED's own part of `nacu06-cpdec` as an object file, to relink the program with a modified FFmpeg (below) |
| `README.md` | this file |

## Where the source comes from

- https://ffmpeg.org/releases/ffmpeg-9.1.tar.xz, released 20 November 2026: 12 557 532 bytes, SHA-256 `1a4d394ae63d190a526cd052eb4415c156b5c5e2df37efab41a7de0b8fde2433`;
- its signature `ffmpeg-9.1.tar.xz.asc` was checked on 1 December 2026 with the FFmpeg release signing key (https://ffmpeg.org/ffmpeg-devel.asc), fingerprint `FCF9 86EA 15E6 E293 A564 4F10 B432 2F04 D676 58D8`.

## License

This build of FFmpeg is under the GNU LGPL version 2.1 or later: it was configured without `--enable-gpl`, `--enable-version3` and `--enable-nonfree`, and its `config.h` says `FFMPEG_LICENSE "LGPL version 2.1 or later"`. NAC UNCHAINED uses it under the LGPL 2.1. The complete text is `COPYING.LGPLv2.1`.

## Modifications

`nacu-wide.patch`, 29 December 2026, under the LGPL 2.1 or later as FFmpeg itself:
- `libavcodec/nacu_wide.h` is new: it takes an 800×480 part out of a wider picture, around the car marker;
- `libavcodec/avcodec.c`: `avcodec_receive_frame()` passes every decoded picture to it. A picture of 800×480 goes on unchanged.

No other file was changed. To apply it: `patch -p1 < ../nacu-wide.patch` in the unpacked `ffmpeg-9.1` folder.

`LICENSE.md` names three files of libavcodec taken from libjpeg (Independent JPEG Group). Two of them, `jfdctfst.c` and `jrevdct.c`, are compiled into `libavcodec.a`, but none of their functions is linked into `nacu06-cpdec` (checked on 20 December 2026).

## How it was built

The published `nacu06-cpdec` (1 704 604 bytes, MD5 `df0ab99f135e2809fa1f392bebca7920`) is version 7 of the program, relinked with the modified FFmpeg as described [below](#relinking-with-a-modified-ffmpeg-lgpl-21-section-6). FFmpeg was configured with the line below, and built with `make` and Zig 0.13.0 on macOS. A second build from the archive and the patch gave the same file byte for byte.

Version 7 before that, with the unmodified FFmpeg:

- Configured with: `--enable-cross-compile --target-os=linux --arch=arm --cpu=generic --pkg-config=false --disable-everything --disable-autodetect --disable-programs --disable-doc --disable-avdevice --disable-avformat --disable-swresample --disable-swscale --disable-avfilter --disable-network --disable-pthreads --disable-debug --disable-stripping --enable-decoder=h264 --enable-parser=h264 --enable-static --disable-shared`. FFmpeg recorded this line in `FFMPEG_CONFIGURATION`. The line also had `--cc`, `--ar`, `--ranlib`, `--nm` and `--host-cc`, which named small wrappers on the author's PC: Zig 0.13.0 for `arm-linux-musleabihf` with `-mcpu=cortex_a9`, and for the host.
- `configure` enabled NEON, VFP and ARMv6 and disabled threads. 215 source files - 101 of libavutil and 114 of libavcodec - were compiled with those flags into `libavutil.a` and `libavcodec.a`.
- The author's PC has no `make`, so a small stand-in read FFmpeg's own makefiles to get the same list of object files. With `make` the same libraries come from `make libavcodec/libavcodec.a libavutil/libavutil.a` after the same `configure`.
- `nacu06-cpdec` is linked in one step with Zig 0.13.0: `zig cc -target arm-linux-musleabihf -mcpu=cortex_a9 -O2 -static -s -I<build> -I<build>/src -o nacu06-cpdec nacu06-cpdec.c <build>/libavcodec/libavcodec.a <build>/libavutil/libavutil.a -lm`, where `<build>` is FFmpeg's configured build folder and `<build>/src` its source (since version 7 of the program, 20 December 2026, its source `nacu06-cpdec.c` takes the header `nacu06-lag.h` from its own folder). Checked on 20 December 2026: this reproduces the `nacu06-cpdec` version 7 published then byte for byte (MD5 `e279a05e03ee5c84d7a327c39b7d0449`; version 6 before it, `c9239ed03ea6e5354ab4c012f5faba09`, likewise).

## Relinking with a modified FFmpeg (LGPL 2.1, section 6)

`relink/nacu06-cpdec.o` is NAC UNCHAINED's own part of `nacu06-cpdec` as an object file for `arm-linux-musleabihf` (96 752 bytes, SHA-256 `3b1cd6a6b51d0865e0d3032fda27372b347eccf3125e6ba37b4923733e187e18`; made anew on 20 December 2026 for version 7 of the program - it is made anew with every new build of `nacu06-cpdec`). It was compiled with Zig 0.13.0 from the same source as the published program, against the headers of FFmpeg 9.1 configured as above: `zig cc -target arm-linux-musleabihf -mcpu=cortex_a9 -O2 -g0 -I<build> -I<build>/src -c nacu06-cpdec.c`.

To make the program with a modified FFmpeg:
1. Build `libavcodec.a` and `libavutil.a` from `ffmpeg-9.1.tar.xz` with your changes, configured as above, for `arm-linux-musleabihf` (Cortex-A9). Keep the interface (the headers) compatible with FFmpeg 9.1.
2. Link with Zig 0.13.0 (https://ziglang.org/): `zig cc -target arm-linux-musleabihf -mcpu=cortex_a9 -O2 -static -s -o nacu06-cpdec relink/nacu06-cpdec.o <build>/libavcodec/libavcodec.a <build>/libavutil/libavutil.a -lm`.
3. Put the new `nacu06-cpdec` in place of `06_AA_Proxy_Cluster_Map/bin/nacu06-cpdec` and install the feature as usual: its installer copies the file as it is.

Checked on 20 December 2026 (version 7): with the unmodified libraries the object file links without errors into a static ARM program of 1 703 068 bytes. It has the same code as the published program, but compiled without link-time optimization: the published program was built in one step, and there Zig optimizes the source together with the link. This is why it is 3 156 bytes larger than the published program (MD5 `e279a05e03ee5c84d7a327c39b7d0449`). The relinked program was not run on a NAC.

## Patents

H.264 may be covered by patents in some countries. Neither FFmpeg's license nor NAC UNCHAINED grants any patent rights; whoever installs or uses the program is responsible for any patent license that may be needed where they are.
