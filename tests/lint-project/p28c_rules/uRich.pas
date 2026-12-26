unit uRich;

interface

type
  TCookie = class
  public
    constructor Create(pOwner: TObject);
  end;

procedure Stream(pOwner: TObject);

implementation

constructor TCookie.Create(pOwner: TObject);
begin
  inherited Create;
end;

procedure Stream(pOwner: TObject);
var
  Cookie: TCookie;
begin
  Cookie := TCookie.Create(pOwner);
  try
    Writeln(Cookie.ClassName);
  finally
    Cookie.Free;
  end;
end;

end.
