unit uMadByKind;

{ object-leak: created in one arm or another, handed over when there is one (PREC28-B). }

interface

uses
  System.Generics.Collections;

type
  TShape = class
    Size: Integer;
  end;

procedure AddShape(AList: TList<TShape>; AKind: Integer);
procedure ShowShape(AList: TList<TShape>; AKind: Integer);

implementation

procedure AddShape(AList: TList<TShape>; AKind: Integer);
var
  Shape: TShape;
begin
  Shape := nil;
  case AKind of
    1: Shape := TShape.Create;
    2: Shape := TShape.Create;
  end;
  if Shape <> nil then
    AList.Add(Shape);
end;

procedure ShowShape(AList: TList<TShape>; AKind: Integer);
var
  Shape: TShape;
begin
  Shape := nil;
  if AKind = 1 then
    Shape := TShape.Create; // HIT
  if Shape <> nil then
    Shape.Size := AKind;
end;

end.
