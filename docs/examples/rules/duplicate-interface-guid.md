---
rule: duplicate-interface-guid
---

# duplicate-interface-guid

The interface was copied together with its GUID. Supports asks only for the number, so it finds the wrong interface and calls its methods. In the editor Ctrl+Shift+G writes a new one.

## Wrong

```pascal
type
  IReader = interface
    ['{C1F0A6D2-3B47-4E58-9A6C-7D8E9F0A1B01}']
    function ReadLine: string;
  end;

  IWriter = interface
    ['{C1F0A6D2-3B47-4E58-9A6C-7D8E9F0A1B01}']
    procedure WriteLine(const ALine: string);
  end;
```

## Right

```pascal
type
  IReader = interface
    ['{C1F0A6D2-3B47-4E58-9A6C-7D8E9F0A1B01}']
    function ReadLine: string;
  end;

  IWriter = interface
    ['{5E2B7C94-81DA-4F36-B0C5-2A3B4C5D6E02}']
    procedure WriteLine(const ALine: string);
  end;
```
