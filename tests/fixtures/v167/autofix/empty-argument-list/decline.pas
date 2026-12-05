unit RcfUnit;

interface

uses
  System.Classes;

procedure RunAll;

implementation

procedure DoWork;
begin
end;

procedure RunAll;
var
  L: TStringList;
begin
  L := TStringList.Create;
  try
    DoWork();
    L.Clear();
  finally
    L.Free;
  end;
end;

end.