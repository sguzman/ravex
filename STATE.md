# Project state

2026-12-06 — Bootstrap smoke verified on GitHub Actions run [47682601896](https://github.com/sguzman/ravex/actions/runs/47682601896), commit 9b0369fad2379ceff8f2a6ece12ace876ae87ce6.

- Standalone Nix flake; exact upstream source and nixpkgs revisions, with lockfile captured verbatim from successful CI logs.
- Both decoder builds passed, Rust monotonic timer tests passed, synthetic decoded-output MD5 equivalence passed, paired timing and archive contract passed.
- Smoke artifact: [16001847692](https://github.com/sguzman/ravex/actions/runs/47682601896/artifacts/16001847692).
- Prior intermediate commit 8642934 failed CI; superseded by the successful revision.
- C01 is open. Next action: owner runs the local synthetic pilot with `nix run --refresh github:sguzman/ravex -- local` and returns the Downloads archive (or Nix error output if it fails before archive creation).
- Local mode, 1080p and 8-thread equivalence, hardware counters, real corpus, historical comparator, and rigorous performance estimates remain unverified. Do not infer parity from CI.
- Owner preference: one local command, no manual tuning, no automatic upload. Medium reasoning for iteration.
