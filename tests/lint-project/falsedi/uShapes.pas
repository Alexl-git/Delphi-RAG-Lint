unit uShapes;

interface

type
  IShape = interface
    ['{3F1E0B0A-6C1B-4B1E-9E6E-2C7E0C6B1B01}']
    function Area: Double;
  end;

  IColor = interface
    ['{3F1E0B0A-6C1B-4B1E-9E6E-2C7E0C6B1B02}']
    function Rgb: Integer;
  end;

  TRound = class(TInterfacedObject, IShape)
  public
    function Area: Double;
  end;

  TSquare = class(TInterfacedObject, IShape)
  public
    function Area: Double;
  end;

  TRed = class(TInterfacedObject, IColor)
  public
    function Rgb: Integer;
  end;

implementation

function TRound.Area: Double;
begin
  Result:= 3.1;
end;

function TSquare.Area: Double;
begin
  Result:= 4;
end;

function TRed.Rgb: Integer;
begin
  Result:= $FF;
end;

end.