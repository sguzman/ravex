#!/usr/bin/env bash
set -Eeuo pipefail
export LC_ALL=C
mode=${1:-local}
shift || true
pix_fmt=yuv420p
case "$mode" in
  local) repeats=10; resolution=1920x1080; frames=360; threads=(1 8) ;;
  isolate) repeats=3; resolution=1920x1080; frames=360; threads=(1 2 4 8 16) ;;
  isolate-smoke) repeats=1; resolution=320x240; frames=24; threads=(1 2) ;;
  profile) repeats=6; resolution=1920x1080; frames=360; threads=(1 8) ;;
  profile-smoke) repeats=2; resolution=320x240; frames=24; threads=(1 2) ;;
  candidate) repeats=6; resolution=1920x1080; frames=360; threads=(1 8) ;;
  candidate-smoke) repeats=2; resolution=320x240; frames=24; threads=(1 2) ;;
  candidate-wide) repeats=6; resolution=1920x1080; frames=360; threads=(1 8 16) ;;
  candidate-smoke-wide) repeats=2; resolution=320x240; frames=24; threads=(1 8 16) ;;
  candidate-smoke10) repeats=2; resolution=320x240; frames=24; threads=(1 2); pix_fmt=yuv420p10le ;;
  ctrace) repeats=3; resolution=1920x1080; frames=360; threads=(1 8 16) ;;
  ctrace-smoke) repeats=1; resolution=320x240; frames=24; threads=(1 2) ;;
  probe) repeats=3; resolution=1920x1080; frames=360; threads=(1 8 16) ;;
  probe-smoke) repeats=1; resolution=320x240; frames=24; threads=(1 2) ;;
  trace) repeats=3; resolution=1920x1080; frames=360; threads=(1 8 16) ;;
  trace-smoke) repeats=1; resolution=320x240; frames=24; threads=(1 2) ;;
  smoke) repeats=2; resolution=320x240; frames=24; threads=(1) ;;
  *) echo "Usage: ravex [local|smoke|isolate|isolate-smoke|profile|profile-smoke|candidate|candidate-smoke|candidate-smoke10|candidate-wide|candidate-smoke-wide|trace|trace-smoke|ctrace|ctrace-smoke|probe|probe-smoke] [--out NEW_DIR]" >&2; exit 2 ;;
