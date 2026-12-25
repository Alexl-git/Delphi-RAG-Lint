---
rule: taint-deserialization
units: Web.HTTPApp, System.Classes, System.SysUtils
scope: project
---

# taint-deserialization

The text is a form description. Whoever reads the result creates the components that the other side named, with the properties it chose.

## Wrong

```pascal
procedure ConvertLayout(ARequest: TWebRequest; ALayout: TStream);
begin
  var Text: TStringStream := TStringStream.Create(ARequest.Content);
  try
    ObjectTextToBinary(Text, ALayout);
  finally
    Text.Free;
  end;
end;
```

## Right

```pascal
function LoadLayout(ARequest: TWebRequest): Integer;
begin
  Result := StrToIntDef(ARequest.ContentFields.Values['width'], 0);
end;
```
