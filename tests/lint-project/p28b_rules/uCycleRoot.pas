unit uCycleRoot;

interface

type
  IAlpha = interface
    procedure Ping;
  end;

  IBeta = interface
    procedure Pong;
  end;

  THolderA = class(TInterfacedObject, IInterface)
  private
    FAny: IInterface;
  end;

  THolderB = class(TInterfacedObject, IInterface)
  private
    FAny: IInterface;
  end;

  TLeft = class(TInterfacedObject, IAlpha) // HIT
  private
    FOther: IBeta;
  public
    procedure Ping;
  end;

  TRight = class(TInterfacedObject, IBeta)
  private
    FOther: IAlpha;
  public
    procedure Pong;
    { 2.18: a ring nobody can close is none }
    property Other: IAlpha read FOther write FOther;
  end;

implementation

procedure TLeft.Ping;
begin
  FOther.Pong;
end;

procedure TRight.Pong;
begin
  FOther.Ping;
end;

end.
