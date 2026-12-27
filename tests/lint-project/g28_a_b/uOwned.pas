unit uOwned;

interface

uses System.Generics.Collections;
procedure ExceptFree;
procedure LoopArm;
implementation
procedure Work; begin end;
procedure ExceptFree;
var L: TObjectList<TObject>; Obj: TObject;
begin
  L := TObjectList<TObject>.Create(True);
  try
    Obj := TObject.Create;
    try
      L.Add(Obj);
      Work;
    except
      Obj.Free; // HIT free-of-owned-item
      raise;
    end;
  finally
    L.Free;
  end;
end;
procedure LoopArm;
var L: TObjectList<TObject>; Obj: TObject; I: Integer;
begin
  L := TObjectList<TObject>.Create(True);
  try
    Obj := TObject.Create;
    for I := 0 to 1 do
      if I = 0 then
        L.Add(Obj)
      else
        Obj.Free; // HIT free-of-owned-item
  finally
    L.Free;
  end;
end;

end.