esac
stamp=$(date -u +%Y%m%dT%H%M%SZ)
out="$HOME/Downloads/ravex-$mode-$stamp-$$"
if [[ $# -gt 0 ]]; then
  [[ $# == 2 && $1 == --out ]] || { echo "Expected --out NEW_DIR" >&2; exit 2; }
  out=$2
fi
mkdir -p "$(dirname "$out")"
mkdir "$out"
out=$(realpath "$out")
finish() {
  local rc=$?
  trap - EXIT
  printf '%s\n' "$rc" > "$out/exit-code.txt"
  if tar -czf "$out.tar.gz" -C "$(dirname "$out")" "$(basename "$out")"; then
    printf '\nReport (exit %s): %s.tar.gz\n' "$rc" "$out"
  else
    echo "Archive failed; report directory: $out" >&2
    [[ $rc != 0 ]] || rc=1
  fi
  exit "$rc"
}
trap finish EXIT
trap 'echo "Failed at line $LINENO: $BASH_COMMAND" | tee -a "$out/error.log" >&2' ERR
: "${RAVEX_C:?}" "${RAVEX_RUST:?}" "${RAVEX_FFMPEG:?}" "${RAVEX_TIME:?}" "${RAVEX_TIMER:?}"
printf 'mode=%s\nworkspace=%s\nnixpkgs=%s\nC=1a368347e480004ee4b1edd38e4ac1cef509b5b9\nRust=2e7216c20ac2a75de204d6c8d7268b75a45959b4\nresolution=%s\nframes=%s\nrepeats=%s\n' "$mode" "$RAVEX_REV" "$RAVEX_NIXPKGS" "$resolution" "$frames" "$repeats" > "$out/config.txt"
{
  uname -srmo
  lscpu
  printf '\nAvailable CPUs: '; nproc
  printf '\nCPU frequency governors:\n'
  for f in /sys/devices/system/cpu/cpu*/cpufreq/scaling_governor; do [[ ! -r "$f" ]] || cat "$f"; done | sort | uniq -c
  printf '\nPerf permissions: '; cat /proc/sys/kernel/perf_event_paranoid 2>/dev/null || true
  "$RAVEX_RUSTC" -Vv
  "$RAVEX_CC" --version
  "$RAVEX_C" --version
  "$RAVEX_RUST" --version
  "$RAVEX_FFMPEG" -version
  sha256sum "$RAVEX_C" "$RAVEX_RUST"
} > "$out/environment.txt" 2>&1
printf 'build_lane=%s\n' "${RAVEX_BUILD_LANE:-nix-derivation}" >> "$out/config.txt"
if [[ ${RAVEX_BUILD_LANE:-} == local-cargo ]]; then
  for kind in baseline selected; do
    case "$kind" in baseline) dir=$RAVEX_CACHE_BASELINE ;; selected) dir=$RAVEX_CACHE_SELECTED ;; esac
    cp "$dir/build.log" "$out/cache-$kind-build.log"
    cp "$dir/manifest.txt" "$out/cache-$kind-manifest.txt"
    cp "$dir/binary.sha256" "$out/cache-$kind-binary.sha256"
  done
fi
cache="${XDG_CACHE_HOME:-$HOME/.cache}/ravex"
mkdir -p "$cache"
encoding_key='testsrc2:30fps:8bit:crf32:cpu8:threads4:v1'
if [[ $pix_fmt == yuv420p10le ]]; then encoding_key='testsrc2:30fps:10bit:crf32:cpu8:threads4:v1'; fi
key=$(printf '%s\n' "$RAVEX_FFMPEG" "$resolution" "$frames" "$encoding_key" | sha256sum | cut -d' ' -f1)
clip="$cache/$key.ivf"
(
  flock 9
  if [[ ! -s "$clip" ]]; then
    tmp="$clip.tmp.$$"
    trap 'rm -f "$tmp"' EXIT
    "$RAVEX_FFMPEG" -hide_banner -loglevel error -y -f lavfi -i "testsrc2=size=$resolution:rate=30" \
      -frames:v "$frames" -pix_fmt "$pix_fmt" -c:v libaom-av1 -cpu-used 8 -crf 32 -b:v 0 -threads 4 -f ivf "$tmp" > "$out/encode.log" 2>&1
    mv "$tmp" "$clip"
  fi
) 9>"$cache/$key.lock"
sha256sum "$clip" > "$out/input.sha256"
ffprobe -v error -count_frames -select_streams v:0 -show_entries stream=codec_name,width,height,pix_fmt,nb_read_frames -of json "$clip" > "$out/input.json"
jq -e --arg n "$frames" '.streams[0].nb_read_frames == $n' "$out/input.json" >/dev/null
if [[ $mode == ctrace || $mode == ctrace-smoke ]]; then
  : "${RAVEX_CTRACE:?Run ctrace app}"
  sha256sum "$RAVEX_CTRACE" >> "$out/environment.txt"
  printf 'threads,delay,trial,worker_row,loops,flush_parks,idle_parks,picks,scans,rejected,init_scans,dispatch_signals,progress_signals,merge_retries,reset_retries,fg_dispatches,probe_scans,probe_rejected,probe_init_scans,probe_calls,progress_calls\n' > "$out/ctrace.csv"
  for t in "${threads[@]}"; do
    delays=(1)
    (( t == 1 )) || delays+=("$t")
    for d in "${delays[@]}"; do
      p="$out/i002-$t-$d"
      timeout -k 5s 120s "$RAVEX_C" -q -i "$clip" -o "$p-c.md5" --muxer md5 --threads "$t" --framedelay "$d" > "$p-c.log" 2>&1
      test -s "$p-c.md5"
      if [[ -f "$out/reference.md5" ]]; then cmp "$out/reference.md5" "$p-c.md5"; else cp "$p-c.md5" "$out/reference.md5"; fi
      for ((i=1;i<=repeats;i++)); do
        prefix="$p-$i"
        timeout -k 5s 120s "$RAVEX_CTRACE" -q -i "$clip" -o "$prefix.md5" --muxer md5 --threads "$t" --framedelay "$d" > "$prefix.log" 2>&1
        cmp "$out/reference.md5" "$prefix.md5"
        awk -F, -v t="$t" -v d="$d" -v i="$i" '/^RAVEX_CTRACE,/ {
          if(NF!=18) exit 1
          for(k=2;k<=18;k++) if($k !~ /^[0-9]+$/) exit 1
          printf "%s,%s,%s,%s",t,d,i,++n
          for(k=2;k<=18;k++) printf ",%s",$k
          printf "\n"
        } END {if(t>1 && n!=t) exit 1; if(t==1 && n!=0) exit 1}' "$prefix.log" >> "$out/ctrace.csv"
      done
    done
  done
  echo 'I002 C scheduler diagnostic checks passed (not performance timings).' | tee "$out/summary.txt"
  exit 0
fi
if [[ $mode == probe || $mode == probe-smoke ]]; then
  : "${RAVEX_TRACE:?Run the trace flake app}"
  sha256sum "$RAVEX_TRACE" >> "$out/environment.txt"
  printf 'threads,delay,trial,worker_row,picks,empty,blocked,possible,unknown,visits\n' > "$out/probe.csv"
  for t in "${threads[@]}"; do
    delays=(1)
    (( t == 1 )) || delays+=("$t")
    for d in "${delays[@]}"; do
      p="$out/i003-$t-$d"
      printf 'I003: %s threads, frame delay %s\n' "$t" "$d"
      timeout -k 5s 120s "$RAVEX_C" -q -i "$clip" -o "$p-c.md5" --muxer md5 --threads "$t" --framedelay "$d" > "$p-c.log" 2>&1
      test -s "$p-c.md5"
      if [[ -f "$out/reference.md5" ]]; then cmp "$out/reference.md5" "$p-c.md5"; else cp "$p-c.md5" "$out/reference.md5"; fi
      for ((i=1;i<=repeats;i++)); do
        prefix="$p-$i"
        timeout -k 5s 120s "$RAVEX_TRACE" -q -i "$clip" -o "$prefix.md5" --muxer md5 --threads "$t" --framedelay "$d" > "$prefix.log" 2>&1
        cmp "$out/reference.md5" "$prefix.md5"
        awk -F, -v t="$t" -v d="$d" -v i="$i" '/^RAVEX_PROBE,/ {
          if(NF!=7 || $2!=$3+$4+$5+$6 || $7>128*$2) exit 1
          for(k=2;k<=7;k++) if($k !~ /^[0-9]+$/) exit 1
          printf "%s,%s,%s,%s",t,d,i,++n
          for(k=2;k<=7;k++) printf ",%s",$k
          printf "\n"
        } END {if(t>1 && n!=t) {print "Expected " t " worker records, got " n+0 > "/dev/stderr"; exit 1} if(t==1 && n!=0) exit 1}' "$prefix.log" >> "$out/probe.csv"
      done
    done
  done
  echo 'I003 correctness checks passed; diagnostic counters saved (not performance timings).' | tee "$out/summary.txt"
  exit 0
