unit uIndex;

interface

uses
  System.Classes;

procedure Drop(pList: TStringList; const pName: string);

implementation

procedure Drop(pList: TStringList; const pName: string);
begin
  if pList.IndexOf(pName) >= 0 then
    pList.Delete(pList.IndexOf(pName));
  pList.Delete(pList.IndexOf(pName)); // HIT
end;

procedure DropLate(pList: TStringList; const pName: string);
begin
  if pList.IndexOf(pName) < 0 then
    Exit;
  pList.Delete(pList.IndexOf(pName));
end;

end.
