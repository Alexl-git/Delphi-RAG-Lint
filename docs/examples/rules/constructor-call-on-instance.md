---
rule: constructor-call-on-instance
units: System.Classes
also: used-before-assignment
---

# constructor-call-on-instance

No object is created here. The constructor runs on the variable, which holds nothing yet, and the program stops with an access violation.

## Wrong

```pascal
procedure PrintSorted(const AText: string);
var
  Lines: TStringList;
begin
  Lines.Create;
  try
    Lines.Text := AText;
    Lines.Sort;
    Writeln(Lines.Text);
  finally
    Lines.Free;
  end;
end;
```

## Right

```pascal
procedure PrintSorted(const AText: string);
var
  Lines: TStringList;
begin
  Lines := TStringList.Create;
  try
    Lines.Text := AText;
    Lines.Sort;
    Writeln(Lines.Text);
  finally
    Lines.Free;
  end;
end;
```
