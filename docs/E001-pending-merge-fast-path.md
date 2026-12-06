# E001: avoid empty pending-merge exchanges

Status: experimental, not upstream-ready. Base rav1d 2e7216c20ac2a75de204d6c8d7268b75a45959b4. No C modifications. No weaker atomic orderings, unsafe code, new locks or changes to notification behavior.

## Source and invariant audit

- [thread_task.rs](https://github.com/memorysafety/rav1d/blob/2e7216c20ac2a75de204d6c8d7268b75a45959b4/src/thread_task.rs#L295-L323): add_pending appends under pending_tasks mutex, then unconditionally publishes true with SeqCst. Bulk tile publication similarly pushes while locked, then stores true (L424–459).
- Consumers of the flag are merge_pending_frame and its callers (L370–375, L794, L847–849, L952–955), in the worker scheduler under the global task lock. Only consumers reset false via exchange, plus clear during flush.
- [lib.rs](https://github.com/memorysafety/rav1d/blob/2e7216c20ac2a75de204d6c8d7268b75a45959b4/src/lib.rs#L807-L851): flush sets flush flag, waits for workers to park under scheduler lock, then clears queues/flags. Shutdown wakes workers under the same lock.
- False is an advisory result: a producer can append and publish after the check, in both original and candidate. The queue mutex protects payload, and a subsequent true publication remains for another scan. A producer may publish after a drain (harmless extra merge), already permitted by baseline.
- Candidate SC load false skips a write of false; it can be linearized at that load for flag/queue behavior. Load true retains the original SC exchange; only the exchange result controls drain. No read of false by producers or distinct consumer outside scheduler/flush protocol was found in the flag's source uses. The empty exchange's release side has no identified consumer requiring a publication from it. Global task lock and pending mutex remain unchanged. This is a scoped reasoning argument, not a formal whole-decoder memory-model proof.
- A producer delayed between append and publish remains an existing possibility, not fixed by this patch; progress signaling, cursor reset, park and flush logic are deliberately untouched. Do not generalize to error flag or cond_signaled RMWs, whose synchronization roles differ.

## Hypothesis
An empty scan currently performs an exchange on each frame's pending flag even if false; on x86 a memory exchange is locked and can induce coherence traffic. A load-only false path may reduce scan overhead, especially with many active frames. It adds a load on the true path; net effect is unknown. C already uses a load-before-exchange pattern in merge_pending_frame, but the data structures differ.

## Gates
Build separate patched derivation, baseline untouched. CI 8/10-bit synthetic output equality against both C and unmodified Rust, 1/1, 2/1, 2/2, bounded timeout and archive schema. Local 1080p cached clip: six balanced pairs for 1/1, 8/1, 8/8, wall time and resource stats; timeout wraps both variants equally (timing includes wrapper overhead). Compare paired candidate/baseline elapsed ratios, not historical C timings. No claim from CI timing. A positive result requires diverse clips, higher-thread stress, seek/flush and upstream conformance vectors before upstream consideration. Full race freedom and performance benefit unverified. 
