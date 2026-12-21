unit Ei2Other;

interface

type
  /// <summary>A triangle, in a unit of its own.</summary>
  TTriangle = class(TInterfacedObject)
  public
    function Area: Double;
    function Name: string;
    function Corners: Integer;
  end;

implementation

function TTriangle.Area: Double;
begin
  Result:= 6;
end;

function TTriangle.Name: string;
begin
  Result:= 'triangle';
end;

function TTriangle.Corners: Integer;
begin
  Result:= 3;
end;

end.
