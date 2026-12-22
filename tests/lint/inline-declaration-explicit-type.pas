unit inline_declaration_explicit_type;

{ inline-declaration-explicit-type (1.67 RC-P, PRO-GAPS P3.2, policy rule): an inline var, a for-loop
  var and an inline const without a written type. A constructor call that names the type on the
  same line is exempt. Lines marked FIRE must report; every other inline declaration stays silent. }

interface

implementation

uses
  System.Classes,
  System.Generics.Collections;

function Foo(X: Integer): Integer;
begin
  Result := X;
end;

procedure P(L: TStringList);
begin
  var W := 5;                                 // FIRE
  var V: Integer := 6;
  const C = 7;                                // FIRE
  const D: Integer = 8;
  for var I := 0 to 3 do W := I;              // FIRE
  for var J: Integer := 0 to 3 do W := J;
  for var S in L do W := Length(S);           // FIRE
  for var T: string in L do W := Length(T);
  var R := L.Count;                           // FIRE
  var Q := TStringList.Create;
  var G := TList<Integer>.Create;
  var M := TComponent.Create(nil);
  var N: TStringList := TStringList.Create;
  var K := TStringList(M);
  var Z := Default(TPoint);
  var A := M as TStringList;
  var F: IUnknown := TInterfacedObject.Create;
  var U := Foo(R);                            // FIRE
  try
    W := W + V + C + D + R + G.Count + M.Tag + N.Count;
  finally
    N.Free;
    M.Free;
    G.Free;
    Q.Free;
  end;
end;

end.