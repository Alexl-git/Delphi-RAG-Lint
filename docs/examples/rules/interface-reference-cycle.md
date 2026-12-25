---
rule: interface-reference-cycle
scope: project
---

# interface-reference-cycle

Parent and child hold each other. Neither reference count reaches zero, so both stay in memory.

## Wrong

```pascal
type
  IChild = interface;

  IParent = interface
    ['{9A1F3C22-4E7B-4D10-8B55-0C6E2A9D7F31}']
    procedure Add(const AChild: IChild);
  end;

  IChild = interface
    ['{6D0B8E47-1A2C-4F95-9E03-7B4C5D8A2E16}']
  end;

  TParent = class(TInterfacedObject, IParent)
  private
    FChild: IChild;
  public
    procedure Add(const AChild: IChild);
  end;

  TChild = class(TInterfacedObject, IChild)
  private
    FParent: IParent;
  public
    constructor Create(const AParent: IParent);
  end;

procedure TParent.Add(const AChild: IChild);
begin
  FChild := AChild;
end;

constructor TChild.Create(const AParent: IParent);
begin
  inherited Create;
  FParent := AParent;
end;
```

## Right

```pascal
type
  IChild = interface;

  IParent = interface
    ['{9A1F3C22-4E7B-4D10-8B55-0C6E2A9D7F31}']
    procedure Add(const AChild: IChild);
  end;

  IChild = interface
    ['{6D0B8E47-1A2C-4F95-9E03-7B4C5D8A2E16}']
  end;

  TParent = class(TInterfacedObject, IParent)
  private
    FChild: IChild;
  public
    procedure Add(const AChild: IChild);
  end;

  TChild = class(TInterfacedObject, IChild)
  private
    [weak]
    FParent: IParent;
  public
    constructor Create(const AParent: IParent);
  end;

procedure TParent.Add(const AChild: IChild);
begin
  FChild := AChild;
end;

constructor TChild.Create(const AParent: IParent);
begin
  inherited Create;
  FParent := AParent;
end;
```
