unit uDef;

interface

type
  TDef = class
  public
    procedure EnsureLoaded;
    function GetTable(const AName: string): Integer;
  end;

  TPingA = class
  public
    procedure Ping;
  end;

var
  GDef: TDef;
  GAmb: TPingA;

implementation

procedure TDef.EnsureLoaded;
begin
end;

function TDef.GetTable(const AName: string): Integer;
begin
  Result := 0;
end;

procedure TPingA.Ping;
begin
end;

end.
