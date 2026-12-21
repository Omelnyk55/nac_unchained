# h264bsd in `06_AA_Proxy_Cluster_Map/bin/libnacu06dec.so`

`06_AA_Proxy_Cluster_Map/bin/libnacu06dec.so`, the decoder of the Android Auto map on the instrument cluster (version 5 and later), holds the H.264 decoder h264bsd. It is compiled from the unmodified source.

## Where the source comes from

- https://github.com/oneam/h264bsd, folder `src`, commit `42bcb5d753ad86d84903354bf3c68423c28adb7b` (26 April 2022): 55 files (`.c`, `.h`), 783 260 bytes in all.
- The files were taken on 1 December 2026. The size and git blob hash of every file were compared with the upstream listing then, and none of the files has changed since.
- The code comes from the H.264 decoder of the Android Open Source Project (On2/Hantro). Every file's header says: "Copyright (C) 2009 The Android Open Source Project", "Modified for use by h264bsd standalone library", "Licensed under the Apache License, Version 2.0".

## License

Apache License 2.0. `LICENSE-2.0.txt` here is its standard text, byte for byte as the Apache Software Foundation publishes it: 11 358 bytes, SHA-256 `cfc7749b96f63bd31c3c42b5c471bf756814053e847c10f3eb003417bc523d30`. The files were not modified, and no NOTICE file came with them. The Apache License does not ask for the source with the binary; it is at the address above.

## How it is built

- Compiled with Zig 0.13.0 for `arm-linux-gnueabihf` (glibc 2.18), options `-mcpu=cortex_a9 -mfpu=neon -O2 -fPIC -fno-stack-protector -fno-unwind-tables -fno-asynchronous-unwind-tables -w`.
- No `H264DEC_OMXDL`, `H264DEC_NEON` or `H264DEC_ARM11`, so it is the library's plain C code.
- Linked by `ld.lld` with NAC UNCHAINED's own code into the shared library. At run time the library uses the NAC's own libc, libgcc_s and libdl.

## Patents

H.264 may be covered by patents of others in some countries. The Apache License grants only the patent rights of the library's own contributors, and NAC UNCHAINED grants none. Whoever installs or uses the library is responsible for any patent license that may be needed where they are.
