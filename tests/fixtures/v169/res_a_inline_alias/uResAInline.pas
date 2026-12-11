unit uResAInline;

{ v169 EXT169-RES-A fixture (L-OPAQUE (a) / FACTS-REF-3): an inline var initialised from a lone VALUE
  identifier -- a parameter, a local, a field -- has that value's declared type, so `R.DoIt` binds the one
  class's method although two classes declare DoIt. Markers name the call lines. }

interface

type
  TResA = class
  public
    procedure DoIt;
  end;

  TResB = class
  public
    procedure DoIt;
  end;

  TResHost = class
  private
    FObj: TResA;
  public
    procedure FromParam(AObj: TResA);
    procedure FromLocal;
    procedure FromField;
    procedure Typed(AObj: TResB);
  end;

implementation

procedure TResA.DoIt;
begin
end;

procedure TResB.DoIt;
begin
end;

procedure TResHost.FromParam(AObj: TResA);
begin
  var R := AObj;
  R.DoIt; { ra-param }
end;

procedure TResHost.FromLocal;
var
  L: TResB;
begin
  L := TResB.Create;
  var R := L;
  R.DoIt; { ra-local }
end;

procedure TResHost.FromField;
begin
  var R := FObj;
  R.DoIt; { ra-field }
end;

procedure TResHost.Typed(AObj: TResB);
begin
  var R: TResB := AObj;
  R.DoIt; { ra-typed }
end;

end.