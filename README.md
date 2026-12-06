# Ravex

Independent differential performance research for [rav1d](https://github.com/memorysafety/rav1d) (Rust) and [dav1d](https://code.videolan.org/videolan/dav1d) (C). The first goal is to establish a credible current performance baseline, then investigate and validate memory-safe improvements. The original bounty is not assumed to be available.

## Local operation (Linux x86-64, Nix with flakes)

Once CI passes, run from any directory:

```sh
nix run --refresh github:sguzman/ravex -- local
```

No clone, sudo, manual dependencies, command sequences, or CPU tuning. Nix caches the decoder builds; generated clips are cached separately. The runner validates decoded output, warms up, alternates C/Rust timing order, records raw timings, RSS and machine metadata, attempts optional perf counters when available, and writes a report archive to your Downloads folder. Send the archive back for analysis. Nothing is uploaded automatically.

`nix run . -- smoke` is the quick CI/development mode inside a checkout. `nix run . -- local --out /path/to/new/report-directory` overrides the report location. Neither mode changes system settings. Compilation failures before the runner starts are reported by Nix rather than archived.

## Research

- [Campaigns](campaigns/ROADMAP.md)
- [Methodology](docs/methodology.md)
- [Current state](STATE.md)
- [Upstream source pins](flake.nix)

The initial synthetic workload is a pilot and correctness smoke test, not a claim of representative AV1 performance. GitHub-hosted timing data are diagnostic only. The original source licenses remain with their respective upstream repositories.
