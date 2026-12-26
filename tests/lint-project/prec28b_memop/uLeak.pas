unit uLeak;

interface

uses
  System.Classes;

type
  sqlite3_int64 = Int64;
  IDXDesc = packed record
    Fields: Integer;
  end;
  PKeys = ^TKeys;
  TKeys = record
    Count: Integer;
  end;

  TKeyList = class(TList)
  public
    procedure AddKeys(ACount: Integer);
    procedure LoseKeys(ACount: Integer);
  end;
  TBox = record
    Data: Pointer;
  end;

function Wrap(AData: Pointer): TBox;
function CountOf(AData: Pointer): Integer;
function BoxedKeys: TBox;
function CountedKeys: Integer;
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
  FillChar(Text, SizeOf(Text), 0);
  FillChar(Intf, SizeOf(Intf), 0);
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
  New(Keys); // HIT
  Keys^.Count:= 1;
  Result:= Keys^.Count;
end;

procedure TKeyList.AddKeys(ACount: Integer);
var
  Keys: PKeys;
begin
  New(Keys);
  with Keys^ do
    Count:= ACount;
  inherited Add(Keys);
end;

procedure TKeyList.LoseKeys(ACount: Integer);
var
  Keys: PKeys;
begin
  New(Keys); // HIT
  Keys^.Count:= ACount;
  inherited IndexOf(Keys);
end;

function Wrap(AData: Pointer): TBox;
begin
  Result.Data:= AData;
end;

function CountOf(AData: Pointer): Integer;
begin
  Result:= PKeys(AData)^.Count;
end;

function BoxedKeys: TBox;
var
  Keys: PKeys;
begin
  New(Keys);
  Keys^.Count:= 1;
  Result:= Wrap(Keys);
end;

function CountedKeys: Integer;
var
  Keys: PKeys;
begin
  New(Keys); // HIT
  Keys^.Count:= 1;
  Result:= CountOf(Keys);
end;

end.