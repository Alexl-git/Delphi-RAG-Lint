# N35 DCU-CE-MEASURE: what a user without RTL/VCL source loses (input for Q18)
Date 2026-12-20. Engine 2.0.0 private copy. Project: drag-lint (src\cli), DB COPY proj.sqlite (760 files, 616 MB), platform library COPY library-Win64-D13 (3.5 GB).
Method: lint-all --db proj --library-db <lib> vs --library-db none (JSON, same DB). 6702 findings with, 6849 without (+147 net).
Rules whose count changes: 8 of 108 firing rules; 100 of 108 are identical.

| rule | with library | without | delta |
|---|---|---|---|
| doc-drift | 210 | 340 | +130 |
| used-unit-not-resolvable | 0 | 34 | +34 |
| noreturn-contract | 8 | 0 | -8 (goes silent) |
| hides-ancestor-virtual | 5 | 0 | -5 (goes silent) |
| unused-unit-in-uses | 5 | 1 | -4 |
| taint-path-traversal | 517 | 513 | -4 |
| dataset-open-without-close | 3 | 6 | +3 |
| default-encoding-io | 15 | 16 | +1 |

Reading: without a library the loss is (a) rules needing an RTL/VCL ancestor or callee go silent: noreturn-contract, hides-ancestor-virtual, 4 taint paths,
4 unused-unit calls; (b) noise appears: 130 doc-drift and 34 used-unit-not-resolvable false positives (an unknown unit/type cannot be graded), 3+1 type-dependent rules over-fire.
Net: ~8 silent-rule hits and ~170 spurious findings on 6.7k = about 2.5 percent of findings change; the rule set itself stays 100 percent usable.

Unresolved references (project DB as built WITH the library): refs 1,181,902. call: 159,560 of 226,188 have no symbol_id, of which 13,252 carry an external_target (bound into the library);
member-access: 112,661 of 222,754, 6,626 with external_target. So about 20k call/member refs resolve ONLY through the library (~9 % of call+member refs). Most remaining NULLs are
receivers untyped for other reasons (N34 classes). A DB indexed without the library would lose those 20k edges; not re-measured here (needs a full reindex).

Caveats: (1) lint-time switch only; the stored resolution in proj.sqlite already used the library. (2) The DB copy was stale (135 of 760 files changed since indexing, 32 outside the closure);
affects both arms equally, the delta is valid, absolute counts are not. (3) One project (drag-lint itself, little VCL/DevExpress); a VCL/DX-heavy app will lose more. (4) Not a .dcu-only run: the library here is built from source; a CE user's library would be built from .dcu symbols only.
Input for Q18: the loss is moderate and mostly silent-rule + noise, not a crash; a library from .dcu is still worth ~9 % of call refs.