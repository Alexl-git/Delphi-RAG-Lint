---
rule: self-as-interface-in-constructor
units: System.Classes
---

# self-as-interface-in-constructor

In AfterConstruction, after inherited, a TInterfacedObject has no reference yet. Handing out Self as an interface and letting it go frees the object before the caller ever sees it.

## Wrong

```pascal
type
  TWatcher = class(TInterfacedObject, IInterface)
  private
    FListeners: IInterfaceList;
  public
    procedure AfterConstruction; override;
  end;

procedure TWatcher.AfterConstruction;
var
  Me: IInterface;
begin
  inherited;
  Me := Self as IInterface;
  if FListeners <> nil then
    FListeners.Add(Me);
end;
```

## Right

```pascal
type
  TWatcher = class(TInterfacedObject, IInterface)
  private
    FListeners: IInterfaceList;
  public
    procedure Register;
  end;

procedure TWatcher.Register;
var
  Me: IInterface;
begin
  Me := Self as IInterface;
  if FListeners <> nil then
    FListeners.Add(Me);
end;
```
