# reset-misses-field

A **project-wide** lint rule: a `Clear`, `Reset` or `Initialize` that sets most fields of its class to fixed
values but leaves one out. The object is used again and still holds the old value of that field.
**OFF** by default, category `project-wide`, severity `warning`, no autofix.

```pascal
procedure TOrder.Clear;      // reported: sets 3 of 4 fields but not FState
begin
  FId:= 0;
  FName:= '';
  FTotal:= 0;
end;
```

## Running it

```
drag-lint lint-all --db <project.sqlite> --rule reset-misses-field     (only this rule)
drag-lint lint-all --db <project.sqlite> --enable reset-misses-field   (with the default rules)
```

It needs a project index. `lint <file>` without an index says that the project rules did not run, and an
index too old to hold reads and writes gives one finding that starts with `NOT RUN`.

## When it reports

All of these must hold:

- the routine has no parameters, and at least 4 of 5 of its statements assign a fixed value;
- it sets at least 3 fields and at least 70 % of the fields of the class. A field set by a routine it
  calls, by `inherited`, or through a property counts as set;
- the field left out has a value type (number, text, enumeration, set, date) and is changed outside the
  constructor and destructor;
- the routine does not name the field, not even in a comment: `// FOwnerId stays` is an answer;
- the index holds a call of the routine from outside construction. A new object has no old value.

Objects, interfaces and reference counts are never reported as left out.

## Why it is OFF

On four real projects it gave 21 findings. All 21 were right, but they were one pattern of one code
generator, so they count as one case, not as 20. The few findings on other code were mostly settings that
their author may keep on purpose. That is too little to turn it on for everybody.

## Reviewing a finding

`// dl:ok reset-misses-field -- <reason>` on the routine line, or name the field in a comment in the body.
