unit DRagLint.Report.FormItems;

{ drag-lint 2.20, translation helper, lane TRANS320: the texts of a tree view and of a list view. A form stores them in binary, in one property:
  Items.NodeData and Items.ItemData, in programs before Delphi 2009 Items.Data. The layouts are those of Vcl.ComCtrls, all versions. }

interface

uses
  System.SysUtils;

/// <summary>The bytes of a value in braces.</summary>
/// <param name="pLines">The lines of the text form.</param>
/// <param name="pLine">The line of the property, from 1.</param>
/// <returns>nil when the value is empty or no hexadecimal text.</returns>
/// <remarks>Pure.</remarks>
function BinaryValue(const pLines: TArray<string>; pLine: Integer): TBytes;

/// <summary>Is this a property with the items of a tree view or list view?</summary>
/// <param name="pProp">The property as the form writes it.</param>
/// <returns>True for Items.NodeData, Items.ItemData and Items.Data.</returns>
/// <remarks>Pure.</remarks>
function HoldsItems(const pProp: string): Boolean;

/// <summary>The texts of the items, as the form shows them from top to bottom.</summary>
/// <param name="pProp">A property HoldsItems knows.</param>
/// <param name="pData">Its value.</param>
/// <param name="pPage">The code page of the short strings in Items.Data; not freed here. The other two hold UTF-16.</param>
/// <param name="pTexts">The texts; of a list view each caption with the texts of its further columns behind it. Empty ones too.</param>
/// <returns>False for a layout that is not known, or a value that breaks off.</returns>
/// <remarks>Pure.</remarks>
function ReadItemTexts(const pProp: string; const pData: TBytes; pPage: TEncoding; out pTexts: TArray<string>): Boolean;

implementation

uses
  System.Classes,
  System.Generics.Collections,
  System.StrUtils;

const
  NODE_DATA = 'Items.NodeData';
  ITEM_DATA = 'Items.ItemData';
  OLD_DATA = 'Items.Data'; { both controls, with short strings }

type
  EItemData = class(Exception);

  { Reads the value from front to back. }
  TItemReader = class
  strict private
    FData: TBytes;
    FPage: TEncoding; { of the short strings; not owned }
    FAt: Integer;
    FTexts: TList<string>;
    FVersion: Byte;
    procedure Skip(pBytes: Integer);
    function Number: Integer;
    function Small: Byte;
    function Wide(pLength: Integer): string;
    function Short: string;
    procedure NodeClass;
    procedure Node;
    procedure OldNode;
    procedure Nodes;
    procedure Items;
    procedure OldNodes;
    procedure OldItems;
  public
    constructor Create(const pData: TBytes; pPage: TEncoding);
    destructor Destroy; override;
    function Read(const pProp: string): TArray<string>;
  end;

function HoldsItems(const pProp: string): Boolean;
begin
  Result:= MatchText(pProp, [NODE_DATA, ITEM_DATA, OLD_DATA]);
end;

function BinaryValue(const pLines: TArray<string>; pLine: Integer): TBytes;
begin
  Result:= nil;
  var Digits:= TStringBuilder.Create;
  try
    for var I:= pLine - 1 to High(pLines) do
    begin
      var Line:= pLines[I];
      if I = pLine - 1 then
        Line:= Line.Substring(Line.IndexOf('{') + 1);
      Digits.Append(Line.Replace('}', '').Trim);
      if Line.Contains('}') then
        Break;
    end;
    SetLength(Result, Digits.Length div 2);
    if (Result <> nil) and (HexToBin(PChar(Digits.ToString), 0, Result, 0, Length(Result)) <> Length(Result)) then
      Result:= nil;
  finally
    Digits.Free;
  end;
end;

{ ---------- TItemReader ---------- }

constructor TItemReader.Create(const pData: TBytes; pPage: TEncoding);
begin
  inherited Create;
  FData:= pData;
  FPage:= pPage;
  FTexts:= TList<string>.Create;
end;

destructor TItemReader.Destroy;
begin
  FTexts.Free;
  inherited;
end;

procedure TItemReader.Skip(pBytes: Integer);
begin
  if (pBytes < 0) or (pBytes > Length(FData) - FAt) then
    raise EItemData.Create('the value breaks off');
  Inc(FAt, pBytes);
end;

function TItemReader.Number: Integer;
begin
  Skip(SizeOf(Result));
  Result:= PInteger(@FData[FAt - SizeOf(Result)])^;
end;

function TItemReader.Small: Byte;
begin
  Skip(SizeOf(Result));
  Result:= FData[FAt - SizeOf(Result)];
end;

function TItemReader.Wide(pLength: Integer): string;
begin
  var Start:= FAt;
  Skip(pLength * SizeOf(Char));
  Result:= TEncoding.Unicode.GetString(FData, Start, pLength * SizeOf(Char));
