# Forgotten events, incomplete Assign, replaced objects

Since 2.11. Five rules without an autofix. The index knows for each property which field or method stands behind it, and it knows every use of that
field. So it can answer questions that no single file answers: does anybody call this event, does Assign copy every property, who frees this object?

```text
drag-lint lint-all --db App.sqlite --rule event-never-fired
```

A wrong and a right example of each rule: `drag-lint explain <id>`.

| Rule | Severity | Default | Reports |
|---|---|---|---|
| `property-replaces-owned-object` | warning | OFF | a property puts another object where the class keeps one that it created and will free |
| `event-never-fired` | warning | **ON** | an event that no code calls |
| `assign-misses-property` | warning | **ON** | `Assign`, `AssignTo`, `CopyFrom` or `Clone` copies most properties and leaves out one |
| `arguments-in-swapped-order` | warning | OFF | two arguments carry the names of each other's parameters |
| `dataset-field-unknown` | warning | OFF | `FieldByName` asks for a field that the form file does not give the dataset |

All five run in `lint-all` only. One file does not hold the answer.

## property-replaces-owned-object

The constructor creates the object, the destructor frees it, and the property has `write FLines`. Whoever writes `Report.Lines := Memo.Lines` loses the
first list and makes two owners for the second one. A setter that only stores its parameter is the same fault; there the finding stands on the
assignment in the setter.

The usual answer is a setter with `FLines.Assign(Value)`. When nobody should assign at all, remove `write`.

Silent when the setter frees something or calls `Assign`, and when a condition decides about the creation or the release (`if FOwnsLines then`). A test
of the field itself, as in `if Assigned(FLines) then FLines.Free`, does not count as a condition.

The rule is off. The property is an open door, but in the code we read almost nobody goes through it, and some classes take the object over on purpose.

## event-never-fired

The name of the property begins with `On`, `Before` or `After`, its type is an event type, and the field behind it is only stored. A handler can be
assigned in the Object Inspector and never runs.

Silent when any code reads the event or gives it to another routine; when a branch that is not compiled now calls it; when the setter hands the
handler on to an inner object; when the index holds a use of that name it could not bind; when the project was indexed without the bodies of some
files; and for the classes that the type library importer writes.

A library whose event is called only by programs that use it is reported as well. Such an event belongs to the caller; that is rare.

## assign-misses-property

The routine must copy at least three properties, and more than it leaves out. Only a public or published property counts that can be read and
written and that has a field of the class behind it.

A property counts as copied when its name or the name of its field stands in the routine, or in a method of the class that the routine calls, or in the
setter of a property that it copies. A comment counts too: write `{ Handle is not copied }` in the routine, and the rule is silent about it.

Silent for events, for `Tag`, `Name`, `Owner`, `Parent`, `Data`, `Dirty` and `Modified`, for references to components and interfaces, and for a field that
other methods of the class write. That is a state and not a setting. Silent also when no routine reads the property: then nobody sees the difference.

## arguments-in-swapped-order

`CopyData(Target, Source)` for `procedure CopyData(const ASource, ATarget: string)`. Both parameters have the same type, so the compiler cannot help. A leading
`A`, `P`, `L` or `F` does not count.

Silent for names that are only an order, such as `Left` and `Right`, `First` and `Second` or `Width` and `Height`, and in a routine that also calls the same
routine the straight way. The rule is off, because the arguments are sometimes turned round on purpose.

## dataset-field-unknown

A dataset with fields from the Fields Editor has these fields and no others. `FieldByName` for another name raises an exception, whatever the
`SELECT` returns.

Silent for `FindField`, which answers `nil`; for a dataset without such fields; when code adds or clears fields of the dataset; when the options of the
dataset let it create the missing ones; for a form that inherits from another form; and when two forms of the project have the same name.

@@MEASURED@@
