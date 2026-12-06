#!/usr/bin/env bash
set -euo pipefail
timer=$1
dir=$(mktemp -d)
trap 'rm -rf "$dir"' EXIT
"$timer" "$dir/ns" true
[[ $(cat "$dir/ns") =~ ^[1-9][0-9]*$ ]]
rc=0
"$timer" "$dir/ns" sh -c 'exit 37' || rc=$?
[[ $rc == 37 ]]
[[ $(cat "$dir/ns") =~ ^[1-9][0-9]*$ ]]
rc=0
"$timer" "$dir/ns" "$dir/nonexistent" || rc=$?
[[ $rc != 0 ]]
echo 'Timer exit propagation and positive elapsed time passed.'
