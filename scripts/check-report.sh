#!/usr/bin/env bash
set -euo pipefail
dir=$1
[[ $(cat "$dir/exit-code.txt") == 0 ]]
[[ -s "$dir/c-1.md5" ]]
cmp "$dir/c-1.md5" "$dir/rust-1.md5"
[[ $(wc -l < "$dir/timings.csv") == 5 ]]
[[ $(wc -l < "$dir/paired-overhead.csv") == 3 ]]
awk -F, 'NR==1 {next} NF!=6 || $1!=1 || $2<1 || $2>2 || $3<1 || $3>2 || $5<=0 || $6<=0 {exit 1}
{ expected=($2==1 ? ($3==1?"c":"rust") : ($3==1?"rust":"c")); if($4!=expected) exit 1; key=$2 SUBSEP $3; if(seen[key]++) exit 1 }
END {if(NR!=5) exit 1}' "$dir/timings.csv"
tar -tzf "$dir.tar.gz" > "$dir.archive-list"
grep -Fx "$(basename "$dir")/timings.csv" "$dir.archive-list"
grep -Fx "$(basename "$dir")/exit-code.txt" "$dir.archive-list"
echo 'Smoke report contract passed.'
