unit lfpt;
interface
implementation
uses Data.DB;
procedure P(DS: TDataSet);
var
  FText: TField;
  FDef: TFieldDef;
  FName: TStringField;
  FCount: Integer;
begin
  FText:= DS.Fields[0]; FDef:= nil; FName:= nil; FCount:= 0;
  if (FText = nil) and (FDef = nil) and (FName = nil) and (FCount = 0) then Exit;
end;
end.