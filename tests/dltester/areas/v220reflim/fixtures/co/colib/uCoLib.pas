unit uCoLib;

interface

type
  ICoThing = interface
    ['{5A0C8E21-7B3D-4F62-9E14-2C6A1D8B3F70}']
    procedure Ping;
  end;

  TCoBase = class(TInterfacedObject)
  public
    procedure Grow(N: Integer);
  end;

implementation

procedure TCoBase.Grow(N: Integer);
begin
end;

end.