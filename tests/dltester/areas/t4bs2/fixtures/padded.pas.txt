unit padded;

interface

implementation

uses
  System.Classes;

procedure PaddedFree;
var
  Obj: TStringList;
begin
  Obj := TStringList.Create;
  try
    Obj.Add('x');
  finally
    Obj  .Free;
  end;
end;

procedure TightFree;
var
  Obj: TStringList;
begin
  Obj := TStringList.Create;
  try
    Obj.Add('x');
  finally
    Obj.Free;
  end;
end;

procedure TrueLeak;
var
  Obj: TStringList;
begin
  Obj := TStringList.Create;
  Obj.Add('x');
end;

procedure WrongFree;
var
  A: TStringList;
  B: TStringList;
begin
  A := TStringList.Create;
  B := TStringList.Create;
  try
    A.Add('x');
    B.Add('y');
  finally
    B  .Free;
  end;
end;

end.
