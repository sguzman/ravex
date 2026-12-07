#!/usr/bin/env bash
set -euo pipefail
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
awk '/^\+fn next_init_index\(/ {on=1} on && /^\+/ {print substr($0,2)} on && /^\+}$/ {exit}' patches/E002-init-candidate-mask.patch > "$tmp/test.rs"
cat >> "$tmp/test.rs" <<'RS'
fn check(n: usize, mask: u64, first: usize) {
    let mut left = mask;
    let got: Vec<_> = std::iter::from_fn(|| next_init_index(&mut left, first)).collect();
    let expected: Vec<_> = (0..n).map(|k| (first+k)%n)
        .filter(|&k| mask & (1u64 << k) != 0).collect();
    assert_eq!(got, expected);
    assert_eq!(left, 0);
}
fn main() {
    for n in 1..=10 {
        for mask in 0..(1u64 << n) {
            for first in 0..n { check(n, mask, first); }
        }
    }
    for n in 11..=64 {
        let all = u64::MAX >> (64-n);
        for first in 0..n {
            for mask in [0, all, 1, 1u64 << (n-1), all & 0x5555555555555555, all & 0xaaaaaaaaaaaaaaaa] {
                check(n, mask, first);
            }
        }
    }
    println!("E002 cyclic mask order tests passed");
}
RS
rustc --edition=2021 -O "$tmp/test.rs" -o "$tmp/test"
"$tmp/test"
