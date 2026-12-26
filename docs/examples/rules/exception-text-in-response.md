---
rule: exception-text-in-response
units: System.SysUtils, Web.HTTPApp
---

# exception-text-in-response

The message tells a stranger the names of your tables, files and servers. He needs only to know that it went wrong; the details belong into your log.

## Wrong

```pascal
procedure Answer(AResponse: TWebResponse; const AWork: TProc);
begin
  try
    AWork;
  except
    on E: Exception do
      AResponse.Content := E.Message;
  end;
end;
```

## Right

```pascal
procedure Answer(AResponse: TWebResponse; const AWork: TProc);
begin
  try
    AWork;
  except
    on E: Exception do
    begin
      Writeln(ErrOutput, E.Message);
      AResponse.StatusCode := 500;
      AResponse.Content := 'The request failed. Please try again later.';
    end;
  end;
end;
```

## Delphi 5

Anonymous methods came with Delphi 2009. In older versions pass a method: `type TWork = procedure of object`.