fi
if [[ $mode == trace || $mode == trace-smoke ]]; then
  : "${RAVEX_TRACE:?Run the trace flake app}"
  sha256sum "$RAVEX_TRACE" >> "$out/environment.txt"
  printf 'threads,delay,trial,worker_row,loops,flush_parks,idle_parks,picks,scans,rejected,init_scans,dispatch_signals,progress_signals,merge_retries,reset_retries,fg_dispatches,remove_failures\n' > "$out/trace.csv"
  for t in "${threads[@]}"; do
    delays=(1)
    (( t == 1 )) || delays+=("$t")
    for d in "${delays[@]}"; do
      p="$out/i001-$t-$d"
      printf 'I001: %s threads, frame delay %s\n' "$t" "$d"
      timeout -k 5s 120s "$RAVEX_C" -q -i "$clip" -o "$p-c.md5" --muxer md5 --threads "$t" --framedelay "$d" > "$p-c.log" 2>&1
      test -s "$p-c.md5"
      if [[ -f "$out/reference.md5" ]]; then cmp "$out/reference.md5" "$p-c.md5"; else cp "$p-c.md5" "$out/reference.md5"; fi
      for ((i=1;i<=repeats;i++)); do
        prefix="$p-$i"
        timeout -k 5s 120s "$RAVEX_TRACE" -q -i "$clip" -o "$prefix.md5" --muxer md5 --threads "$t" --framedelay "$d" > "$prefix.log" 2>&1
        cmp "$out/reference.md5" "$prefix.md5"
        awk -F, -v t="$t" -v d="$d" -v i="$i" '/^RAVEX_TRACE,/ {
          if(NF!=14) exit 1
          for(k=2;k<=14;k++) if($k !~ /^[0-9]+$/) exit 1
          printf "%s,%s,%s,%s",t,d,i,++n
          for(k=2;k<=14;k++) printf ",%s",$k
          printf "\n"
        } END {if(t>1 && n!=t) {print "Expected " t " worker records, got " n+0 > "/dev/stderr"; exit 1} if(t==1 && n!=0) exit 1}' "$prefix.log" >> "$out/trace.csv"
      done
    done
  done
  echo 'I001 correctness checks passed; diagnostic counters saved (not performance timings).' | tee "$out/summary.txt"
  exit 0
