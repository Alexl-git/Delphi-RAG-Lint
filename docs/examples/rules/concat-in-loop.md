---
rule: concat-in-loop
units: System.SysUtils, System.Classes
---

# concat-in-loop

Every + may copy the whole text once more. With a hundred lines nobody notices, with a hundred thousand the program stands still.

## Wrong

```pascal
function JoinLines(ALines: TStrings): string;
var
  Line: string;
begin
  Result := '';
  for Line in ALines do
    Result := Result + Line + ';';
end;
```

## Right

```pascal
function JoinLines(ALines: TStrings): string;
var
  Line: string;
  Text: TStringBuilder;
begin
  Text := TStringBuilder.Create;
  try
    for Line in ALines do
      Text.Append(Line).Append(';');
    Result := Text.ToString;
  finally
    Text.Free;
  end;
end;
```

## Delphi 5

TStringBuilder came with Delphi 2009. In older versions add the parts to a TStringList and read its text.
