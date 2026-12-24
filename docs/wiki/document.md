# document

`drag-lint document` generates or repairs a managed DocInsight comment from what the index knows about a symbol (parameters, raises, callers), for one qualified name or a whole unit, and can strip the generated blocks again.

```
drag-lint document --qname <Foo.TBar.Baz> --db <db>
drag-lint document --unit <file.pas> --db <db> --apply
```

## When to use it
Use it on one symbol or unit; `document-all` covers every indexed unit.

## Main options
--qname names one symbol; --unit a whole unit; --apply writes the change (without it you get a preview); --db names the index.

## Pitfalls
- Reindex first: the comment is written from what the index holds.
