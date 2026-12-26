---
rule: duplicate-exception-handler
units: System.SysUtils, System.Classes
wrong-no-compile: newer compilers refuse two handlers for one class
---

# duplicate-exception-handler

Only the first handler for a class ever runs. The second one looks like a plan for this error, but the user never sees its message.

## Wrong

```pascal
procedure LoadNames(ANames: TStrings; const AFileName: string);
begin
  try
    ANames.LoadFromFile(AFileName, TEncoding.UTF8);
  except
    on EFOpenError do
      Writeln('The file cannot be opened');
    on EReadError do
      Writeln('The file cannot be read');
    on EFOpenError do
      Writeln('Is the file open in another program?');
  end;
end;
```

## Right

```pascal
procedure LoadNames(ANames: TStrings; const AFileName: string);
begin
  try
    ANames.LoadFromFile(AFileName, TEncoding.UTF8);
  except
    on EFOpenError do
      Writeln('The file cannot be opened. Is it open in another program?');
    on EReadError do
      Writeln('The file cannot be read');
  end;
end;
```

## Delphi 5

TEncoding came with Delphi 2009. In older versions leave that parameter out; the file has the code page of Windows.
