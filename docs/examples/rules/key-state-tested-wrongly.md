---
rule: key-state-tested-wrongly
units: Winapi.Windows
---

# key-state-tested-wrongly

The sign of the result says that the key is down. The lowest bit says something else: whether the key was pressed an odd number of times. After one press and release of Shift, `GetKeyState(VK_SHIFT)` is 1, and `<> 0` still reports it as held. Off by default: 5 findings in 23 code bases, all of them right, too few for a figure.

## Wrong

```pascal
function IsShiftDown: Boolean;
begin
  Result := GetKeyState(VK_SHIFT) <> 0;
end;
```

## Right

```pascal
function IsShiftDown: Boolean;
begin
  Result := GetKeyState(VK_SHIFT) < 0;
end;
```
