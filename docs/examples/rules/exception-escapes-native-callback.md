---
rule: exception-escapes-native-callback
scope: project
---

# exception-escapes-native-callback

Windows calls CountOne. A Delphi exception that leaves it runs through code of Windows that knows nothing about it: the loop inside EnumWindows is torn, and on Win64 the program can end without a message. Return a value that stops the loop instead.

## Wrong

```pascal
unit WindowCount;

interface

function CountWindows(ALimit: Integer): Integer;

implementation

uses
  Winapi.Windows, System.SysUtils;

var
  Found: Integer;

function CountOne(AWindow: HWND; ALimit: LPARAM): BOOL; stdcall;
begin
  Inc(Found);
  if Found > ALimit then
    raise ERangeError.Create('Too many windows');
  Result := True;
end;

function CountWindows(ALimit: Integer): Integer;
begin
  Found := 0;
  EnumWindows(@CountOne, ALimit);
  Result := Found;
end;

end.
```

## Right

```pascal
unit WindowCount;

interface

function CountWindows(ALimit: Integer): Integer;

implementation

uses
  Winapi.Windows, System.SysUtils;

var
  Found: Integer;

function CountOne(AWindow: HWND; ALimit: LPARAM): BOOL; stdcall;
begin
  Inc(Found);
  Result := Found <= ALimit;
end;

function CountWindows(ALimit: Integer): Integer;
begin
  Found := 0;
  EnumWindows(@CountOne, ALimit);
  Result := Found;
end;

end.
```
