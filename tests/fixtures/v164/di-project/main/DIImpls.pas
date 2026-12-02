unit DIImpls;

{ Fixture v164 D1: the implementing classes. TNoBeta and TNoBetaDerived do NOT
  implement IBeta; TOnLibBase descends a class this index does not hold. }

interface

uses
  DIIntf;

type
  TAlphaImpl = class(TInterfacedObject, IAlpha)
    procedure DoAlpha;
  end;

  TBetaImpl = class(TInterfacedObject, IBeta)
    procedure DoBeta;
  end;

  TBetaBase = class(TInterfacedObject, IBeta)
    procedure DoBeta;
  end;

  TBetaDerived = class(TBetaBase)
  end;

  TChildBeta = class(TInterfacedObject, IChildOfBeta)
    procedure DoBeta;
    procedure DoChild;
  end;

  TAlphaBase = class(TInterfacedObject, IAlpha)
    procedure DoAlpha;
  end;

  TNoBeta = class(TInterfacedObject, IAlpha)
    procedure DoAlpha;
  end;

  TNoBetaDerived = class(TAlphaBase)
  end;

  TOnLibBase = class(TLibraryServiceBase)
  end;

  TGenImpl = class(TInterfacedObject, IGen<TAlphaThing>)
  end;

  TSelfImpl = class(TInterfacedObject, ISelfSvc)
  end;

  TGammaImpl = class(TInterfacedObject, IGamma)
  end;

  TDupImpl = class(TInterfacedObject, IDup1, IDup2)
  end;

  TNamedImpl = class(TInterfacedObject, INamedSvc)
  end;

implementation

procedure TAlphaImpl.DoAlpha;
begin
end;

procedure TBetaImpl.DoBeta;
begin
end;

procedure TBetaBase.DoBeta;
begin
end;

procedure TChildBeta.DoBeta;
begin
end;

procedure TChildBeta.DoChild;
begin
end;

procedure TAlphaBase.DoAlpha;
begin
end;

procedure TNoBeta.DoAlpha;
begin
end;

end.
