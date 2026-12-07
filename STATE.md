# Project state

2026-12-06 — Bootstrap smoke verified on GitHub Actions run [47682601896](https://github.com/sguzman/ravex/actions/runs/47682601896), commit 9b0369fad2379ceff8f2a6ece12ace876ae87ce6.

- Standalone Nix flake; exact upstream source and nixpkgs revisions, with lockfile captured verbatim from successful CI logs.
- Both decoder builds passed, Rust monotonic timer tests passed, synthetic decoded-output MD5 equivalence passed, paired timing and archive contract passed.
- Smoke artifact: [16001847692](https://github.com/sguzman/ravex/actions/runs/47682601896/artifacts/16001847692).
- Prior intermediate commit 8642934 failed CI; superseded by the successful revision.
- C01 is open. Next action: owner runs the local synthetic pilot with `nix run --refresh github:sguzman/ravex -- local` and returns the Downloads archive (or Nix error output if it fails before archive creation).
- Local mode, 1080p and 8-thread equivalence, hardware counters, real corpus, historical comparator, and rigorous performance estimates remain unverified. Do not infer parity from CI.
- Owner preference: one local command, no manual tuning, no automatic upload. Medium reasoning for iteration.

## First local pilot — 2026-12-06

Successful exit 0; 40/40 timed runs, matching MD5 across both decoders and thread counts. On Zen 4 (7950X), synthetic 1080p 360-frame 8-bit clip, median paired Rust elapsed overhead +18.8966595% (1 thread) and +40.379382% (8 threads). See [pilot results](results/C01-pilot-001.md). No hardware counters: perf unavailable; boost disabled, powersave governor, perf_event_paranoid=2. Initial network downloads slow, but builds and clip generation completed. No additional human action until the next experiment runner is prepared. Next: isolate ISA dispatch and thread scaling with cached binaries, improve optional profiling without privileged system changes, then broaden corpus. Do not infer language-only effects from unmatched upstream revisions.

## C01 isolation matrix
Implemented isolate and isolate-smoke modes using the existing decoder derivations and cached synthetic workload. Automatic/AVX2/AVX512ICL CPU masks where supported; thread counts 1,2,4,8,16; frame delay 1 vs thread count on automatic dispatch; three paired trials per configuration. CPU masks cap permitted features, not proof of dispatched instructions. This is exploratory, not a full factorial or causal attribution. All configurations must match a common decoded hash. CI isolation smoke pending. No local request until green. Hardware profiling remains deferred to avoid additional large downloads. Keep Medium; request High for difficult compiler-level reasoning.

## C01 isolation completed
Local exit 0, 114 timings, 19 configurations, matching decoded checksums. [Results](results/C01-isolation-002.md). Auto 8 threads delay 1: +8.51%; delay 8: +43.42%. SIMD caps retain the large multithread gap. Next audit pinned scheduler implementations and prepare targeted profiling; no local request yet. C01 remains open (historical and diverse corpus pending). Raw archive not committed; summary persisted.

## Scheduler source audit
Verified pinned C/Rust scheduler differences S01–S05 in [audit](docs/scheduler-audit.md). Main hypotheses: wakeup policy, mutex pending queue, task read locks, redundant-looking RMWs, CAS unlink. No causal evidence or patch yet. Next implement cached targeted profiling runner with GNU time CPU and context switches; optional perf only; CI gate before local request. Medium remains appropriate for runner; consider High before synchronization changes.

## Targeted resource profiling runner
Implemented profile/profile-smoke: same cached clip and unchanged decoder derivations, 1/1, 8/1, 8/8 (threads/delay), six alternating pairs per configuration (36 timed runs), GNU time aggregate user/system CPU, voluntary/involuntary context switches, peak RSS and page faults. Monotonic wall time; optional existing perf separate from timed measurements. Cross-config MD5 required. CI validates 12 smoke rows and archive. No per-lock attribution or scheduler traces; proc sampling deferred to avoid measurement perturbation. Next check CI and request one local archive only after green. Medium.

## Resource profiling completed
[Results](results/C02-profile-003.md): 36/36 runs, exit 0, common MD5; paired overhead 17.08/8.05/38.37% for 1/1,8/1,8/8. Voluntary switches 3.63x and 2.78x at 8/1 and 8/8. No perf. Strong indirect synchronization evidence, not causal attribution; switch counts alone do not explain concurrency gap. Next: HIGH reasoning requested for synchronization invariant audit and targeted instrumentation/patch design; no local run needed yet. C01 corpus and historical comparator remain open.

## High reasoning synchronization review — E001
First isolated candidate: [E001](docs/E001-pending-merge-fast-path.md), a SeqCst load before pending-flag exchange, preserving true-path exchange, queue locks and wakeup logic. Audit found flag producers publish unconditionally; consumer and flush serialize under global task lock. No whole-program proof claimed. Other wakeup, lock and ordering changes deferred pending evidence. Separate Nix candidate app; same cached clip and baseline, 36 local timed runs after CI. 8/10-bit CI smoke, timeout, common C/Rust/candidate MD5 and schema. CI pending. Next check build/patch application and smoke; then ask owner for single local run. Medium appropriate for routine CI and result collection; High again for synchronization redesign. C01 historical/corpus and full flush/conformance gates remain open.

## E001 CI correction
Run 47710765449 failed before decoder execution: duplicate dynamic apps.${system} attribute in flake.nix. Grouped both apps under a single dynamic attribute. No algorithm change. Candidate compile and both 8/10-bit smoke gates still pending. Check latest CI before local QA.

## E001 local evaluation completed
[Results](results/E001-local-004.md): all 36 runs and checksums passed, paired runtime changes +2.34%, -1.77%, -1.24% for 1/1,8/1,8/8. Context switches essentially unchanged. Inconclusive modest benefit with possible single-thread regression; retain separately, do not promote or stack. Next design worker-local scheduler instrumentation (parks, notifications, scans, picks); maintain unchanged baseline. No local request now. Medium for instrumentation implementation; High before notification-policy changes.

## I001 scheduler diagnostic instrumentation
Separate trace derivation from unchanged Rust baseline (no E001). Worker-local counters for idle/flush parks, dispatch/progress notification attempts, scans/rejects, picks, init visits, retries, grain dispatch and remove failures. One stderr record at worker exit, no shared instrumentation atomics. Trace mode cached clip 1/1,8/1,8/8,16/1,16/16 three trials; C MD5 per config, trace MD5 each trial, timeout and schema. CI pending; do not request local until green. Diagnostic counters are partial, perturb scheduling and are not timings. See docs/I001-worker-counters.md. Medium.

## I001 diagnostic collection correction
CI 47729589332 built instrumented decoder and passed prior tests but failed trace extraction at 2/1. Pinned CLI calls process::exit after close; close signals workers without joining them. Likely worker exit records lost; exact failed stderr unavailable in logs. Diagnostic-only close waits for worker handles to finish after shutdown signal and lock release, bounded by existing subprocess timeout. Require exactly one record per requested worker (none for single-thread). No timed comparison using this build. CI pending; check before local request.

## I001 patch context correction
CI 47731198272 failed applying the shutdown hunk to pinned src/lib.rs; prior smoke steps passed. Regenerated shutdown hunk from exact pinned source, preserving the original shutdown logic and adding the same diagnostic-only wait. No local run until CI succeeds.

## I001 local results
[Results](results/I001-local-005.md): 15 runs, 144 worker records, all hashes equal. 503002/1004267 median init frame visits at 8/8 and 16/16; picks nearly constant, no failed removals. C also has init scan; no differential cost established. Next compare C scheduler counters or inspect scan cost, with High for invariant-sensitive candidate design. No local QA now. E001 not promoted.

## High reasoning E002 design
Conservative init bitmap <=64 contexts; set under submission lock, clear only on observed init_done, clear at flush, preserve cyclic priority and readiness/wakeups; >64 original scan. Independent E002, no E001. Patch and actual-helper test script committed; neither compiled nor run yet. Next wire separate Nix build, candidate-wide runner and CI gates (60 local timings after green). No local request yet. Source-level argument only; full seek/flush/conformance and >64 runtime gates outstanding. Medium for integration and measurements. See docs/E002-init-candidate-mask.md.

## E002 build and runner integration
Separate e002 Nix app and baseline-derived decoder, general candidate labeling, wide mode at 1/1,8/1,8/8,16/1,16/16 (six pairs each). CI invokes actual-helper ring-order tests, 8-bit wide smoke and 10-bit normal smoke; original E001 and I001 tests retained. Local QA not requested until CI green. No measured gain or correctness claim yet.

## E002 local evaluation and build efficiency priority
[Results](results/E002-local-006.md): 60/60 runs, 16 identical checksum files, median paired changes +0.51,+0.68,-0.18,-0.35,-0.29% across 1/1,8/1,8/8,16/1,16/16. No material gain; keep E002 separate. Owner observed full dependency recompilation; priority before next local run is reusable compiled dependencies with pinned compiler and validation of comparable baseline. Preserve existing authoritative Nix build, isolate optional Forge LLVM-only trial and keep it off timed workload. No Forge package/toolchain verified or trial executed. Next implement cache lane and check CI, then equivalent C diagnostics before further speculative scheduler changes. Medium for implementation.

## Persistent local Cargo cache priority (Forge removed)
Owner explicitly removed Forge from scope and requested compiled libraries outside Nix store. Added separate cached app and persistent XDG cache keyed on pinned toolchain/source/vendor/build recipe, shared Cargo target, workspace-only clean, verified per-patch binaries, isolated offline Cargo env, paired local baseline/candidate, provenance in archive. Existing Nix derivation lane retained. CI gate checks checksum, Fresh libc/proc-macro2, repeat hit. Not executed yet; check CI, then local calibration and reuse verification before new optimization work. No Forge changes. See docs/local-build-cache.md. High-level design complete; routine CI/implementation Medium.

## Local cache linker correction
CI 47843018060 passed but local baseline link failed with collect2 cannot find ld; rustc log shows -fuse-ld=mold and compiled dependency artifacts in local cache. Explicitly add pinned mold to isolated PATH (including ld.mold). Freeze original v1 recipe hash via exact original script reference so the existing cache key is preserved for unchanged inputs; no automatic deletion or migration. Compiler flags unchanged. Local reuse and corrected link pending CI and local confirmation. Forge remains excluded.

## Local cache validation complete
[Results](results/CACHE-local-007.md): 60 timings/30 pairs, all 16 MD5s identical, preserved cache key, 39 Fresh records per build, only rav1d and rav1d-cli compiled, ~35s each. Local linker fixed. E002 still neutral/inconclusive; don't promote. Separate-session cached baseline modestly slower than old Nix baseline, not controlled equivalence. New paired comparisons use same cached lane for both Rust binaries. Actual CLI flags show thin LTO; do not assume manifest fat LTO. Next implement C scheduler diagnostics for direct comparison, no new local QA until CI validates. Forge excluded.

## I002 C diagnostic instrumentation
Separate C-only TLS counter patch, C trace app, three-trial matched matrix and CI smoke. C readiness probes separately counted from main scans; conditional signals distinguished from progress calls; no shared atomics or timing claims. C close joins workers, no diagnostic shutdown modification. See docs/I002-c-worker-counters.md. Existing cached Rust lane untouched. CI pending; no owner QA until green.

## I002 local results
[Results](results/I002-local-008.md): 15 trials, 144 worker rows, 21 matching MD5s. Rust/C idle parks ~2.9–3.8x, dispatch signals ~2.1–3.9x. Including C probes total init visits similar, normal scans higher in C. Counts not causal or actual wakeups. Prioritize readiness-gated wakeup hypothesis, High for correctness/liveness audit before any patch, no local QA yet. Cache untouched.

## E003 implemented
Independent conservative empty-queue dispatch notification suppression, no new readiness locks or changes to progress/flush/grain signaling. Preserve original notification when any queue head or published pending flag, delayed grain or flush is observed. Never clear cond_signaled. Source-level conditional liveness argument, not formal proof. Integrated cached lane (same key) and 8/10-bit smoke with timeout/checksum. See docs/E003-empty-queue-notify.md. CI pending; no owner QA until green. Routine CI and local measurement Medium.

## E003 local outcome
[Results](results/E003-local-009.md): 60 timings, 16 matching checksums. Paired changes +2.59,+1.15,+0.99,-1.16,+0.02%; voluntary switches essentially unchanged. Do not promote or stack. Single-thread difference cannot be attributed to worker dispatch. Baseline binary hit, candidate dependency reuse. Next readiness-gated design audit / diagnostic-first consideration, High for synchronization correctness; no new owner QA yet.

## I003 readiness probe design and implementation
E003 inconclusive. High-level audit found original selector mutates error/deps_skip, successor queue and cursors; do not reuse it as a predicate. Independent diagnostic-only bounded scan of published queues, four classifications, nonblocking try-read, no queue mutations or DisjointMut access, unchanged notification. Measure opportunity before behavioral candidate. Cached build lane, no key change. CI pending; no local QA until green. Medium for CI/results. See docs/I003-readiness-probe.md.
