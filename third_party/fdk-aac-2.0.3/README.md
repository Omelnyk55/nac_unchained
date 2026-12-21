# Fraunhofer FDK AAC Codec Library for Android 2.0.3 in `02_Wireless_AA_CarPlay/bin/libnacu02dipo.so`

From version 11 (20 December 2026) `02_Wireless_AA_CarPlay/bin/libnacu02dipo.so` holds the AAC-ELD encoder of the Fraunhofer FDK AAC Codec Library for Android ("FDK AAC Codec", "fdk-aac"), version 2.0.3. In wireless CarPlay the NAC's receiver needs an AAC-ELD encoder for the microphone (phone calls, Siri), and the NAC's own media framework does not have one. The encoder is used unmodified.

## Files here

| File | What it is |
|---|---|
| `NOTICE` | the complete license, byte for byte as in the upstream archive (`fdk-aac-2.0.3/NOTICE` in it) |
| `fdk-aac-v2.0.3.tar.gz` | the complete source code, the upstream archive byte for byte |
| `README.md` | this file |

## Where the source comes from

- repository: https://github.com/mstorsjo/fdk-aac, tag `v2.0.3`, commit `716f4394641d`;
- archive: https://codeload.github.com/mstorsjo/fdk-aac/tar.gz/refs/tags/v2.0.3, saved as `fdk-aac-v2.0.3.tar.gz`: 2 518 649 bytes, SHA-256 `e25671cd96b10bad896aa42ab91a695a9e573395262baed4e4a2ff178d6a3a78`, MD5 `fbaf688a6fd6ddf63c68566909a178b4`;
- `NOTICE`: SHA-256 `95ec80da40b4af12ad4c4f3158c9cfb80f2479f3246e4260cb600827cc8c7836`, MD5 `5985e1e12f4afa710d64ed7bfd291875`.

## No modifications

No file of the FDK AAC Codec was changed. The binary is compiled from the source in `fdk-aac-v2.0.3.tar.gz` as it is, so no "Third-Party Modified Version" notice applies. Checked on 20 December 2026: all 439 files of the archive are byte for byte the same as in the folder the binary was compiled from, and that folder holds no other file. The code that calls the encoder is NAC UNCHAINED's own; it uses only the library's public interface (`libAACenc/include/aacenc_lib.h`).

## What is compiled in, and how

- Parts of the library: libAACenc, libSBRenc, libMpegTPEnc, libSACenc, libPCMutils, libFDK, libSYS (the encoder; no decoder). The list of source files of each part is read from the library's own `Makefile.am` (`AACENC_SRC`, `SBRENC_SRC`, `MPEGTPENC_SRC`, `SACENC_SRC`, `PCMUTILS_SRC`, `FDK_SRC`, `SYS_SRC`).
- Compiler: Zig 0.13.0 (`zig c++`) for `arm-linux-gnueabihf` with glibc 2.18 (the NAC), options `-mcpu=cortex_a9 -O2 -fPIC -fno-stack-protector -fno-unwind-tables -fno-asynchronous-unwind-tables -fvisibility=hidden -ffunction-sections -fdata-sections -fno-exceptions -fno-rtti -w`, the `include` folder of every part on the include path. The objects go into a static archive (`zig ar rcs`).
- Link: `ld.lld -shared --gc-sections -s` with NAC UNCHAINED's own object file and the NAC's system libraries (glibc 2.18, libgcc_s), which the NAC provides at run time. None of the library's symbols are exported.

