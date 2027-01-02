unit DLT.V320trans.Items;

/// <summary>2.20 TRANS320: the items of a tree view and of a list view are in the table of export-texts. Their form stores them in binary.</summary>
/// <remarks>Spec: docs\wiki\export-texts.md. Category v320trans. No engine run. The layouts are those of Vcl.ComCtrls.</remarks>

interface

uses
  DUnitX.TestFramework, System.Classes;

type
  /// <summary>Items stored in binary.</summary>
  [TestFixture]
  [Category('v320trans')]
  TDLV320ItemsTest = class
  strict private
    FWork: string;
    FData: TMemoryStream;
    procedure PutNumbers(const pNumbers: TArray<Integer>);
    procedure PutBytes(const pBytes: TArray<Byte>);
    procedure PutText(const pText: string);
    procedure PutData(pIs32Bit: Boolean);
    procedure PutShort(const pText: AnsiString);
    procedure PutNode(const pText: string; pChildren, pVersion: Integer);
    function Seen(const pObject, pProp: string): string;
  public
    /// <summary>A new folder and an empty value.</summary>
    [Setup] procedure Setup;
    /// <summary>Drops them.</summary>
    [TearDown] procedure TearDown;
    /// <summary>A tree with a child, in each of the versions Delphi wrote: pictures, state, class names, 32 and 64 bit.</summary>
    [Test]
    [TestCase('D2009', '1')]
    [TestCase('Expanded', '3')]
    [TestCase('Expanded64', '4')]
    [TestCase('State', '5')]
    [TestCase('State64', '6')]
    [TestCase('Classes', '7')]
    [TestCase('Classes64', '8')]
    procedure Tree(pVersion: Integer);
    /// <summary>A list with further columns, in each version.</summary>
    [Test]
    [TestCase('D2009', '1')]
    [TestCase('Group', '3')]
    [TestCase('ColumnData', '5')]
    [TestCase('ColumnData64', '6')]
    procedure List(pVersion: Integer);
    /// <summary>Both controls in a form of a program before Delphi 2009.</summary>
    [Test] procedure OldForms;
    /// <summary>The short strings of such a form are read in the page the project declares, not in the one of this PC.</summary>
    [Test] procedure OldFormsInTheirPage;
    /// <summary>A value that breaks off gives no row; the form is named, as before.</summary>
    [Test] procedure Damaged;
    /// <summary>Equal items have different keys, and a changed order keeps the keys.</summary>
    [Test] procedure Keys;
  end;

implementation

uses
  System.IOUtils, System.SysUtils, DLT.WorkDir, DRagLint.Core.Encoding, DRagLint.Core.SourcePages, DRagLint.Report.Texts, DRagLint.Report.TextsForm;

procedure TDLV320ItemsTest.Setup;
begin
  FWork:= TDLWorkDir.New('v320items');
  FData:= TMemoryStream.Create;
end;

procedure TDLV320ItemsTest.TearDown;
begin
  TSourcePages.EndRun;
  FData.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLV320ItemsTest.PutNumbers(const pNumbers: TArray<Integer>);
begin
  for var One: Integer in pNumbers do
    FData.WriteData(One);
end;

procedure TDLV320ItemsTest.PutBytes(const pBytes: TArray<Byte>);
begin
  for var One: Byte in pBytes do
    FData.WriteData(One);
end;

{ The address of an object, as the PC of the form wrote it. }
procedure TDLV320ItemsTest.PutData(pIs32Bit: Boolean);
begin
  PutNumbers([0]);
  if not pIs32Bit then
    PutNumbers([0]);
end;

{ The number of letters, then the letters. }
procedure TDLV320ItemsTest.PutText(const pText: string);
begin
  PutBytes([pText.Length]);
  FData.WriteBuffer(PChar(pText)^, pText.Length * SizeOf(Char));
end;

procedure TDLV320ItemsTest.PutShort(const pText: AnsiString);
begin
  PutBytes([Length(pText)]);
  FData.WriteBuffer(PAnsiChar(pText)^, Length(pText));
end;

{ From version 7 on the class stands before the node: its name at the first node, then its number. }
procedure TDLV320ItemsTest.PutNode(const pText: string; pChildren, pVersion: Integer);
const
  FIRST_NODE_AT = 5;
begin
  if (pVersion >= 7) and (FData.Position = FIRST_NODE_AT) then
    PutText('TTreeNode')
  else if pVersion >= 7 then
    PutBytes([0, 0]);
  PutNumbers([0, -1, -1, -1, -1]); { the size, which nobody needs, and four pictures }
  if pVersion >= 3 then
    PutNumbers([-1]);
  if pVersion >= 5 then
    PutBytes([1]);
  PutData(Odd(pVersion));
  PutNumbers([pChildren]);
  if pVersion >= 3 then
    PutBytes([1]);
  PutText(pText);
end;

{ The rows of a form with one control that has FData as its value: `1 Parts|2 Bolts|gap`. }
function TDLV320ItemsTest.Seen(const pObject, pProp: string): string;
const
  LINE_BYTES = 32;
