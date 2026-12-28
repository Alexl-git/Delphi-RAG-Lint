# allow

Records a `dl:ok` review of one finding, so it stops being reported without
being fixed. Reach for it when a lint finding is a deliberate, reviewed
exception rather than something you intend to change.

## Reaching it in the IDE
drag-lint > Refactor > Allow a Finding on This Line... works from the caret: confirm the rule (prefilled when the diagnostics hold one for that line), then Yes writes the review and No shows a dry-run preview. The right-click [Allow this message](Allow-this-message) on the Structure form does the same for one tree node.

## Running it from the CLI

```
drag-lint allow <file> --fix-line <L> --fix-rule <id> [--apply] [--reason "<text>"]
```

`--fix-line` and `--fix-rule` identify the exact finding to allow. Per the
usage banner, this is a dry run without `--apply`: "record a dl:ok review of
ONE finding; dry-run without --apply".

## A line without the finding (2.11)

A marker where the rule reports nothing would suppress nothing, so `allow` refuses it: exit code 1 and no write, also in
a dry run. The message names the lines where the rule does report:

```
Refusing to write: lint reports no "empty-except" at Unit1.pas:9, so a marker there would suppress nothing. It reports it at line 10.
```

A rule that only `lint-all` can judge (`unused-public-symbol` for example) is not known from one file. The marker is
written, the exit code is 0, and stderr says that nothing was checked. A marker that is already on the line is always
re-hashed.

A review of a block comment of several lines (`commented-out-code`) also counts when it stands behind the closing `}` or
`*)` (2.8). Before, only the first line of the comment was read, where no review fits.

## Reaching it in the IDE

Reachable in the IDE through the Structure form's right-click menu -- see
[Allow this message](Allow-this-message) for the IDE-side walkthrough
(drag-lint > Show Structure, then right-click a finding and choose "Allow
this message"). The feature map's internal call
site is `TDragLintStructureForm.ShowInButterflyClick (DragLint.Plugin.StructureForm.pas)`.

## Re-stamping a review (`--reason`, 1.52)

A marker's reason can carry a `REVIEWED <yyyy-mm-dd>` stamp (checked by
`review-marker-reason-unreviewed`). When `allow` re-hashes a STALE marker it keeps
the reason but drops that stamp and says so: a re-hash is not a re-review. After
you have re-read the code, pass the new reason and its stamp:

```
drag-lint allow Unit1.pas --fix-line 42 --fix-rule unused-private-member --apply --reason "REVIEWED 2026-11-18 kept for the RTTI streamer"
```

`--reason` REPLACES the marker's reason (it also re-stamps a marker whose hash is
still current); running it again with the same text changes nothing. A marker that `allow`
moves off a wrapped statement's continuation line keeps its reason, minus the stamp.

### One argument, never split (2.2)

`--reason` takes exactly ONE argument and `allow` never splits it: a comma, a semicolon or a dash inside the
text stays in the reason. The cut-off reasons seen when many `allow` calls were scripted came from the CALLER's
quoting, not from `allow`: an unquoted `--reason a, b` (or a PowerShell array in the argument list) reaches the
program as several arguments (`--reason a` and a stray `b`), and only the first becomes the reason. Pass one
quoted string, from a PowerShell variable `$why = "REVIEWED 2026-12-21 kept, see X"` as `--reason $why`.

A stray bare word after the file (the `b` above) is now named on stderr ("allow ignored the extra argument ...
quote it") and the run carries on with the reason it did get, so a cut-off reason is no longer silent.

On a marker SHARED by two rules the reason is one `; `-joined text. Allowing a rule again with a reason that EXTENDS
an existing part (`a, b`, then `a, b, c`) replaces that part; a reason that extends nothing is appended after the
neighbour's, as before. The same reason twice leaves the file untouched.

## What it needs

No index required -- `allow` records the review directly against the given
file (a `dl:ok` marker), without going through a project index database.

## Example

Illustrative:

```
drag-lint allow C:\Projects\MyApp\Unit1.pas --fix-line 42 --fix-rule unused-private-member --apply
```

This would record `Unit1.pas` line 42's `unused-private-member` finding as
reviewed, so it no longer appears in future lint runs.
