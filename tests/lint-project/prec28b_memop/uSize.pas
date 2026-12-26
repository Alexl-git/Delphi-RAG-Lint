unit uSize;

interface

type
  sqlite3_int64 = Int64;
  IDXDesc = packed record
    Fields: Integer;
  end;
  PKeys = ^TKeys;
  TKeys = record
    Count: Integer;
  end;

procedure Clear(var pDesc: IDXDesc);
procedure ClearText;
function NewKeys: sqlite3_int64;
function LostKeys: sqlite3_int64;

implementation

procedure Clear(var pDesc: IDXDesc);
begin
  FillChar(pDesc, SizeOf(pDesc), 0);
end;

procedure ClearText;
var
  Text: string;
  Intf: IInterface;
begin
  FillChar(Text, SizeOf(Text), 0); // HIT
  FillChar(Intf, SizeOf(Intf), 0); // HIT
end;

function NewKeys: sqlite3_int64;
var
  Keys: PKeys;
begin
  New(Keys);
  Keys^.Count:= 1;
  Result:= sqlite3_int64(Keys);
end;

function LostKeys: sqlite3_int64;
var
  Keys: PKeys;
begin
  New(Keys);
  Keys^.Count:= 1;
  Result:= Keys^.Count;
end;

end.