The build script, as used (paths are those of the author's work folder):

```sh
#!/bin/bash
# NAC UNCHAINED - builds the static archive of the Fraunhofer FDK AAC codec (third_party/fdk-aac-2.0.3,
# unmodified, upstream tag v2.0.3 of github.com/mstorsjo/fdk-aac) for libnacu02dipo.so version 11.
#     bash tools/build-fdkaac.sh arm <out.a>   the encoder (and PCMutils, its deinterleave), for the NAC (glibc 2.18, Cortex-A9),
#                                              every symbol hidden, a section per function
#     bash tools/build-fdkaac.sh x86 <out.a>   encoder and decoder, for the PC test (x86-windows-gnu)
# The source lists are read from the library's own Makefile.am. Two compilers at a time (RAM).
set -eu
HERE=$(cd "$(dirname "$0")/.." && pwd)
ZIG=${ZIG:-$HERE/../nac-fb2/tools/zig-windows-x86_64-0.13.0/zig.exe}
CACHE=${TMP:-/tmp}/nacu-zig-cache
export ZIG_GLOBAL_CACHE_DIR=$CACHE/global ZIG_LOCAL_CACHE_DIR=$CACHE/local
F=$HERE/third_party/fdk-aac-2.0.3
KIND=$1; OUTA=$2
list() { awk -v v="$1_SRC" '$1==v && $2=="=" {on=1; next} on && NF==0 {exit} on {gsub(/\\/,""); for (i=1;i<=NF;i++) print $i}' "$F/Makefile.am"; }
case "$KIND" in
  arm) SETS="AACENC SBRENC MPEGTPENC SACENC PCMUTILS FDK SYS"
       FLAGS="-target arm-linux-gnueabihf.2.18 -mcpu=cortex_a9 -O2 -fPIC -fno-stack-protector -fno-unwind-tables -fno-asynchronous-unwind-tables -fvisibility=hidden -ffunction-sections -fdata-sections" ;;
  x86) SETS="AACDEC AACENC ARITHCODING DRCDEC MPEGTPDEC MPEGTPENC SACDEC SACENC SBRDEC SBRENC PCMUTILS FDK SYS"
       FLAGS="-target x86-windows-gnu -O1" ;;
  *) echo "usage: $0 arm|x86 out.a"; exit 2 ;;
esac
INC=""
for d in libAACenc libSBRenc libMpegTPEnc libSACenc libFDK libSYS libPCMutils libAACdec libMpegTPDec libSBRdec libSACdec libDRCdec libArithCoding; do INC="$INC -I$F/$d/include"; done
OBJ=$CACHE/fdk-$KIND-obj
rm -rf "$OBJ"; mkdir -p "$OBJ"
SRCS=""; for s in $SETS; do SRCS="$SRCS $(list $s)"; done
N=$(echo $SRCS | wc -w); echo "fdk-aac $KIND: $N files"
export ZIG FLAGS INC F OBJ
echo $SRCS | tr ' ' '\n' | xargs -P 2 -I{} sh -c '
  o="$OBJ/$(echo {} | tr / _ | sed s/\\.cpp\$/.o/)"
  "$ZIG" c++ $FLAGS -fno-exceptions -fno-rtti -w $INC -c "$F/{}" -o "$o" || { echo "FAILED: {}"; exit 255; }'
rm -f "$OUTA"
"$ZIG" ar rcs "$OUTA" "$OBJ"/*.o
ls -l "$OUTA"
```

## The license, in short (the complete text is `NOTICE`)

- Redistribution in source and binary form is allowed without copyright license fees, if the complete license text goes with it - `NOTICE` here.
- Whoever gets the binary must be able to get the complete source code free of charge - `fdk-aac-v2.0.3.tar.gz` here.
- The name of Fraunhofer may not be used to endorse or promote products derived from the library. NAC UNCHAINED is not affiliated with, endorsed or sponsored by Fraunhofer; the name appears here only to identify the component and its license.
- No copyright license fees may be charged for using, copying or distributing it. NAC UNCHAINED is free of charge.
- **No patent license** (section 3): no express or implied license to any patent claims is granted, and the software may be used "only for purposes that are authorized by appropriate patent licenses". `NOTICE` names Via Licensing and the respective patent owners as the places to get such licenses. NAC UNCHAINED does not grant and cannot grant patent rights; whoever installs or uses `libnacu02dipo.so` version 11 or later is responsible for any patent license that may be needed where they are.
- No warranty (section 4).
