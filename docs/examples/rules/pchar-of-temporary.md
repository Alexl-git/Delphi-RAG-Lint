---
rule: pchar-of-temporary
units: System.SysUtils
---

# pchar-of-temporary

The temporary string is freed right after the statement. The stored pointer then points to memory that may hold anything.

## Wrong

```pascal
type
  TEntry = record
    Caption: PChar;
  end;

procedure SetCaption(var AEntry: TEntry; ANumber: Integer);
begin
  AEntry.Caption := PChar('Item ' + IntToStr(ANumber));
end;
```

## Right

```pascal
type
  TEntry = record
    Caption: string;
  end;

procedure SetCaption(var AEntry: TEntry; ANumber: Integer);
begin
  AEntry.Caption := 'Item ' + IntToStr(ANumber);
end;
```
