---
rule: raise-in-finally
units: System.SysUtils
---

# raise-in-finally

The finally block also runs while another exception is on its way. The new one replaces it and the real cause is gone.

## Wrong

```pascal
procedure Work(var ADone: Boolean);
begin
  try
    Writeln('work');
  finally
    if not ADone then
      raise EInvalidOpException.Create('Not done');
  end;
end;
```

## Right

```pascal
procedure Work(var ADone: Boolean);
begin
  Writeln('work');
  if not ADone then
    raise EInvalidOpException.Create('Not done');
end;
```
