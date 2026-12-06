# Project state

2026-12-06 — Bootstrap source authored. Current status is UNVERIFIED until GitHub Actions and local tests run.

- Workspace: standalone Nix flake, no source fork.
- Exact upstream revisions: see flake.nix.
- Initial runner: synthetic 8-bit differential correctness and paired timings, optional perf, report archive, Rust monotonic timer.
- CI: build and smoke with artifact, no authoritative timing.
- Pending: check first CI run, fix compilation/CLI issues, commit generated flake.lock, verify runner failure behavior and the new monotonic timer, then request first single-command local pilot.
- C01 pending: historical pin and corpus diversity, rigorous statistics and verified local measurements.
- No benchmark results, parity claims, or local execution yet.
- Next action: inspect latest push workflow (initial run 47681803015 queued; superseded by monotonic-timer follow-up). Do not ask owner to run until CI passes and bootstrap acceptance is met.
- Owner preference: one local command from fish, no manual setup or tuning, cached build/workload, archive to Downloads. Use medium reasoning after bootstrap verified.
