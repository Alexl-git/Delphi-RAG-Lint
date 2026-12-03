# repo adopt-regions -- mark the unmarked generated ORM code

*Since 1.65 (lane ORMT-B, ORM redo T4). The `--json` plan (T7) also covers gen-orm, update-orm, gen-dataservice and
upgrade-orm-headers.*

## Why

`repo update-orm` rewrites only the `DB-RAD <id>` regions of an ORM unit. In the ORM3 SERVER and CLIENT units about
90 % of the generated code (the class declaration, the constructor, EnsureQueriesPrepared, NextID, Load, Save, ...)
carries no region marker, so a region-only tool cannot redo it. `adopt-regions` puts the markers in, without changing
one byte of the code.

## What it does

For every table of the repository (or `--table`), it reads `i<T>.PAS` / `u<T>.PAS` (`--code-dir`),
`u<T>_SERVER.PAS` (`--server-dir`) and `u<T>_CLIENT.PAS` (`--client-dir`), generates what the generator writes for
the same unit (for the data services both the TableTools "fat" form and the 1.59 thin form) and compares member by
member:

* a member is a `T... = class / interface / record` declaration of the interface section, or a routine of the
  implementation section (header in column 1 up to the next `end;` in column 1);
* the comparison ignores whitespace, `drag-lint:auto` doc blocks and the interface GUID; a region nested in the member
  (DB-RAD 8 inside Load) is compared by its id only, so update-orm can keep rewriting it;
* a member that equals the generated one is wrapped:

```pascal
{$REGION 'DB-RAD A-NEXTID hash=0123456789abcdef'}
function TDataService_TOOLDEF_SERVER.NextID: Int64; // 1
...
end;
{$ENDREGION 'DB-RAD A-NEXTID'}
```

The id is `A-` plus the member name (`-2`, `-3` for an overload). The hash is the whitespace-blind hash update-orm
uses, taken over the member with each nested region replaced by its id.

Left unmarked and listed:

| `keep <member>: ...` | why |
|---|---|
| `n line(s) the generator does not write` | the member was edited by hand (or by an older generator) |
| `inside the region '<name>'` | it sits in a hand region (MicStream prototype ...) |
| `a region marker crosses the member` | a region starts in it and ends outside, or the other way |
| `inside or across a conditional` | `{$IFDEF}` around or through it |

Members the generator does not write at all are counted as `hand members`. A member already inside a `DB-RAD A-`
region or a numbered ORM region is skipped silently, so a second run changes nothing.

### --include-edited

Adopts the hand-edited members too, but writes the hash of the **generated** body on their start marker. The body
does not match that hash, so every tool that applies the update-orm hash rule reads the region as hand-edited and
leaves it alone unless `--overwrite-edited` names it. Measured on a copy of ORM3 (2026-12-02): strict mode adopts
1,064 SERVER / 5,634 CLIENT / 3,854 OBJECTS lines; with `--include-edited` 62,024 / 23,634 / 18,914.

## Refused units

A unit is left unchanged and listed as `REFUSED` when it holds a byte above 127, a comment or string left open, regions
that do not nest, or markers update-orm refuses. A dry run still exits 0; `--apply` exits 1 and writes the other units.

## Usage

```
drag-lint repo adopt-regions (--repo <file> | --project <project file>) [--code-dir <folder>] [--server-dir <folder>]
  [--client-dir <folder>] [--table <T,...>] [--include-edited] [--json] [--apply [--no-backup]]
```

Without `--apply` it is a dry run: the plan and a diff per unit. `--apply` writes 7-bit ASCII with the unit's own line
ends and copies each unit to `<file>.BCK<n>` first (unless `--no-backup`). Removing the inserted marker lines always
gives the old file back.

## The JSON plan (T7)

`--json` prints one document for adopt-regions and for the other ORM generator verbs:

```json
{"verb":"adopt-regions","apply":false,
 "units":[{"file":"...uTOOLDEF_SERVER.PAS","kind":"changed","regions":[{"id":"A-NEXTID","differing_lines":41}],
           "uses":[],"diff":"--- ...","adopted":[{"id":"A-NEXTID","member":"...NextID","first_line":449,
           "last_line":489,"edited":false,"differing_lines":0}],"kept":[...],"hand_members":[...]}],
 "skipped":[{"text":"...: REFUSED, ...","refused":true}],
 "summary":{"new":0,"changed":1,"unchanged":0,"skipped":0,"refused":0,"written":0,"adopted":2,"kept":9}}
```

For adopt-regions, `regions[].differing_lines` is the number of lines the region wraps. update-orm fills `regions`
with the regions whose body changes and `uses` with its `uses +X / -X` lines. `diff` is present on a dry run only.

## Finding adopted regions

`drag-lint query regions --region "DB-RAD A-*" --db <db>` (1.65) lists the indexed symbols per adopted region.