fi
if [[ $mode == candidate* ]]; then
  : "${RAVEX_CANDIDATE:?Run the candidate flake app}"
  experiment=${RAVEX_EXPERIMENT:-E001}
  [[ $experiment == E001 || $experiment == E002 || $experiment == E003 ]]
  printf 'experiment=%s\npix_fmt=%s\n' "$experiment" "$pix_fmt" >> "$out/config.txt"
  sha256sum "$RAVEX_CANDIDATE" >> "$out/environment.txt"
  printf 'threads,delay,pair,order,decoder,elapsed_ns,user_s,system_s,voluntary_switches,involuntary_switches,peak_rss_kib,minor_faults,major_faults\n' > "$out/candidate.csv"
  for t in "${threads[@]}"; do
    delays=(1)
    (( t == 1 )) || delays+=("$t")
    for d in "${delays[@]}"; do
      p="$out/${experiment,,}-$t-$d"
      printf '%s: %s threads, frame delay %s\n' "$experiment" "$t" "$d"
      for name in c baseline candidate; do
        case "$name" in c) bin=$RAVEX_C ;; baseline) bin=$RAVEX_RUST ;; candidate) bin=$RAVEX_CANDIDATE ;; esac
        timeout -k 5s 120s "$bin" -q -i "$clip" -o "$p-$name.md5" --muxer md5 --threads "$t" --framedelay "$d" > "$p-$name-check.log" 2>&1
        test -s "$p-$name.md5"
      done
      cmp "$p-c.md5" "$p-baseline.md5"
      cmp "$p-c.md5" "$p-candidate.md5"
      if [[ -f "$out/reference.md5" ]]; then cmp "$out/reference.md5" "$p-c.md5"; else cp "$p-c.md5" "$out/reference.md5"; fi
      for name in baseline candidate; do
        bin=$RAVEX_RUST; [[ $name != candidate ]] || bin=$RAVEX_CANDIDATE
        timeout -k 5s 120s "$bin" -q -i "$clip" -o /dev/null --muxer null --threads "$t" --framedelay "$d" > "$p-$name-warmup.log" 2>&1
      done
      for ((i=1;i<=repeats;i++)); do
        order=(baseline candidate)
        if (( i % 2 == 0 )); then order=(candidate baseline); fi
        pos=0
        for name in "${order[@]}"; do
          pos=$((pos+1)); bin=$RAVEX_RUST; [[ $name != candidate ]] || bin=$RAVEX_CANDIDATE
          prefix="$p-$i-$name"
          "$RAVEX_TIMER" "$prefix.ns" "$RAVEX_TIME" -f '%U,%S,%w,%c,%M,%R,%F' -o "$prefix.resources" timeout -k 5s 120s "$bin" -q -i "$clip" -o /dev/null --muxer null --threads "$t" --framedelay "$d" > "$prefix.log" 2>&1
          printf '%s,%s,%s,%s,%s,%s,%s\n' "$t" "$d" "$i" "$pos" "$name" "$(cat "$prefix.ns")" "$(cat "$prefix.resources")" >> "$out/candidate.csv"
        done
      done
    done
  done
  echo "$experiment correctness checks passed; candidate paired measurements saved." | tee "$out/summary.txt"
  exit 0
