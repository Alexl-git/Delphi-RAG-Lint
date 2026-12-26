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

## Which file is written
- `--unit <file.pas>` with a path, also a file name of the current folder, means that file. When the index holds only a unit of the same name in another folder, nothing is written, exit code 2.
- A name that two indexed files bear, as a unit or as the unit of `--qname`, is refused with both paths, exit code 2. Give `--unit` the path of the file you mean.

## Pitfalls
- Reindex first: the comment is written from what the index holds.
