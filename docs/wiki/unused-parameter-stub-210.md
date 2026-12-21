# unused-parameter on stubs, and duplicate-global-decl wording (2.1)

Two small lint changes from the false-positive review of two large real projects.

## unused-parameter is silent on a stub body

A routine whose body is empty (`begin end;`) or holds only comments (`{ }`, `(* *)`, `//`) has no code that could use a
parameter, so the finding named a parameter that nobody could remove without breaking the signature of a stub.
Measured on copies of a large server and a large client index: server 31 to 27 findings, client 44 to 41 (the old engine here lacks the N13
event-handler fix, so the difference includes that one case).

Turn the old behaviour back on in the config:

```json
{ "thresholds": { "unused-parameter-skip-empty-body": 0 } }
```

The key is a threshold: any other value, or no key, keeps the default `1` (skip stubs). A body with any statement, even
`Exit;`, still reports its unused parameters.

## duplicate-global-decl: two readings, same rule id

When one project unit redeclares a name that a library unit it uses also declares, the message now says which case it is,
after the site list:

* `same signature as <Unit>.<Name> (a deliberate redeclare, redundant)` - the normalised signature equals one of the
  library declaration's overloads.
* `different signature, hides <Unit>.<Name>` - it does not; the project routine hides the library one.

Severity, rule id and the rest of the text are unchanged. A name the library declares with no signature to compare
keeps the old text.

`drag-lint lint-all --library-db <lib.sqlite> --rule duplicate-global-decl` shows both.