---
rule: nested-try-except
units: System.SysUtils
---

# nested-try-except

Two levels of handlers make it hard to see which one catches what. A routine of its own gives the inner case a name.

## Wrong

```pascal
function ReadNumber(const AText, AFallback: string): Integer;
begin
  try
    Result := StrToInt(AText);
  except
    on EConvertError do
      try
        Result := StrToInt(AFallback);
      except
        on EConvertError do
          Result := 0;
      end;
  end;
end;
```

## Right

```pascal
function ReadNumber(const AText, AFallback: string): Integer;
begin
  if not TryStrToInt(AText, Result) then
    Result := StrToIntDef(AFallback, 0);
end;
```

## Delphi 5

The TryStrTo functions came with Delphi 6. In Delphi 5 use StrToIntDef with a value that cannot occur, or Val, which returns an error position.
