---
rule: writable-executable-memory
units: Winapi.Windows
---

# writable-executable-memory

Memory that can be written and executed lets an overflow place its own code and run it.

## Wrong

```pascal
function Allocate(ASize: NativeUInt): Pointer;
begin
  Result := VirtualAlloc(nil, ASize, MEM_COMMIT, PAGE_EXECUTE_READWRITE);
end;
```

## Right

```pascal
function Allocate(ASize: NativeUInt): Pointer;
begin
  Result := VirtualAlloc(nil, ASize, MEM_COMMIT, PAGE_READWRITE);
end;
```
