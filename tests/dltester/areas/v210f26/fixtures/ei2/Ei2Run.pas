unit Ei2Run;

interface

procedure RunAll;

implementation

uses
  Ei2Shapes, Ei2Other;

procedure RunAll;
begin
  var C:= TCircle.Make;
  C.Size:= 2;
  Writeln(C.Name, ' ', C.Size, ' ', Ord(C.Kind), ' ', C.Origin.X, ' ', Round(C.Area), ' ', C.Radius);
  C.Scale(1.5);
  C.Free;
  var S:= TSquare.Make;
  S.Size:= 4;
  S.Scale(2);
  Writeln(S.Name, ' ', S.Size, ' ', Ord(S.Kind), ' ', S.Origin.Y, ' ', Round(S.Area));
  S.Free;
  var T:= TTriangle.Create;
  Writeln(T.Name, ' ', T.Corners, ' ', Round(T.Area));
  T.Free;
end;

end.
