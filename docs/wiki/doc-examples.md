# Examples in doc comments that are compiled

An example in a doc comment is the first thing a reader copies. The compiler never reads it, so after a rename it is wrong and nobody notices. Mark the block with `checked="true"` and drag-lint compiles it against your project.

```pascal
/// <summary>Puts pieces on the shelf.</summary>
/// <example><code checked="true">
/// var Shelf := TShelf.Create;
/// Shelf.Add(3);
/// Shelf.Free;
/// </code></example>
procedure Put(ACount: Integer);
```

```text
uShelf.pas:14:1  [warning] doc-example-does-not-compile: The checked example of 'Put' does not compile: E2003 Undeclared identifier: 'Add'
```

The finding is on the line of the comment that holds the error. The rule **doc-example-does-not-compile** (warning, since 2.9) is OFF, because it starts the Delphi compiler.

## Run it

```text
drag-lint document --check-examples --unit uShelf.pas --db <db>
drag-lint document --check-examples --qname uShelf.TShelf.Put --db <db>
drag-lint document --check-examples --project <App.dproj>
drag-lint lint-all --db <db> --rule doc-example-does-not-compile
```

`document --check-examples` ends with `document: 7 example(s) checked, 2 do not compile` and changes no file. With `--json` it prints `checked`, `findings` and `not_checked`.

| Exit code | Meaning |
|---|---|
| 0 | every checked example compiles |
| 1 | an example does not compile or could not be checked, or the declaration is not in the index |
| 2 | wrong use, or no index, project or compiler |

`lint-all` runs the rule only when you name it or switch it on in the configuration. `lint <file>` and the lint of the editor never run it.

## What an example can hold

| The block holds | It is compiled as |
|---|---|
| statements | the body of a procedure |
| `var` ... `begin` ... `end;` | a procedure with these variables |
| a type, a constant or a whole routine | declarations of a unit |

* A `uses` clause at the start of the block adds units. The unit of the comment is always there.
* The example is a caller: it sees only what the `interface` of the unit shows.
* Write `&lt;`, `&gt;` and `&amp;` as everywhere in XML, or put the code into `<![CDATA[` ... `]]>`.
* The code is only compiled, never run.

The compiler gets the search paths, the platform and the conditional defines of the active configuration of the project. `--platform` chooses another platform.

## What is not checked

* A `<code>` block without `checked`, or with `checked="false"`.
* A comment in a conditional branch that the project does not compile.
* A whole `program` or `unit` in a block.
* The examples of a unit that does not compile, and of a file that changed after it was indexed. The run names the file and the reason.

Without a Delphi compiler, or without a known project, nothing is checked and the run says so.

All examples of a unit go into one compile. Each example that fails costs one or two more.