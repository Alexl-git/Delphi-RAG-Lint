unit uSpecNeg;

{ Q2RULES negative fixture: no speculative abstraction.
  * IShared has TWO implementors; TTwoBase has TWO descendants.
  * IUnused has no implementor at all (an unused interface is another rule's business).
  * TPlain has no descendant. }

interface

type
  IShared = interface
    ['{6B1F8D52-3C0A-4E7B-9A21-5D4C8E7F1A02}']
    procedure Go;
  end;

  TSharedOne = class(TInterfacedObject, IShared)
    procedure Go;
  end;

  TSharedTwo = class(TInterfacedObject, IShared)
    procedure Go;
  end;

  IUnused = interface
    ['{6B1F8D52-3C0A-4E7B-9A21-5D4C8E7F1A03}']
    procedure Stop;
  end;

  TTwoBase = class
    procedure Run; virtual;
  end;

  TTwoHeirA = class(TTwoBase)
    procedure Run; override;
  end;

  TTwoHeirB = class(TTwoBase)
    procedure Run; override;
  end;

  TPlain = class
    procedure Run;
  end;

implementation

var
  GSink: Integer;

procedure TSharedOne.Go;
begin
  GSink:= 1;
end;

procedure TSharedTwo.Go;
begin
  GSink:= 2;
end;

procedure TTwoBase.Run;
begin
  GSink:= 3;
end;

procedure TTwoHeirA.Run;
begin
  GSink:= 4;
end;

procedure TTwoHeirB.Run;
begin
  GSink:= 5;
end;

procedure TPlain.Run;
begin
  GSink:= 6;
end;

end.
