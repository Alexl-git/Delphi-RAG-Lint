unit User;
interface
uses
  Plain;
procedure Leaks(AHost: TObject);
implementation
procedure Leaks(AHost: TObject);
var
  T: TThing;
begin
  T:= TThing.Create(AHost);
  T.Work;
end;
end.
