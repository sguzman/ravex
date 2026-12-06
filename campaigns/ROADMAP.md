# Research campaigns

Status: bootstrap / C01 pending. Campaigns are sequential unless independent and explicitly useful. Negative results count as research.

| ID | Objective | Acceptance |
|---|---|---|
| C01 | Current/historical baseline and corpus | Exact pins, correctness gates, repeatable local paired measurements, 8/10-bit and diverse real clips, explicit uncertainty; reproduce historical comparator separately |
| C02 | Differential profiles | Attribute runtime and sample hot functions on identical clips/settings; map C/Rust counterparts |
| C03 | Compiler configurations | Compare pinned toolchains, LTO, codegen units, PGO, target flags without conflating source changes |
| C04 | Initialization and allocation | Isolated patches and measurements; explain safety |
| C05 | Bounds and abstractions | Safe restructuring with correctness checks |
| C06 | LLVM IR and assembly | Identify reproducible code-generation differences |
| C07 | Layout and locality | Explain changes with cache evidence and correctness |
| C08 | Threading | Scale and profile synchronization |
| C09 | Automated hypotheses | Bounded, controlled experiments with negative results recorded |
| C10 | Compiler reproductions | Minimized examples, exact versions and assembly |
| C11 | Validation and upstream | Re-test on independent clips, no new unjustified unsafe code, prepare upstream-ready patches |

Do not declare parity from a synthetic clip or CI timings. No bounty claim or upstream submission without verification and explicit approval.
