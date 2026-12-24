# review-marker-remeasured

A hint (default OFF since 1.67, severity `hint`, group review-markers, since 1.52.0-alpha) on a `dl:ok`
marker that still suppresses its finding but was not stamped under the current hash.

Since 1.67 it is housekeeping, not a finding: a default run prints ONE stderr line instead,
`` drag-lint: note: N dl:ok marker(s) are still valid but stamped under an older hash -- re-stamp them with `allow`, or list them with --enable review-marker-remeasured. ``
Pass `--enable review-marker-remeasured`
(or narrow the run with `--rule <the marker's rule>`) to list each marker as before.

## When it fires

A `dl:ok <rule> @<hash>` on a routine-metric rule (cyclomatic, length, nesting and the like)
carries a hash of the routine and the measured metric. 1.52 measures with the v2 hash. A marker
whose hash is not the v2 one can still be valid:

* **re-measured** -- the routine is unchanged since the review; only the engine's
  measure algorithm moved. The marker stays valid.
* **legacy** -- the marker was stamped under the 1.51.0 "v1" header|metric hash and that hash
  still matches the routine. The marker stays valid.

In both cases the finding stays suppressed and the hint names the re-stamp command:

```
dl:ok marker for "<rule>" was stamped under the 1.51.0 hash; re-measured under the v2 hash and
still valid (finding stays suppressed). Re-stamp it with: allow --fix-line <N> --fix-rule <rule>
```

A marker whose hash matches neither is stale and gets `review-marker-stale` instead.

## What to do

Run the command the hint names, for example:

```
drag-lint allow <file.pas> --fix-line 120 --fix-rule cyclomatic-complexity --apply
```

Without `--apply` it is a dry run; with it, it rewrites the marker's `@hash` to the current one; the reason text is kept.

## Related

* `review-marker-stale` -- the code changed since the review.
* `review-marker-unused` -- the marker suppresses nothing. Since 2.6 a `unit-used-by-no-unit` marker in a unit that
  another program (`.dproj` / `.dpr` near this one) also lists is left alone: this index sees the unit used, the
  other program's may not, and the marker is there for that one.
