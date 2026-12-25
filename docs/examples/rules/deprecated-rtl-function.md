---
rule: deprecated-rtl-function
units: System.Classes
---

# deprecated-rtl-function

Resume was made for debuggers and can start a thread twice or not at all. The compiler warns, and one day the method is gone.

## Wrong

```pascal
procedure StartWorker(AWorker: TThread);
begin
  AWorker.Resume;
end;
```

## Right

```pascal
procedure StartWorker(AWorker: TThread);
begin
  AWorker.Start;
end;
```

## Delphi 5

Start came with Delphi 2010. In older versions Resume is correct for a thread that was created suspended.
