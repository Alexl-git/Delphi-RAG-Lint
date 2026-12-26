---
rule: screen-cursor-not-restored
units: Vcl.Forms, Vcl.Controls, System.SysUtils
also: begin-end-pair-not-in-finally
---

# screen-cursor-not-restored

An exception or Exit leaves the hourglass on, and the program looks busy although it is not.

## Wrong

```pascal
procedure Recalculate(AWork: TProc);
begin
  Screen.Cursor := crHourGlass;
  AWork();
  Screen.Cursor := crDefault;
end;
```

## Right

```pascal
procedure Recalculate(AWork: TProc);
begin
  Screen.Cursor := crHourGlass;
  try
    AWork();
  finally
    Screen.Cursor := crDefault;
  end;
end;
```

## Delphi 5

Anonymous methods came with Delphi 2009. In older versions pass a method: `type TWork = procedure of object`.
