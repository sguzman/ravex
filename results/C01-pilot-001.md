# C01 pilot 001 — local synthetic workload
Date: 2026-12-06. Runner commit 6703ee3ca6d140ecd6c6a26f8777694d59dbab96. C 1a368347e480004ee4b1edd38e4ac1cef509b5b9; Rust 2e7216c20ac2a75de204d6c8d7268b75a45959b4; Nixpkgs b6018f87da91d19d0ab4cf979885689b469cdd41.
Ryzen 9 7950X; GCC 14.3.0; rustc 1.91.1 (LLVM 21.1.7); ffmpeg 8.0. Boost disabled, powersave governor; perf missing, paranoid=2.
Synthetic testsrc2 1920x1080, 360 frames, yuv420p. SHA256 dc0ebfa9ffe1dc6d20d2d60792107f42d91cd5380a937691ecf427e23ce236. All four decoded MD5s bb3878df03a8bae1492f8e79d57f1367.
Exit 0; 40/40 timings. Rust slower in every pair.

| Threads | C median seconds | Rust median seconds | Median paired overhead | C median peak RSS MiB | Rust median peak RSS MiB |
|---|---:|---:|---:|---:|---:|
|1|1.307073|1.538315|18.8966595%|32.984375|35.11328125|
|8|0.526684|0.738660|40.379382%|138.349609375|157.015625|

[Raw timing data](C01-pilot-001.csv). Median paired overhead differs from ratio of independent medians. No general parity or causal language claim: one synthetic workload, unmatched upstream revisions, no affinity control or hardware counters. Network issues occurred before runner but did not prevent completion. Next isolate ISA, scheduling and corpus effects.