fi
if [[ $mode == isolate || $mode == isolate-smoke ]]; then
  printf 'mask,threads,delay,pair,order,decoder,elapsed_ns,peak_rss_kib\n' > "$out/isolation.csv"
  masks=(auto avx2 avx512icl)
  # Restrict AVX-512 requests on hosts without the base capability.
  if ! grep -qw avx512f /proc/cpuinfo; then masks=(auto avx2); fi
  if ! grep -qw avx2 /proc/cpuinfo; then masks=(auto); fi
  for mask in "${masks[@]}"; do
    args=()
    [[ $mask == auto ]] || args=(--cpumask "$mask")
    for t in "${threads[@]}"; do
      delays=(1)
      (( t == 1 )) || delays+=("$t")
      for d in "${delays[@]}"; do
        # Limit the full factorial: scheduling comparison at auto; ISA comparison at normal delay.
        if [[ $mask != auto && $d != "$t" ]]; then continue; fi
        p="$out/$mask-$t-$d"
        printf 'Isolation: %s, %s threads, frame delay %s\n' "$mask" "$t" "$d"
        for name in c rust; do
          bin=$RAVEX_C; [[ $name != rust ]] || bin=$RAVEX_RUST
          "$bin" -q -i "$clip" -o "$p-$name.md5" --muxer md5 --threads "$t" --framedelay "$d" "${args[@]}" > "$p-$name-check.log" 2>&1
          test -s "$p-$name.md5"
          "$bin" -q -i "$clip" -o /dev/null --muxer null --threads "$t" --framedelay "$d" "${args[@]}" > "$p-$name-warmup.log" 2>&1
        done
        cmp "$p-c.md5" "$p-rust.md5"
        if [[ -f "$out/reference.md5" ]]; then cmp "$out/reference.md5" "$p-c.md5"; else cp "$p-c.md5" "$out/reference.md5"; fi
        for ((i=1;i<=repeats;i++)); do
          order=(c rust)
          if (( i % 2 == 0 )); then order=(rust c); fi
          pos=0
          for name in "${order[@]}"; do
            pos=$((pos+1)); bin=$RAVEX_C; [[ $name != rust ]] || bin=$RAVEX_RUST
            prefix="$p-$i-$name"
            "$RAVEX_TIMER" "$prefix.ns" "$RAVEX_TIME" -f '%M' -o "$prefix.rss" "$bin" -q -i "$clip" -o /dev/null --muxer null --threads "$t" --framedelay "$d" "${args[@]}" > "$prefix.log" 2>&1
            printf '%s,%s,%s,%s,%s,%s,%s,%s\n' "$mask" "$t" "$d" "$i" "$pos" "$name" "$(cat "$prefix.ns")" "$(cat "$prefix.rss")" >> "$out/isolation.csv"
          done
        done
      done
    done
  done
  echo 'Isolation correctness checks passed; raw timings saved.' | tee "$out/summary.txt"
  exit 0
fi
if [[ $mode == profile || $mode == profile-smoke ]]; then
  printf 'threads,delay,pair,order,decoder,elapsed_ns,user_s,system_s,voluntary_switches,involuntary_switches,peak_rss_kib,minor_faults,major_faults\n' > "$out/profile.csv"
  for t in "${threads[@]}"; do
    delays=(1)
    (( t == 1 )) || delays+=("$t")
    for d in "${delays[@]}"; do
      p="$out/profile-$t-$d"
      printf 'Profile: %s threads, frame delay %s\n' "$t" "$d"
      for name in c rust; do
        bin=$RAVEX_C; [[ $name != rust ]] || bin=$RAVEX_RUST
        "$bin" -q -i "$clip" -o "$p-$name.md5" --muxer md5 --threads "$t" --framedelay "$d" > "$p-$name-check.log" 2>&1
        test -s "$p-$name.md5"
        "$bin" -q -i "$clip" -o /dev/null --muxer null --threads "$t" --framedelay "$d" > "$p-$name-warmup.log" 2>&1
      done
      cmp "$p-c.md5" "$p-rust.md5"
      if [[ -f "$out/reference.md5" ]]; then cmp "$out/reference.md5" "$p-c.md5"; else cp "$p-c.md5" "$out/reference.md5"; fi
      for ((i=1;i<=repeats;i++)); do
        order=(c rust)
        if (( i % 2 == 0 )); then order=(rust c); fi
        pos=0
        for name in "${order[@]}"; do
          pos=$((pos+1)); bin=$RAVEX_C; [[ $name != rust ]] || bin=$RAVEX_RUST
          prefix="$p-$i-$name"
          "$RAVEX_TIMER" "$prefix.ns" "$RAVEX_TIME" -f '%U,%S,%w,%c,%M,%R,%F' -o "$prefix.resources" "$bin" -q -i "$clip" -o /dev/null --muxer null --threads "$t" --framedelay "$d" > "$prefix.log" 2>&1
          printf '%s,%s,%s,%s,%s,%s,%s\n' "$t" "$d" "$i" "$pos" "$name" "$(cat "$prefix.ns")" "$(cat "$prefix.resources")" >> "$out/profile.csv"
        done
      done
      if [[ $mode == profile ]]; then
        if command -v perf >/dev/null 2>&1; then
          for name in c rust; do
            bin=$RAVEX_C; [[ $name != rust ]] || bin=$RAVEX_RUST
            if ! perf stat -x, -o "$p-$name-perf.csv" -e task-clock,context-switches,cpu-migrations,cycles,instructions,branches,branch-misses,cache-misses -- "$bin" -q -i "$clip" -o /dev/null --muxer null --threads "$t" --framedelay "$d" > "$p-$name-perf.log" 2>&1; then
              echo "perf unavailable for $t/$d/$name; GNU time measurements unaffected" >> "$out/perf-status.txt"
            fi
          done
        else
          echo "perf executable not found; GNU time measurements unaffected" > "$out/perf-status.txt"
        fi
      fi
    done
  done
  echo 'Profile correctness checks passed; CPU and context-switch measurements saved.' | tee "$out/summary.txt"
  exit 0
