# Local Cargo cache validation — 2026-12-07

Runner 5ffd2acb9facaed9c76f378228d84cdb448caa65; CI 47846974458 green. Owner archive ravex-candidate-wide-20261207T150656Z-805090.tar.gz inspected. Exit 0, 60 timing rows, 16 identical MD5 files (bb3878df03a8bae1492f8e79d57f1367). Input SHA256 dc0ebfa9ffe1dc6d20d2d2d60792107f42d91cd5380a937691ecf427e23ce236. Local cache key 7650339955e6ef207c16b228fb431676af28e27e20f5ff6ba257373941b5e9dd matches failed build. After removing ANSI formatting, each build log has 39 Fresh records and exactly two Compiling records (rav1d-cli, rav1d); no third-party compilation. Cargo 35.01s baseline, 35.34s E002. Manifest elapsed 35.0293s and 35.3608s. Baseline SHA256 90644fd202c9b9b27234000504b3b8852b3c5908568f1f0d23794ee42b5f963e; E002 af9f5c2c564e09d168db62c4e97b797ced6c0821256e6a5e8aeb8f9a6275efa2.

| Threads/delay | Baseline median ms | E002 median ms | Median paired change % | Pair range % | Wins |
|---|---:|---:|---:|---|---:|
|1/1|1499.076|1511.199|+1.220841|-1.666156 to +3.423977|1/6|
|8/1|1451.659|1461.730|-1.648960|-5.217709 to +6.517953|4/6|
|8/8|768.254|781.232|+0.656624|-4.776332 to +7.562030|2/6|
|16/1|1582.300|1604.934|+1.779865|-1.030189 to +12.214434|1/6|
|16/16|775.909|781.411|+0.747883|-0.982002 to +2.391090|2/6|

Negative faster; again no convincing improvement. Versus earlier Nix-lane E002 baseline medians (separate sessions), cached lane medians are approximately 3.7%, 7.5%, 6.1%, 4.2%, 0.9% slower respectively. Not a controlled cross-lane measurement; no causal attribution. Local verbose commands show final CLI -C lto=thin despite upstream manifest fat LTO, likely toolchain wrapper behavior; don't claim actual fat LTO or exact flag equivalence with Nix lane without inspecting both. Use locally cached baseline for all new paired candidate comparisons, not old absolute values. Cache functionality confirmed, runtime equivalence across lanes not established. No more cache-specific human QA required now; next compare C scheduler diagnostics. Forge excluded. Raw archive retained by owner.
