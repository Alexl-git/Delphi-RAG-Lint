# query

`drag-lint query` answers from the index: `--name` and `--qname` find declarations, `--text` searches string literals, form and SQL text and comment prose.

```
drag-lint query --name <symbol-name> --db <db>
drag-lint query --text "<phrase>" --db <db>
```

## When to use it
Use it instead of a text search over the sources. For callers use `query find-callers`.

## Main options
--name and --qname select the symbol; --text searches text; --exact and --case-sensitive narrow the match; --db names the index; --json prints JSON.

## Pitfalls
- A stale index answers short: reindex after editing.
