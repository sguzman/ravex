#!/usr/bin/env bash
set -euo pipefail
dir=$1
wide=${2:-0}
expected_rows=13
[[ $wide != 1 ]] || expected_rows=21
[[ $(cat "$dir/exit-code.txt") == 0 ]]
[[ -s "$dir/reference.md5" ]]
awk -F, -v wide="$wide" -v expected_rows="$expected_rows" '
NR==1 {if($0!="threads,delay,pair,order,decoder,elapsed_ns,user_s,system_s,voluntary_switches,involuntary_switches,peak_rss_kib,minor_faults,major_faults") exit 1; next}
{
  if(NF!=13 || !($1==1&&$2==1 || (!wide&&$1==2 || wide&&($1==8||$1==16))&&($2==1||$2==$1)) || $3<1 || $3>2 || $4<1 || $4>2 || $6<=0 || $11<=0) exit 1
  expected=($3==1 ? ($4==1?"baseline":"candidate") : ($4==1?"candidate":"baseline"))
  if($5!=expected) exit 1
  for(i=6;i<=13;i++) if($i !~ /^[0-9]+([.][0-9]+)?$/) exit 1
  key=$1 SUBSEP $2 SUBSEP $3 SUBSEP $4
  if(seen[key]++) exit 1
}
END {if(NR!=expected_rows) exit 1}' "$dir/candidate.csv"
for f in "$dir"/e*-*.md5; do cmp "$dir/reference.md5" "$f"; done
tar -tzf "$dir.tar.gz" > "$dir.archive-list"
grep -Fx "$(basename "$dir")/candidate.csv" "$dir.archive-list"
echo 'Candidate smoke report contract passed.'
