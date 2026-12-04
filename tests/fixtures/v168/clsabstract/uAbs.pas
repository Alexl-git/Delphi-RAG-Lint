unit uAbs;

interface

type
  TAbs = class abstract(TObject)
  public
    procedure DoIt; virtual; abstract;
  end;
  TSeal = class sealed(TObject)
  public
    procedure DoIt;
  end;
  TPlain = class(TObject)
  end;

implementation

procedure TSeal.DoIt;
begin
end;

end.
