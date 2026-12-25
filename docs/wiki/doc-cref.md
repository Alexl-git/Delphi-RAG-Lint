# References in doc comments that lead nowhere

The compiler never reads a doc comment. When a class or a method gets a new name, `<see cref="TOrder.PostAll"/>` keeps the old one, the tooltip shows dead text and the page of [site](site) has no link. The rule **doc-cref-unresolved** (ON, warning, since 2.7) finds these references.

```pascal
/// <summary>Books the order; see <see cref="TOrder.PostAll"/>.</summary>
```

```text
uOrders.pas:12:41  [warning] doc-cref-unresolved: The doc comment of 'Book' refers to 'TOrder.PostAll': 'TOrder' has no 'PostAll'
```

When exactly one declaration of the project has the last name of the reference, the message adds it: `; the project has uReader.TReader.Silent`.

## What is checked

The `cref` of `<see>`, `<seealso>`, `<exception>` and `<permission>` in a comment a person wrote. All of these spellings are read:

| Spelling | Read as |
|---|---|
| `TOrder`, `TOrder.Post`, `uOrders.TOrder.Post` | the name, short or qualified |
| `uOrders\|TOrder.Post` | the Unit\|Name form |
| `M:uOrders.TOrder.Post(System.Integer)`, `T:TOrder` | the name behind the prefix, without the parameters |
| `TList{T}`, `` TList`1 `` | the name without the type parameters |
| `SysUtils`, `SysUtils.Exception` | a unit written without its scope name |

A member is looked for in the type and in all its ancestors, in the project index and in the library index.

## What is not reported

The rule speaks only when both indexes rule the name out. It is silent for:

* a member of a type with an ancestor that no index holds, and for a member behind an alias, a variable or a field;
* a name that stands in the code of the unit, for example in a conditional branch that is not compiled;
* a name from a used unit that no index holds;
* a help topic (`Z:orders`, `!:orders`), a sentence in the place of a name, and the addresses in `href`;
* the text that `document` writes. [doc-engine-refresh](doc-engine-refresh) keeps that part up to date.

Without a library index only a member that its own project type cannot have is reported. Give the library with `--library-db`, or name it in `drag-lint.json`.

## Run it

```text
drag-lint lint-all --db <db> --library-db <library.sqlite> --rule doc-cref-unresolved
drag-lint lint uOrders.pas --db <db> --rule doc-cref-unresolved
```

A reference that is meant as plain text is better written as `<c>TOrder.PostAll</c>`. The other documentation rules are on [the documentation policy page](v152-docpol).