begin
  var Data: TBytes;
  SetLength(Data, FData.Size);
  Move(FData.Memory^, Data[0], FData.Size);
  var Hex: TArray<string>:= nil;
  for var I: Integer:= 0 to High(Data) do
    Hex:= Hex + [(if I mod LINE_BYTES = 0 then #10'      ' else '') + IntToHex(Data[I], 2)];
  var Path: string:= TPath.Combine(FWork, 'uMain.dfm');
  TDLWorkDir.WriteAsciiCrlf(Path, 'object Main: TMain'#10'  object ' + pObject + #10'    ' + pProp + ' = {' + string.Join('', Hex) + '}'#10'  end'#10'end'#10);
  var Input: TTextInput:= Default(TTextInput);
  Input.BaseDir:= FWork;
  Input.Files:= [Path];
  var Texts: TTextList:= TTextList.Create;
  try
    FormTextSource.Collect(Input, Texts);
    var Parts: TArray<string>:= nil;
    for var One: TUserText in Texts.Items do
      Parts:= Parts + [Format('%d %s%s|', [One.ItemNo, One.Text, if One.NoText = '' then '' else ' (' + One.NoText + ')'])];
    Result:= string.Join('', Parts);
  finally
    Texts.Free;
  end;
end;

procedure TDLV320ItemsTest.Tree(pVersion: Integer);
begin
  PutBytes([pVersion]);
  PutNumbers([2]);
  PutNode('All parts', 1, pVersion);
  PutNode('Gr'#$F6#$DF'e', 0, pVersion);
  PutNode('Orders', 0, pVersion);
  Assert.AreEqual('1 All parts|2 Gr'#$F6#$DF'e|3 Orders|', Seen('tvParts: TTreeView', 'Items.NodeData'));
end;

procedure TDLV320ItemsTest.List(pVersion: Integer);
begin
  PutBytes([pVersion]);
  PutNumbers([0, 2]);
  for var I: Integer:= 1 to 2 do
  begin
    PutNumbers([-1, -1, -1, 1]);
    if pVersion >= 3 then
      PutNumbers([-1]);
    PutData(Odd(pVersion));
    PutText('Row ' + I.ToString);
    PutText('Column ' + I.ToString);
    if pVersion >= 5 then
      PutData(Odd(pVersion));
  end;
  PutBytes([255, 255, 255, 255]); { the pictures of the columns }
  Assert.AreEqual('1 Row 1|2 Column 1|3 Row 2|4 Column 2|', Seen('lvParts: TListView', 'Items.ItemData'));
end;

procedure TDLV320ItemsTest.OldForms;
const
  NODE_BYTES = 6 * 4 + 1;
begin
  PutNumbers([1, NODE_BYTES + 5, -1, -1, -1, -1, 0, 1]);
  PutShort('Parts');
  PutNumbers([NODE_BYTES + 5, -1, -1, -1, -1, 0, 0]);
  PutShort('Bolts');
  Assert.AreEqual('1 Parts|2 Bolts|', Seen('tvParts: TTreeView', 'Items.Data'), 'a tree view');
  FData.Clear;
  PutNumbers([40, 1, -1, -1, -1, 1, 0]);
  PutShort('Parts');
  PutShort('Bolts');
  Assert.AreEqual<Int64>(40, FData.Size);
  Assert.AreEqual('1 Parts|2 Bolts|', Seen('lvParts: TListView', 'Items.Data'), 'a list view');
end;

procedure TDLV320ItemsTest.OldFormsInTheirPage;
const
  CYRILLIC = 1251;
begin
  var Rule: TPageRule:= Default(TPageRule);
  Rule.Root    := FWork;
  Rule.Page    := CYRILLIC;
  Rule.Origin  := spoCfg;
  Rule.OldForms:= True;
  TSourcePages.BeginRun(Rule);
  PutNumbers([1, 29, -1, -1, -1, -1, 0, 0]);
  PutBytes([4, $CF, $EB, $E0, $F2]);
  Assert.AreEqual('1 '#$041F#$043B#$0430#$0442'|', Seen('tvParts: TTreeView', 'Items.Data'));
end;

procedure TDLV320ItemsTest.Damaged;
begin
  PutBytes([8]);
  PutNumbers([2]);
  PutNode('All parts', 0, 8);
  Assert.AreEqual('', Seen('tvParts: TTreeView', 'Items.NodeData'), 'the second node is not there');
  FData.Clear;
  PutBytes([9]);
  PutNumbers([0]);
  Assert.AreEqual('', Seen('tvParts: TTreeView', 'Items.NodeData'), 'a version nobody knows');
end;

procedure TDLV320ItemsTest.Keys;

  function KeyOf(const pTexts: TArray<string>; pIndex: Integer): string;
  begin
    FData.Clear;
    PutBytes([8]);
    PutNumbers([Length(pTexts)]);
    for var Text: string in pTexts do
      PutNode(Text, 0, 8);
    Seen('tvParts: TTreeView', 'Items.NodeData');
    var Input: TTextInput:= Default(TTextInput);
    Input.BaseDir:= FWork;
    Input.Files:= [TPath.Combine(FWork, 'uMain.dfm')];
    var Texts: TTextList:= TTextList.Create;
    try
      FormTextSource.Collect(Input, Texts);
      Result:= Texts.Items[pIndex].Key;
    finally
      Texts.Free;
    end;
  end;

begin
  Assert.AreEqual('form:uMain/tvParts/Items#' + TextHash('Bolts'), KeyOf(['Parts', 'Bolts'], 1));
  Assert.AreEqual(KeyOf(['Parts', 'Bolts'], 1), KeyOf(['Bolts', 'Parts'], 0));
  Assert.AreEqual('form:uMain/tvParts/Items#' + TextHash('Bolts') + '~2', KeyOf(['Bolts', 'Bolts'], 1));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV320ItemsTest);
end.
