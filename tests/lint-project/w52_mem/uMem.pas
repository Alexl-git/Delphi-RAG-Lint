unit uMem;

interface

uses
  Winapi.Windows, System.Classes;

type
  TItem = record
    Code: Integer;
    Text: string;
  end;
  PItem = ^TItem;
  TForm1 = class
    FList: TList;
    FCursor: HCURSOR;
    FCursors: array[0..3] of HCURSOR;
    FText: string;
    function NewItem: PItem;
    function NewItemQualified: PItem;
    function NewItemFilled: PItem;
    function NewItemPattern: PItem;
    function OldItem(AIndex: Integer): PItem;
    function ItemOf(ACode: Integer): TItem;
    procedure KeepCursors;
    procedure ShowCursorOnce;
    procedure ReadText;
  end;

implementation

function TForm1.NewItem: PItem;
begin
  New(Result);
  FList.Add(Result);
  FillChar(Result^, SizeOf(Result^), 0); // OK managed-type-raw-memory
end;

function TForm1.NewItemQualified: PItem;
begin
  System.New(Result);
  FillChar(Result^, SizeOf(TItem), 0); // OK managed-type-raw-memory
end;

function TForm1.NewItemFilled: PItem;
begin
  New(Result);
  Result.Text:= FText + 'x';
  FillChar(Result^, SizeOf(Result^), 0); // HIT managed-type-raw-memory
end;

function TForm1.NewItemPattern: PItem;
begin
  New(Result);
  FList.Add(Result);
  FillChar(Result^, SizeOf(Result^), 255); // HIT managed-type-raw-memory
end;

function TForm1.OldItem(AIndex: Integer): PItem;
begin
  Result:= FList[AIndex];
  FList.Add(Result);
  FillChar(Result^, SizeOf(Result^), 0); // HIT managed-type-raw-memory
end;

function TForm1.ItemOf(ACode: Integer): TItem;
begin
  FillChar(Result, SizeOf(Result), 0); // HIT managed-type-raw-memory
  Result.Code:= ACode;
end;

procedure TForm1.KeepCursors;
var
  Lib: HMODULE;
begin
  Lib:= LoadLibrary('ole32.dll'); // OK handle-leak
  if Lib <> 0 then
    FCursors[1]:= LoadCursor(Lib, PChar(1));
end;

procedure TForm1.ShowCursorOnce;
var
  Lib: HMODULE;
  Cur: HCURSOR;
begin
  Lib:= LoadLibrary('ole32.dll'); // HIT handle-leak
  Cur:= LoadCursor(Lib, PChar(1));
  SetCursor(Cur);
end;

procedure TForm1.ReadText;
var
  Lib: HMODULE;
  Buf: array[0..99] of Char;
begin
  Lib:= LoadLibrary('ole32.dll'); // HIT handle-leak
  FCursor:= LoadString(Lib, 1, Buf, 99);
end;

end.