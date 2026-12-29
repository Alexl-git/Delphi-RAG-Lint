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

## Numbers (2.13)
A phrase that is a number also finds the numbers written as an argument of a call: `query --text 8080` finds `BindTCP(8080)`.

```
drag-lint query --text 8080 --source number --db <db>
```

Such a row has the source and the kind `number`. The number is compared as it is written: `$1F90` and `8080` are two texts, `-1` is found
with its sign, and a part of a number needs `--substring`. `--source number` leaves the strings and comments out.

The index holds the numbers of call arguments only. A number in an assignment (`Port := 8080`), in a constant or in a subscript is not
found, so an empty answer does not say that the number is nowhere.

## Pitfalls
- A stale index answers short: reindex after editing.
