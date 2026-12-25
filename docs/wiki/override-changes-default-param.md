# override-changes-default-param

A **project-wide** lint rule: an override, or the method that implements an interface method, declares
another default value for a parameter. Delphi takes the default from the type of the *variable*, not from
the object, so the same call passes different values. **OFF** by default, category `project-wide`, severity
`warning`, no autofix.

```pascal
TBase  = class  procedure Save(AForce: Boolean = False); virtual;  end;
TChild = class(TBase)  procedure Save(AForce: Boolean = True); override;  end;   // reported

Base.Save;     // False, also when Base holds a TChild
Child.Save;    // True
```

## Running it

```
drag-lint lint-all --db <project.sqlite> --rule override-changes-default-param     (only this rule)
drag-lint lint-all --db <project.sqlite> --enable override-changes-default-param   (with the default rules)
```

It needs a project index; `lint <file>` without an index says that the project rules did not run. The
platform library index adds the base methods of the RTL and VCL. Without it, only bases inside the project
are compared.

## What it compares

The **values**, not the text: `False` and a constant that is `False`, `0` and `$0`, or `1 + 1` and `2` are
equal. A value the rule cannot work out is not reported. It compares with the nearest overridden method,
across units, and with the interface methods the class itself implements. A default that only one of the
two sides declares is not reported.

## Why it is OFF

Four real projects and 17 other code bases gave no finding. The RTL, VCL and component sources of one
machine gave 11, and all 11 were right. The bar for ON is 20 findings read, 18 of them right, and there
were not that many.

## Reviewing a finding

`// dl:ok override-changes-default-param -- <reason>` on the declaration line.
