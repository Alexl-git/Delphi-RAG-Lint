# ask: who-writes

**Every routine that assigns a field or property.** One of the diagram questions of the `ask` verb -- see [Diagrams and Charts](Diagrams-and-Charts) for the model, the bundle and click-to-source.

## Asking it

Answered in-process by the engine (`drag-lint ask`) (see [Charts and the IDE](Charts-and-the-IDE)).

From RAD Studio: *drag-lint > Reports > Who writes this field...* -- put the caret on the selection first (see [IDE Menu Reference](IDE-Menu-Reference#reports)).

From a terminal, ask it by name:

```
drag-lint ask who-writes --target MyApp.Orders.TOrder.Total --db <project.sqlite>
```

## You select

A field or a property.

## The chart shows

The member in the middle and every routine that WRITES it, grouped by unit, with the number of write sites per routine. The header carries both totals (writes and reads) so a zero is never mistaken for "nothing touches this".

## It stands on

`member_accesses` rows with mode `write` -- the same bound accesses `query find-callers --resolved` lists for a property or field.

A field that is given away to be changed counts as well (2.10): `Inc`, `Dec`, `Include`, `Exclude` and the other routines of the
compiler that fill their argument, and an argument for an `out` parameter are writes; an argument for a `var` parameter is a read
and a write. An argument for a value or `const` parameter stays a read.

## Parameters

Row cap (default 20); hidden rows are counted in an explicit "+N more" row, never dropped silently.

## Read it carefully

For a property the access is attributed through its accessor (a field-backed property names its field, a method-backed one its getter/setter). Code inside a `with` block is not scope-modelled, so heavy `with` users can UNDERCOUNT.