end;

{ A text of a program before Delphi 2009, in the code page of its project. }
function TItemReader.Short: string;
begin
  var Count: Integer:= Small;
  var Start:= FAt;
  Skip(Count);
  Result:= FPage.GetString(FData, Start, Count);
end;

{ The class of a node: its name, or an empty one and the number of a name that was there before. }
procedure TItemReader.NodeClass;
const
  FIRST_WITH_CLASS = 7;
begin
  if FVersion < FIRST_WITH_CLASS then
    Exit;
  var Count: Integer:= Small;
  if Count = 0 then
    Skip(1)
  else
    Wide(Count);
end;

{ Version 1: four picture numbers, data, count, length. 3: the expanded picture and Enabled too. 5: the check state too. Even: data has 8 bytes. }
procedure TItemReader.Node;
const
  PICTURES = 4 * SizeOf(Integer);
  WITH_EXPANDED = 3;
  WITH_CHECKS = 5;
begin
  Skip(SizeOf(Integer)); { the size of this record }
  Skip(PICTURES);
  if FVersion >= WITH_EXPANDED then
    Skip(SizeOf(Integer));
  if FVersion >= WITH_CHECKS then
    Skip(1);
  Skip(if Odd(FVersion) then SizeOf(Integer) else SizeOf(Int64));
  var Children:= Number;
  if FVersion >= WITH_EXPANDED then
    Skip(1);
  FTexts.Add(Wide(Small));
  for var I:= 1 to Children do
  begin
    NodeClass;
    Node;
  end;
end;

procedure TItemReader.Nodes;
const
  LAST_VERSION = 8;
begin
  FVersion:= Small;
  if not (FVersion in [1..LAST_VERSION]) then
    raise EItemData.Create('the version is not known');
  for var I:= 1 to Number do
  begin
    NodeClass;
    Node;
  end;
end;

{ Version 1: three picture numbers, number of columns, data. 3: the group too. 5: data of each column too. }
procedure TItemReader.Items;
const
  PICTURES = 3 * SizeOf(Integer);
  LAST_VERSION = 6;
  WITH_GROUPS = 3;
  WITH_COLUMN_DATA = 5;
begin
  if FData = nil then
    Exit;
  FVersion:= Small;
  if not (FVersion in [1..LAST_VERSION]) then
    raise EItemData.Create('the version is not known');
  Skip(SizeOf(Integer)); { the size }
  var DataSize:= if Odd(FVersion) then SizeOf(Integer) else SizeOf(Int64);
  for var I:= 1 to Number do
  begin
    Skip(PICTURES);
    var Columns:= Number;
    if FVersion >= WITH_GROUPS then
      Skip(SizeOf(Integer));
    Skip(DataSize);
    FTexts.Add(Wide(Small));
    for var Column:= 1 to Columns do
    begin
      FTexts.Add(Wide(Small));
      if FVersion >= WITH_COLUMN_DATA then
        Skip(DataSize);
    end;
  end;
end;

procedure TItemReader.OldNode;
const
  PICTURES_AND_DATA = 5 * SizeOf(Integer);
begin
  var Size:= Number;
  var Start:= FAt;
  Skip(PICTURES_AND_DATA);
  var Children:= Number;
  FTexts.Add(Short);
  FAt:= Start;
  Skip(Size);
  for var I:= 1 to Children do
    OldNode;
end;

procedure TItemReader.OldNodes;
begin
  for var I:= 1 to Number do
    OldNode;
end;

procedure TItemReader.OldItems;
const
  PICTURES = 3 * SizeOf(Integer);
begin
  if Number <> Length(FData) then
    raise EItemData.Create('this is no list view');
  for var I:= 1 to Number do
  begin
    Skip(PICTURES);
    var Columns:= Number;
    Skip(SizeOf(Integer));
    for var Column:= 0 to Columns do
      FTexts.Add(Short);
  end;
end;

function TItemReader.Read(const pProp: string): TArray<string>;
begin
  if SameText(pProp, NODE_DATA) then
    Nodes
  else if SameText(pProp, ITEM_DATA) then
    Items
  else if (Length(FData) >= SizeOf(Integer)) and (PInteger(@FData[0])^ = Length(FData)) then
    OldItems { a list view begins with the size of the value, a tree view with the number of its nodes }
  else
    OldNodes;
  Result:= FTexts.ToArray;
end;

function ReadItemTexts(const pProp: string; const pData: TBytes; pPage: TEncoding; out pTexts: TArray<string>): Boolean;
begin
  pTexts:= nil;
  Result:= True;
  var Reader:= TItemReader.Create(pData, pPage);
  try
    try
      pTexts:= Reader.Read(pProp);
    except
      on EItemData do
        Result:= False;
    end;
  finally
    Reader.Free;
  end;
end;

end.
