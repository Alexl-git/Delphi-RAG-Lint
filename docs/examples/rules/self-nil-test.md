---
rule: self-nil-test
---

# self-nil-test

A virtual method is found through the object, so calling it on nil crashes before the first line. The test gives a safety that does not exist.

## Wrong

```pascal
type
  TNode = class
  public
    function Describe: string; virtual;
  end;

function TNode.Describe: string;
begin
  if Self = nil then
    Exit('(none)');
  Result := ClassName;
end;
```

## Right

```pascal
type
  TNode = class
  public
    function Describe: string; virtual;
  end;

function TNode.Describe: string;
begin
  Result := ClassName;
end;
```

## Delphi 5

`Exit(Value)` came with Delphi 2009; in Delphi 5 assign Result and call Exit.
