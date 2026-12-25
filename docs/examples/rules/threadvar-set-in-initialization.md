---
rule: threadvar-set-in-initialization
scope: project
---

# threadvar-set-in-initialization

The initialization section runs on the main thread only. Every other thread sees the variable still empty.

## Wrong

```pascal
unit Depths;

interface

function Current: Integer;

implementation

threadvar
  Depth: Integer;

function Current: Integer;
begin
  Result := Depth;
end;

initialization
  Depth := 10;

end.
```

## Right

```pascal
unit Depths;

interface

function Current: Integer;

implementation

threadvar
  Depth: Integer;

function Current: Integer;
begin
  if Depth = 0 then
    Depth := 10;
  Result := Depth;
end;

end.
```
