# Call edges from DelphiLSP facts (lsp edges)

*Experimental, 2.2.*

The index resolves calls by itself (the "DL" resolver). Where it cannot tell
which routine a call reaches -- typically a call on the result of a routine,
a library generic or a `with` receiver it cannot type -- the call site stays
unbound, and `find-callers` misses it.

`typefacts` asks RAD Studio's DelphiLSP (the compiler's own language server)
for the declaration behind those sites and keeps the answers in a sidecar beside
the index (`<db base>.typefacts.sqlite`). From 2.2 the next `index` run uses
those answers: its last stage, `lsp-edges`, binds each still-unbound site whose
answer names a routine of the project, as an **lsp edge**.

## Steps

1. Ask DelphiLSP once (minutes on a large project; cached afterwards):

   ```
   drag-lint typefacts --project <x.dproj> --db <db>
   ```

2. Re-index as usual. The last stage line says what it did:

   ```
   drag-lint index --project <x.dproj> --db <db>
   ...
   stage: lsp-edges -- started 09:12:04
   lsp-edges: facts=212 used=207 stale=5 bound=136 dl-bound=41 no-target=23 owner-mismatch=7
   ```

   Without a sidecar the stage prints
   `stage: lsp-edges -- skipped, no typefacts sidecar.` and writes nothing.

3. Ask as usual. lsp edges are included and tagged:

   ```
   drag-lint query find-callers --name Bar --resolved --db <db>
     FooDecl.TFoo.Bar:
       FxUnit.Run  (C:\src\FxUnit.pas:12)  [certain]
       FxUnit.Run2  (C:\src\FxUnit.pas:17)  [certain] [lsp]
   ```

   JSON rows of an lsp edge carry `"resolved_by": "lsp"` (DL rows carry no key).

4. For the answer that is the same on every machine, add `--dl-only`.

## Where the tag shows

| Surface | Text | JSON |
|---|---|---|
| `query find-callers` (plain and `--resolved`) | `[lsp]` on the row | `"resolved_by": "lsp"` |
| `usages --width wide` | `[lsp]` on the site row | `"resolved_by": "lsp"` on the site |
| `impact` | `[lsp: N]` on a depth: callers reached ONLY through lsp edges | `"lsp_callers": N` on the level |
| `context` | `[lsp]` on a caller line | `callers[].resolved_by` |
| MCP `find_callers`, `find_usages`, `get_impact`, `get_context_bundle` | as the CLI | as the CLI; argument `dl_only: true` = `--dl-only` |

## The rules

* **DL first.** Every lsp edge is dropped before the index's own resolve pass and
  re-bound after it, so the DL edges -- and everything derived from them -- are
  exactly what an index without DelphiLSP holds. A site the DL resolver binds keeps
  its DL edge; when a later change lets the DL resolver bind a site, its edge
  replaces the lsp edge.
* **A fact counts only while it is fresh.** When the site's file or the
  declaration's file changed since `typefacts` asked, the fact is stale and binds
  nothing (`stale=` on the stage line) until `typefacts` asks again. Deleting the
  sidecar drops every lsp edge on the next `index`.
* **The target is the one routine at the fact's declaration line (2.3).** DelphiLSP
  names a method with a separate body by its implementation line (`procedure
  TFoo.Bar;` below `implementation`), not the interface line; a routine matches when
  its declaration or its implementation starts on that line, in that file, under the
  site's name. Two such routines (overload bodies written on one line) bind nothing
  (`no-target=`). Before 2.3 only the declaration line matched, so every method call
  answered with its body line was `no-target`.
* **The answer must fit the receiver (2.4).** When the index knows the site's
  receiver type, the routine DelphiLSP names must belong to that type, one of its
  ancestors, a helper of one of them, or a descendant (the index typed the receiver
  too generally, for example a function result `TObject`). A class-of type counts as
  its class. Anything else binds nothing (`owner-mismatch=`): DelphiLSP 13 answers
  the array constructor `TBytes.Create(1, 2)` with the constructor of the class the
  call is written in, which would be a wrong certain edge. A receiver the index
  could not type at all is not screened.
* **Nothing changes without facts.** An index that never saw a sidecar has the
  same tables, rows and answers as before 2.2. The `call_edges.resolved_by`
  column is added only with the first lsp edge (NULL = a DL edge).
