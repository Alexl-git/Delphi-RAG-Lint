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
   lsp-edges: facts=212 used=207 stale=5 bound=143 dl-bound=41 no-target=23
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
* **Nothing changes without facts.** An index that never saw a sidecar has the
  same tables, rows and answers as before 2.2. The `call_edges.resolved_by`
  column is added only with the first lsp edge (NULL = a DL edge).
* `--dl-only` covers find-callers, impact, context and usages (and the MCP tools
  above). Charts and lint rules read the edges directly and include lsp edges.

## Pitfalls

* The settings and DelphiLSP version a fact was asked under are checked by
  `typefacts`, not by `index`: after changing defines or the RAD Studio version,
  run `typefacts` again before re-indexing.
* A site whose declaration is in a library unit (RTL, VCL, third party) is not
  bound: the project index has no symbol for it (`no-target=`).

See also: [typefacts](typefacts), [query find-callers](query-find-callers).
