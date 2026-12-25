# field-written-never-read

A **project-wide** lint rule: a class field that the code assigns but that nothing reads. The value is
stored for nobody, so either the assignment is left over from deleted code or the read was forgotten.
**ON** by default, category `project-wide`, severity `hint`, no autofix.

```pascal
type
  TLoader = class
  private
    FFileName: string;    // reported: only the constructor assigns it
    FCount   : Integer;   // silent: Total reads it
```

## Running it

```
drag-lint lint-all --db <project.sqlite>                                   (ON by default)
drag-lint lint-all --db <project.sqlite> --rule field-written-never-read   (only this rule)
drag-lint lint-all --db <project.sqlite> --disable field-written-never-read
```

It needs a project index. `lint <file>` without an index says that the project rules did not run, and an
index too old to hold reads and writes gives one finding that starts with `NOT RUN`: an empty answer
always means that the fields were checked.

## What it judges

Private and strict private fields, and every field of a class declared in the implementation section.
A field that another unit can name is not judged, because that unit may be outside the index. The
index proposes a field; the source text of its unit and of the include files then has to show that every
place that names it is an assignment to it. A read that stands in a comment is not a read.

Five or more classes with an equal field (same name and type, as generated code has) are **one**
finding. It stands on the first class and gives the number of the others.

## Never reported

- published fields and the fields of the default section, which the form loader fills;
- a field, or a class, with an attribute, and a unit that reads fields through RTTI;
- interface, procedural and Variant types: assigning an interface keeps the object alive, and a call
  through a procedural field is a read;
- `absolute` fields, record fields, a field that is written through a hard cast to its class;
- a field declared after one whose address is taken: the memory may be read through the pointer.

## Reviewing a finding

`// dl:ok field-written-never-read -- <reason>` on the declaration line, for example for a value kept to
be seen in the debugger.

## Measured

All 26 findings on four real projects were read by hand, and all 26 were right: one of them stands for
133 generated classes.
