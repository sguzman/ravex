# C01 isolation 002 — local synthetic workload
Runner facab151823e6eae8d7a26a3cfcbc6b15376f413. Same upstream pins and 1080p 360-frame clip as pilot. Input SHA256 dc0ebfa9ffe1dc6d20d2d60792107f42d91cd5380a937691ecf427e23ce236. All 39 MD5 files identical (bb3878df03a8bae1492f8e79d57f1367). Exit 0, 114 timing rows, 57 pairs, three pairs per configuration.

| Mask | Threads | Delay | C median ms | Rust median ms | Median paired overhead % | Pair range % |
|---|---:|---:|---:|---:|---:|---|
|auto|1|1|1285.836|1551.784|23.61|15.05–23.97|
|auto|2|1|1282.249|1404.235|9.51|0.51–12.01|
|auto|2|2|788.762|954.599|21.03|18.12–25.47|
|auto|4|1|1334.558|1479.535|8.02|4.05–33.09|
|auto|4|4|552.508|688.554|24.62|21.88–28.91|
|auto|8|1|1313.791|1424.479|8.51|8.43–8.98|
|auto|8|8|529.505|759.409|43.42|37.77–46.63|
|auto|16|1|1385.430|1581.233|12.79|9.91–14.13|
|auto|16|16|538.648|769.792|41.53|38.05–43.88|
|avx2|1|1|1314.489|1517.523|16.50|15.41–22.05|
|avx2|2|2|1130.308|1420.564|24.70|20.95–25.68|
|avx2|4|4|699.328|963.255|37.20|33.38–43.34|
|avx2|8|8|569.892|838.733|46.99|37.66–47.17|
|avx2|16|16|547.837|827.323|46.98|46.39–57.78|
|avx512icl|1|1|1420.682|1728.595|21.67|18.37–21.80|
|avx512icl|2|2|785.508|953.887|21.44|18.10–23.18|
|avx512icl|4|4|576.208|754.527|30.95|30.16–33.59|
|avx512icl|8|8|564.925|845.830|41.76|38.12–50.30|
|avx512icl|16|16|575.976|815.149|41.52|34.41–47.69|

Frame concurrency is associated with excess relative runtime at 8 and 16 threads; limiting frame delay is NOT an optimization (absolute runtime increases for both). SIMD cap does not remove deficit. No causal attribution to locks or Rust language yet: unmatched source versions, ordered configuration blocks, only three pairs per cell, synthetic clip, no counter evidence. Next audit pinned C/Rust scheduler code and design a targeted profile experiment, including off-CPU/synchronization evidence where permissions allow; expand workload and historical comparator before broad claims. Raw archive retained by owner; summary above derived directly from uploaded CSV, raw rows not committed in this step.