* `--dl-only` covers every reader: find-callers, impact, context, usages (and the
  MCP tools above), `lint`, `lint-all`, `pr-report` and the charts (`ask`). It is
  the reproducible answer for CI. Since 2.4 it also keeps the typefacts sidecar from
  the typed rules (with-hides-outer-symbol, unsafe-typecast-without-is,
  assignment-narrows and the other rules that read type facts), and
  `ask findings-map --target project` passes it to the lint-all it starts: under
  `--dl-only` no DelphiLSP data reaches a rule or a chart.

## Lint, lint-all and charts (2.2)

DL + lsp edges are the standard for lint and charts too, whenever an index holds lsp
edges. Four guards keep the answers honest:

1. **Every run says which edges it read.** `lint`, `lint-all` and `ask` print one line
   on stderr:

   ```
   edges: dl 4812, lsp 37, facts coverage 92 %
   ```

   `facts coverage` = the share of the typefacts sidecar rows DelphiLSP answered
   (timeouts, errors, null answers and unasked sites are not answered; 0 % without a
   sidecar). With `--json` the line is a note row instead (stdout stays one document), present whenever lsp edges or facts are in play (the index holds an lsp edge, the sidecar has rows, or `--dl-only`); an index that never saw facts keeps its JSON document exactly as before 2.2, so tools that count rows keep their counts:
   `{"rule": "lint-edges", "severity": "info", ..., "reason": "dl+lsp", "edges":
   {"mode": "dl+lsp", "dl": 4812, "lsp": 37, "facts_coverage": 92}}`. Under
   `--dl-only`: `edges: dl 4812, lsp 0, facts coverage 92 % (--dl-only: 37 lsp edge(s)
   not used)` and `"lsp_not_used": 37`.
2. **A finding that exists only because of an lsp edge says so.** Its text line ends in
   `[lsp]`; its JSON row carries `"via": "lsp"`. How it is known: when the index holds
   lsp edges, the verb first runs once with DL edges alone, quietly, and keeps the
   (rule, file, line, column) of each finding; a finding of the real run that the DL
   run did not have is the lsp edges' own. That pass costs a second run of the rules
   and happens only when lsp edges exist.
3. **Baselines and bundles compare like with like.** `--write-baseline` records
   `"edges": {"mode": "dl" | "dl+lsp", "facts_coverage": N}`; a team-export bundle
   records `edge_mode` and `facts_coverage`. A `--baseline` (lint, lint-all) or a
   `pr-report --previous` bundle of the OTHER mode is **refused** (exit 2), with the way
   out: run with `--dl-only`, or record it again. A file from before 2.2 counts as `dl`
   (every edge then was a DL edge), so existing baselines keep working until the index
   gains lsp edges. Why refused and not "compared on the DL subset": a finding's DL twin
   can carry another message or vanish, and a finding only an lsp edge removed would be
   reported as fixed -- the counts would be wrong without saying so.
4. **`--dl-only` works on lint, lint-all and ask too** -- for CI, or to compare with a
   machine that has no DelphiLSP.

**Type facts count as DelphiLSP data (2.4).** The typed rules read the typefacts sidecar
at the sites the index cannot type. The four guards treat those facts like lsp edges: the
collecting DL pass runs whenever the sidecar has answered rows (not only when lsp edges
exist), so a finding only a fact makes ends in `[lsp]`; a run that read type facts is
mode `dl+lsp` (a baseline written before 2.4 from such a run says `dl` and is refused
once -- write it again); under `--dl-only` the banner adds `typed rules read no type
facts` and the JSON census `"facts_not_used": N`.

The compile gate (`lint --fix --compile-gate`, `cycles --fix`) counts compiler errors
before and after an edit: those come from the compiler, not from call edges, and both
builds are made in the same run, so they always compare like with like.

## Pitfalls

* The settings and DelphiLSP version a fact was asked under are checked by
  `typefacts`, not by `index`: after changing defines or the RAD Studio version,
  run `typefacts` again before re-indexing.
* A site whose declaration is in a library unit (RTL, VCL, third party) is not
  bound: the project index has no symbol for it (`no-target=`).

See also: [typefacts](typefacts), [query find-callers](query-find-callers).
