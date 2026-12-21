# LLVM Project license (libc++ headers, compiler-rt)

`LICENSE.TXT` here is the license of the LLVM Project as Zig 0.13.0 ships it with libc++ (`lib/libcxx/LICENSE.TXT`, byte for byte; SHA-256 `539dd7aed86e8a4f12cbdd0e6c50c189c7d74847e4fecc64ce2c6ee3a01da38b`). It contains the Apache License 2.0 with LLVM Exceptions, and the legacy license (University of Illinois/NCSA or MIT) of older LLVM code.

Why it is here:
- `02_Wireless_AA_CarPlay/bin/libnacu02dipo.so`: fdk-aac is C++, and `zig c++` compiled it with Zig's copy of the libc++ headers. Small inline functions from those headers, for example C++ forms of the C math functions, may be compiled into the binary with it.
- The static programs listed in `../zig-0.13.0/README.md`: some routines of Zig's runtime (compiler_rt) say in their source comments that they are ported from LLVM's compiler-rt.

The LLVM Exceptions allow portions that compiling embeds into object code to be redistributed in that form without the notice conditions of sections 4(a), 4(b) and 4(d) of the Apache License. So this text is not strictly required; it is kept here so that nothing in the binaries is left without its license.
