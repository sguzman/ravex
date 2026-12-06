# Targeted resource profiling 003
Runner 8d88ec28c1670081ea4fc7b186c4497dc933a301. 2026-12-06; same pinned decoders, synthetic 1080p 360-frame workload. Exit 0; 36 timing rows, six pairs per configuration, common decoded MD5 bb3878df03a8bae1492f8e79d57f1367. perf executable absent.

Independent medians (CPU total computed per observation before median):
| Threads/delay | Decoder | Wall ms | CPU s | User s | System s | Voluntary switches | Involuntary switches | RSS KiB | Minor faults |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|
|1/1|C|1358.153|1.340|1.330|0.010|7.5|903.5|33176|7573|
|1/1|Rust|1587.553|1.560|1.555|0.010|5.5|684.5|35132|8546|
|8/1|C|1364.024|1.525|1.505|0.020|6717|485.5|34758|6027.5|
|8/1|Rust|1472.725|1.765|1.720|0.060|24368.5|496|36770|7436|
|8/8|C|539.107|1.710|1.645|0.065|13223|370.5|141284|16885|
|8/8|Rust|740.339|2.085|1.975|0.115|36713.5|557.5|160940|22596.5|

Median paired wall overhead: 17.077760%, 8.052848%, 38.365143%, respectively. Zero major faults in all rows. Voluntary switch ratios 3.63x (8/1), 2.78x (8/8); excess switching occurs even with restricted frame concurrency. Thus switches alone cannot explain the concurrency-dependent wall gap. Resource totals are indirect evidence, not lock attribution. GNU time CPU resolution is 0.01 s. Unmatched upstream revisions, one synthetic workload, no hardware counters or scheduler tracing. Next review synchronization invariants and design targeted per-worker instrumentation or a narrowly scoped candidate with correctness/flush testing. No memory ordering changes without proof. Raw archive remains with owner.