fi
decode() {
  local bin=$1 t=$2 mux=$3 dest=$4
  "$bin" -q -i "$clip" -o "$dest" --muxer "$mux" --threads "$t" --framedelay "$t"
}
printf 'threads,pair,order,decoder,elapsed_ns,peak_rss_kib\n' > "$out/timings.csv"
for t in "${threads[@]}"; do
  printf 'Checking decoded output (%s threads)\n' "$t"
  decode "$RAVEX_C" "$t" md5 "$out/c-$t.md5" > "$out/c-$t-check.log" 2>&1
  decode "$RAVEX_RUST" "$t" md5 "$out/rust-$t.md5" > "$out/rust-$t-check.log" 2>&1
  [[ -s "$out/c-$t.md5" && -s "$out/rust-$t.md5" ]]
  cmp "$out/c-$t.md5" "$out/rust-$t.md5"
  decode "$RAVEX_C" "$t" null /dev/null > "$out/c-$t-warmup.log" 2>&1
  decode "$RAVEX_RUST" "$t" null /dev/null > "$out/rust-$t-warmup.log" 2>&1
  for ((i=1; i<=repeats; i++)); do
    order=(c rust); if (( i % 2 == 0 )); then order=(rust c); fi
    pos=0
    for name in "${order[@]}"; do
      pos=$((pos+1)); bin=$RAVEX_C; [[ $name != rust ]] || bin=$RAVEX_RUST
      prefix="$out/$t-$i-$name"
      "$RAVEX_TIMER" "$prefix.ns" "$RAVEX_TIME" -f '%M' -o "$prefix.rss" "$bin" -q -i "$clip" -o /dev/null --muxer null --threads "$t" --framedelay "$t" > "$prefix.log" 2>&1
      printf '%s,%s,%s,%s,%s,%s\n' "$t" "$i" "$pos" "$name" "$(cat "$prefix.ns")" "$(cat "$prefix.rss")" >> "$out/timings.csv"
    done
  done
  if [[ $mode == local ]] && command -v perf >/dev/null 2>&1; then
    for name in c rust; do
      bin=$RAVEX_C; [[ $name != rust ]] || bin=$RAVEX_RUST
      if ! perf stat -x, -o "$out/perf-$t-$name.csv" -e cycles,instructions,branches,branch-misses,cache-references,cache-misses -- "$bin" -q -i "$clip" -o /dev/null --muxer null --threads "$t" --framedelay "$t" > "$out/perf-$t-$name.log" 2>&1; then
        echo "perf unavailable for $t/$name (not a benchmark failure)" >> "$out/perf-status.txt"
      fi
    done
  elif [[ $mode == local ]]; then
    echo "perf executable not found (not a benchmark failure)" >> "$out/perf-status.txt"
  fi
done
awk -F, 'NR>1 {key=$1 SUBSEP $2; if($4=="c") c[key]=$5; else r[key]=$5; n[$1]=1}
END {print "threads,pair,overhead_percent"; for(k in c) {split(k,a,SUBSEP); if(k in r) printf "%s,%s,%.6f\n",a[1],a[2],100*(r[k]/c[k]-1)}}' "$out/timings.csv" > "$out/paired-overhead.csv"
printf 'Correctness checks passed; raw paired timings saved.\n' > "$out/summary.txt"
cat "$out/summary.txt"
