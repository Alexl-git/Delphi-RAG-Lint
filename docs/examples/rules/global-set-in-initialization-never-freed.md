---
rule: global-set-in-initialization-never-freed
scope: project
---

# global-set-in-initialization-never-freed

The object lives until the process ends and shows up in every leak report. Real leaks are then hard to find among the expected ones.

## Wrong

```pascal
unit NameCache;

interface

type
  TCache = class
  end;

var
  Cache: TCache;

implementation

initialization
  Cache := TCache.Create;
end.
```

## Right

```pascal
unit NameCache;

interface

type
  TCache = class
  end;

var
  Cache: TCache;

implementation

initialization
  Cache := TCache.Create;

finalization
  Cache.Free;
end.
```
