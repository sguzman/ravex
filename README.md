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

## Targeted profiling

`nix run . -- profile` reuses the pilot workload and decoder derivations to compare CPU time, context switches, RSS and faults at 1/1, 8/1 and 8/8 threads/frame delay. Existing perf is optional; no extra system packages or privileges required. `profile-smoke` is the CI-size equivalent. These resource totals are indirect evidence, not per-lock measurements.

## Experimental decoder E001

After CI validation, `nix run .#candidate -- candidate` compares the unmodified Rust decoder to the patched Rust decoder on the cached pilot clip. It builds only the extra candidate derivation when not cached. See [E001 reasoning and gates](docs/E001-pending-merge-fast-path.md). No system changes or uploads.

## Persistent local compiled dependency cache

The `cached` app builds outside the Nix store using a pinned toolchain and offline vendor sources. `nix run .#cached -- candidate E002 candidate-wide` builds both the baseline and E002 in the same local lane, then benchmarks. Cache root: `${XDG_CACHE_HOME:-$HOME/.cache}/ravex/build/`; shared Cargo target directory per toolchain/source/build recipe, distinct verified binaries per patch. No Forge. Existing Nix-derivation apps remain available for reproducibility. Build metadata and verbose Cargo logs accompany reports. See [build-cache design](docs/local-build-cache.md). Use only after CI passes; do not compare absolute times across lanes without calibration.
