#!/usr/bin/env bash
set -Eeuo pipefail
shopt -s inherit_errexit
export LC_ALL=C
umask 077
: "${RAVEX_SOURCE:?}" "${RAVEX_VENDOR:?}" "${RAVEX_CARGO:?}" "${RAVEX_RUSTC:?}" "${RAVEX_CC:?}" "${RAVEX_AR:?}" "${RAVEX_BUILD_PATH:?}"
# Do not include the workspace revision or patch hash in the dependency-cache key.
# Changing the toolchain, source pin, vendor, or build recipe starts a new cache.
key=$(printf '%s\n' 'ravex-cache-v1:release:frame-pointers:strip-false' "$RAVEX_SOURCE" "$RAVEX_VENDOR" "$RAVEX_CARGO" "$RAVEX_RUSTC" "$RAVEX_CC" "$RAVEX_AR" "$RAVEX_BUILD_PATH" "$RAVEX_CACHE_RECIPE" | sha256sum | cut -d' ' -f1)
root="${XDG_CACHE_HOME:-$HOME/.cache}/ravex/build/$key"
# The pinned rustc wrapper requests -fuse-ld=mold. Make that linker explicit.
[[ -x "$RAVEX_LINKER_PATH/mold" && -x "$RAVEX_LINKER_PATH/ld.mold" ]] || { echo "Missing pinned mold linker" >&2; exit 1; }
printf 'Ravex: local cache %s\n' "$root" >&2
mkdir -p "$root"/{bin,cargo-home,target,home,tmp}
root=$(realpath "$root")
exec 9>"$root/build.lock"
flock 9
# Keep one stable workspace and one shared target directory. Only workspace
# packages are cleaned when switching to a new source variant.
work="$root/source"
target=x86_64-unknown-linux-gnu
cargo_env() {
  env -i HOME="$root/home" TMPDIR="$root/tmp" LC_ALL=C PATH="$RAVEX_LINKER_PATH:$RAVEX_BUILD_PATH" \
    CARGO_HOME="$root/cargo-home" CARGO_TARGET_DIR="$root/target" \
    CARGO_NET_OFFLINE=true CARGO_INCREMENTAL=0 CARGO_PROFILE_RELEASE_STRIP=false \
    RUSTC="$RAVEX_RUSTC" CC="$RAVEX_CC" AR="$RAVEX_AR" \
    "$RAVEX_CARGO" "$@"
}
build_one() {
  local variant=$1 patch_file="" digest dest stage start end
  case "$variant" in
    baseline) ;;
    E001) patch_file=$RAVEX_E001 ;;
    E002) patch_file=$RAVEX_E002 ;;
    E003) patch_file=$RAVEX_E003 ;;
    I001) patch_file=$RAVEX_I001 ;;
    I003) patch_file=$RAVEX_I003 ;;
    *) echo "Unknown variant: $variant" >&2; return 2 ;;
  esac
  digest=baseline
  if [[ -n $patch_file ]]; then digest=$(sha256sum "$patch_file" | cut -d' ' -f1); fi
  dest="$root/bin/$variant-$digest"
  if [[ -x $dest/dav1d && -s $dest/build.log && -s $dest/manifest.txt && -s $dest/binary.sha256 ]] &&
      (cd "$dest" && sha256sum --status -c binary.sha256); then
    printf 'Ravex: %s cached executable hit\n' "$variant" >&2
    printf '%s\n' "$dest"
    return 0
  fi
  stage=$(mktemp -d "$root/stage.XXXXXX")
  cp -r "$RAVEX_SOURCE/." "$stage/"
  chmod -R u+rwX "$stage"
  if [[ -n $patch_file ]]; then patch --batch --forward -d "$stage" -p1 < "$patch_file" >&2; fi
  cmp "$stage/Cargo.lock" "$RAVEX_VENDOR/Cargo.lock" >&2
  mkdir -p "$stage/.cargo"
  # importCargoLock emits directory = "cargo-vendor-dir"; use its immutable path.
  sed "s|directory = \"cargo-vendor-dir\"|directory = \"$RAVEX_VENDOR\"|" "$RAVEX_VENDOR/.cargo/config.toml" >> "$stage/.cargo/config.toml"
  cat >> "$stage/.cargo/config.toml" <<EOF
[target.x86_64-unknown-linux-gnu]
linker = "$RAVEX_CC"
rustflags = ["-Cforce-frame-pointers=yes"]
EOF
  rm -rf "$work"
  mv "$stage" "$work"
  mkdir -p "$dest"
  rm -f "$dest"/{dav1d,binary.sha256,manifest.txt}
  (
    cd "$work"
    # Clean only path/workspace crates, never registry dependency artifacts.
    cargo_env clean -p rav1d -p rav1d-cli --release --target "$target"
    start=$(date +%s%N)
    cargo_env build -v --locked --offline --profile release --target "$target" -p rav1d-cli --bin dav1d 2>&1 | tee "$dest/build.log" >&2
    end=$(date +%s%N)
    install -m755 "$root/target/$target/release/dav1d" "$dest/dav1d.tmp"
    mv "$dest/dav1d.tmp" "$dest/dav1d"
    cd "$dest"
    sha256sum dav1d > binary.sha256
    printf 'lane=local-cargo\nvariant=%s\npatch_sha256=%s\ncache_key=%s\nbuild_ns=%s\nrustc=%s\ncargo=%s\nvendor=%s\n' "$variant" "$digest" "$key" "$((end-start))" "$RAVEX_RUSTC" "$RAVEX_CARGO" "$RAVEX_VENDOR" > manifest.txt
  )
  printf '%s\n' "$dest"
}
# Use an explicit mode so an old Nix-built baseline is never mixed with a
# locally built candidate in a paired comparison.
command=${1:-}
shift || true
case "$command" in
  build)
    [[ $# == 1 ]] || { echo 'Usage: cached -- build baseline|E001|E002|E003|I001|I003' >&2; exit 2; }
    # Do not call build_one in an if/conditional (errexit would be disabled).
    built=$(build_one "$1")
    printf '%s/dav1d\n' "$built"
    ;;
  candidate|trace)
    [[ $# -ge 2 ]] || { echo 'Usage: cached -- candidate E002 candidate-wide [--out DIR]' >&2; exit 2; }
    variant=$1; mode=$2; shift 2
    case "$command:$variant:$mode" in
      candidate:E001:candidate*|candidate:E002:candidate*|candidate:E003:candidate*|trace:I001:trace|trace:I001:trace-smoke|trace:I003:probe|trace:I003:probe-smoke) ;;
      *) echo 'Invalid variant/mode' >&2; exit 2 ;;
    esac
    baseline=$(build_one baseline)
    selected=$(build_one "$variant")
    export RAVEX_RUST="$baseline/dav1d"
    export RAVEX_CACHE_BASELINE="$baseline" RAVEX_CACHE_SELECTED="$selected"
    export RAVEX_BUILD_LANE=local-cargo
    if [[ $command == candidate ]]; then
      export RAVEX_CANDIDATE="$selected/dav1d" RAVEX_EXPERIMENT="$variant"
    else
      export RAVEX_TRACE="$selected/dav1d"
    fi
    # Keep the lock held during measurement to prevent another cached build
    # from running on this host during the timed runs.
    bash "$RAVEX_RUN_SCRIPT" "$mode" "$@"
    ;;
  *) echo 'Usage: cached -- build VARIANT | candidate VARIANT MODE | trace I001 MODE' >&2; exit 2 ;;
esac
