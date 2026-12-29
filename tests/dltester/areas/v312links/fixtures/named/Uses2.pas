unit Uses2;
interface
uses Alias, Plain, Help;
procedure Go2;
implementation
procedure Go2;
var
  L: TBox;
begin
  TBox.Make(1);
  L.Show('seen');
end;
end.
