---
rule: control-flow-in-finally
units: System.Classes
also: halt-in-library
---

# control-flow-in-finally

Halt in a finally block ends the program at once. An exception that is on its way is never shown, and the outer finally blocks do not run. The compiler refuses Exit, Break and Continue there for the same reason.

## Wrong

```pascal
procedure WriteAll(ANames, ATarget: TStrings);
begin
  try
    ATarget.AddStrings(ANames);
  finally
    if ATarget.Count = 0 then
      Halt(1);
  end;
end;
```

## Right

```pascal
procedure WriteAll(ANames, ATarget: TStrings);
begin
  ATarget.AddStrings(ANames);
  if ATarget.Count = 0 then
    raise EListError.Create('No names to write');
end;
```
