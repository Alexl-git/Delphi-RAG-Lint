unit basic;

interface

implementation

uses
  System.Classes;

procedure Bad;
var
  SL: TStringList;
  Q, R: TStringList;
begin
  SL := TStringList.Create;
  Q := TStringList.Create(True);
  R := TStringList.Create(True);
end;

end.
