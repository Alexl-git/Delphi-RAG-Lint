---
rule: reraise-loses-stack
units: System.SysUtils
---

# reraise-loses-stack

'raise E' raises the object again as a new exception: the address now points at the handler, not at the line that failed.

## Wrong

```pascal
procedure RunStep(AStep: TProc);
begin
  try
    AStep();
  except
    on E: EAbort do
      raise E;
    on E: Exception do
      Writeln(E.Message);
  end;
end;
```

## Right

```pascal
procedure RunStep(AStep: TProc);
begin
  try
    AStep();
  except
    on EAbort do
      raise;
    on E: Exception do
      Writeln(E.Message);
  end;
end;
```
