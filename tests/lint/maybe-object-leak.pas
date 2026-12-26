unit maybeobjectleak;
interface
uses System.Classes;
procedure Keep(AList: TStringList);
implementation
procedure Keep(AList: TStringList);
begin
end;
procedure Sometimes(AFree: Boolean);
var List: TStringList;
begin
  List := TStringList.Create;
  List.Add('a');
  if AFree then List.Free;
end;
procedure Always;
var List: TStringList;
begin
  List := TStringList.Create;
  try
    List.Add('a');
  finally
    List.Free;
  end;
end;
end.