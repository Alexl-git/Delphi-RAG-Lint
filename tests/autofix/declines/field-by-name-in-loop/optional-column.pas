unit optional_column;
{ HOSTFIX-167: the loop probes the dataset with FindField, so a column may be
  absent (schema-dependent SELECT). Hoisting FieldByName above the loop would
  raise on a DB without the column -- the fixer must decline. }
interface
uses
  Data.DB;
implementation
procedure P(AQuery: TDataSet);
var
  Sum: Integer;
begin
  Sum := 0;
  while not AQuery.Eof do
  begin
    Sum := Sum + AQuery.FieldByName('amount').AsInteger;
    if AQuery.FindField('origin') <> nil then
      Sum := Sum + AQuery.FieldByName('origin').AsInteger;
    AQuery.Next;
  end;
  Writeln(Sum);
end;
end.