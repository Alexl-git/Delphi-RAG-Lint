# v169-sonar-3 -- duplication percentage in metrics, and taint-ssrf

Two SonarQube-gap items (1.69).

## metrics --duplication (SQ-7)

`drag-lint metrics --db <db> --duplication` scans the sources of the included units with the duplicate-code
engine (the same one `lint-all` uses, default 150 tokens) and adds the duplicated-lines percentage:

```
duplication: 3.6% of 827796 line(s) in 668 file(s): 29654 duplicated line(s) in 581 block(s) over 189 file(s) (min 150 tokens)
```

With `--json` the document gains a `duplication` member: `min_tokens`, `files_scanned`, `lines`,
`duplicated_lines`, `duplicated_percent`, `duplicated_blocks`, `duplicated_files`. Without the flag
nothing is parsed and the member is absent (opt-in, like `--halstead`).

* `duplicated_blocks` = the clone pairs, so it equals the number of `duplicate-code` findings of `lint-all`
  on the same index at default thresholds, plus the pairs that `lint-all` leaves out (generated units, copies of one file).
* `duplicated_lines` = distinct source lines inside at least one side of a pair; `lines` = the line count of
  the scanned units (`.pas` files that still exist on disk), so the percentage never exceeds 100.
* Measured on DB copies of the server (3.6 %, 32 s) and client (3.0 %, 29 s) indexes of a large client/server app.

## taint-ssrf (SQ-10 family 1)

OFF by default; `--enable taint-ssrf` or `--rule taint-ssrf`. Like every taint rule it needs an index with
`data_flows` (`lint-all --db <db>`). Severity warning, CWE-918 server-side request forgery.

| sink (catalogued, URL argument only) | rows |
|---|---|
| `TIdHTTP` | Get, Post, Put, Head, Options, Patch |
| `THTTPClient` | Get, Post, Put, Head, Options, Patch, Trace, GetRange, GetRequest (arg 1) |
| `TNetHTTPClient` | Get, Post, Put, Head, Options, Patch, Trace; `TNetHTTPRequest.URL :=` |

```pascal
Http.Get(Request.QueryFields.Values['u']);          // taint-ssrf
Http.Get('https://example.org/status');              // silent: fixed URL
Http.Post('https://example.org/in', Request.QueryFields.Values['b']);  // silent: only the body is tainted
```

The Delete verbs are NOT catalogued: the bare name `Delete` also matches `System.Delete(S, I, N)` on an
unresolved receiver (the one hit measured on the server and client copies, in `System.Classes`). There
is no sanitizer category worth cataloguing (an allow-list check looks different in every code base): review a
vetted URL with `dl:ok`. Measured on the same server and client index copies: 0 findings after dropping Delete.