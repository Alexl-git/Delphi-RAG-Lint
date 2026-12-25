---
rule: missing-inherited-dtor
units: System.Classes
---

# missing-inherited-dtor

The base class never releases its own memory. Each destroyed object leaks it.

## Wrong

```pascal
type
  TNameList = class(TStringList)
  private
    FIndex: TStringList;
  public
    destructor Destroy; override;
  end;

destructor TNameList.Destroy;
begin
  FIndex.Free;
end;
```

## Right

```pascal
type
  TNameList = class(TStringList)
  private
    FIndex: TStringList;
  public
    destructor Destroy; override;
  end;

destructor TNameList.Destroy;
begin
  FIndex.Free;
  inherited;
end;
```
