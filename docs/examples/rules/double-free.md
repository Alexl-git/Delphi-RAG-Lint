---
rule: double-free
units: System.SysUtils, System.Classes
---

# double-free

Exit does not skip a finally block. The list is freed before Exit and a second time by the finally block. That may crash at once, or damage another object and crash much later in code that is correct.

## Wrong

```pascal
procedure PrintLines(ASource: TFunc<TStringList>);
var
  Lines: TStringList;
begin
  Lines := ASource();
  try
    if Lines.Count = 0 then
    begin
      Lines.Free;
      Exit;
    end;
    Writeln(Lines.Text);
  finally
    Lines.Free;
  end;
end;
```

## Right

```pascal
procedure PrintLines(ASource: TFunc<TStringList>);
var
  Lines: TStringList;
begin
  Lines := ASource();
  try
    if Lines.Count = 0 then
      Exit;
    Writeln(Lines.Text);
  finally
    Lines.Free;
  end;
end;
```
