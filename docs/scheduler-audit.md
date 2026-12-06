# Scheduler differential audit — C02/C08 preliminary
Pinned sources: [C thread_task.c](https://github.com/videolan/dav1d/blob/1a368347e480004ee4b1edd38e4ac1cef509b5b9/src/thread_task.c), [Rust thread_task.rs](https://github.com/memorysafety/rav1d/blob/2e7216c20ac2a75de204d6c8d7268b75a45959b4/src/thread_task.rs).
Motivation: C01-isolation-002 shows auto 8-thread delay 8 overhead 43.42%, delay 1 overhead 8.51%. Not causal evidence.

| ID | C source | Rust source | Hypothesis |
|---|---|---|---|
| S01 | 534–566, 735–755: has_ready_task, unlock_and_signal, signal_if_ready | 970–975: unconditional notify_one after finding task, before dropping global lock | Excess worker wakeups, futile scans, lock contention |
| S02 | 151–180: pending atomic linked list, release CAS/acquire exchange | 143–144, 295–323: mutex Vec, SeqCst merge flag, drain/extend | Pending publication and merge overhead |
| S03 | 507–531: direct linked task traversal | 284–292, 846–949: indexed RwLock guards; blocking fc.data.read under task scan | Read-lock traffic or blocked scheduler |
| S04 | 429–505: acquire/relaxed readiness loads and conditional error OR | 800–949: SeqCst loads and error fetch_or including zero operands | Extra RMW traffic, cache-line ownership transfers |
| S05 | 735–750: direct unlink under scheduler lock | 266–281, 957–969: compare_exchange and task copy | Redundant synchronization if exclusivity proven; not established |

Priority: S04 low-risk candidate for controlled instrumentation (count zero-operand RMW and inspect assembly), S01 highest structural interest, S03 contention evidence, S02 larger redesign, S05 last. Do not weaken memory order, elide RMW or change wakeup behavior until readers/writers, flush, error propagation and lost-wakeup invariants are understood. In particular zero-operand RMW may still participate in synchronization. C source is newer, so inspect historical differences before attributing to Rust port. No changes to decoder source yet.

## Targeted profiling design
Use same cached clip, 1 thread/delay 1 and 8 threads/delay 1 or 8, both binaries, repeated runs. Collect GNU time user/system CPU, voluntary/involuntary switches, elapsed, RSS; Linux /proc process/task scheduler stats only where accessible; optional existing perf stat/record, no sudo, no mandatory new packages. Record exact binary hashes, mask and frame delay. Separate instrumented from timed runs. Compare CPU work vs wall time and switches; these are indirect evidence, not lock-specific counts. If symbols stripped, defer function-level attribution to separate debug builds. Future counters can instrument task scans, successful picks, parks, notifications, pending merges and failed readiness checks using per-worker counters aggregated outside timed hot path; assess perturbation and correctness. No local execution requested until runner and CI validated.
