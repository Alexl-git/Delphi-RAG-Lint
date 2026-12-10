unit lfpclean;
interface
implementation
uses Data.DB;
procedure P(DS: TDataSet);
var
  Text: TField;
  Count: Integer;
begin
  Text:= DS.Fields[0]; Count:= 0;
  if (Text = nil) and (Count = 0) then Exit;
end;
end.
