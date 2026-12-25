---
rule: address-of-nested-routine
units: Winapi.Windows
---

# address-of-nested-routine

A nested routine gets a hidden extra parameter that Windows does not pass. It may work in a 32-bit test and then read a wrong address in the 64-bit program.

## Wrong

```pascal
procedure ListWindows;

  function PrintHandle(AWindow: HWND; AData: LPARAM): BOOL; stdcall;
  begin
    Writeln(AWindow);
    Result := True;
  end;

begin
  EnumWindows(@PrintHandle, 0);
end;
```

## Right

```pascal
function PrintHandle(AWindow: HWND; AData: LPARAM): BOOL; stdcall;
begin
  Writeln(AWindow);
  Result := True;
end;

procedure ListWindows;
begin
  EnumWindows(@PrintHandle, 0);
end;
```
