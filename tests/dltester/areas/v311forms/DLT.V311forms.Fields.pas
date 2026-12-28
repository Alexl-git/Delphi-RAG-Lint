unit DLT.V311forms.Fields;

/// <summary>dfm-text-cut and dfm-caption-cut where the text is not one of the form file or not a plain caption: an edit or a data field that is lower than
/// a line of its font, a button with a picture, the title of a grid column. And the options of the rules about size: smallest_cut, smallest_overlap.</summary>
/// <remarks>The numbers are those of controls that a program drew (Delphi 13, Windows 11): Tahoma 8, a line of 13 pixels, the text Hilfsmittel 46 pixels
/// wide. Category v311forms.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>What the rules say about a control of the form.</summary>
  [TestFixture]
  [Category('v311forms')]
  TDLTV311FieldsTest = class
  strict private
    FWork, FAll: string;
    function Lint(const pConfig: string): string;
  public
    /// <summary>Writes and indexes the form, then runs the rules once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Removes the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>What is said about a control. '' = nothing.</summary>
    /// <param name="pControl">The control.</param>
    /// <param name="pSaid">A part of the message.</param>
    [TestCase('LowEdit', 'LowEdit|LowEdit (TEdit): a line of its font is 13 px high and has room for 10 px: 3 rows of its pixels are cut', '|')]
    [TestCase('EditIsHighEnough', 'GoodEdit|', '|')]
    [TestCase('EditWithoutBorder', 'BareEdit|has room for 10 px: 3 rows', '|')]
    [TestCase('EditTakesItsHeight', 'AutoEdit|', '|')]
    [TestCase('FieldLow', 'LowField|LowField (TDBText): a line of its font is 13 px high and has room for 9 px: 4 rows', '|')]
    [TestCase('FieldGood', 'GoodField|', '|')]
    [TestCase('FieldFitsByItself', 'AutoField|', '|')]
    [TestCase('FieldChangedInCode', 'CodeField|', '|')]
    [TestCase('PictureCut', 'CutPicture|CutPicture (TBitBtn, fixed size, with a picture of 16 px and a gap of 4 px): the text ''Hilfsmittel'' is 46 px wide and has room for 30 px', '|')]
    [TestCase('PictureFits', 'GoodPicture|', '|')]
    [TestCase('TwoPicturesInOne', 'TwoPictures|', '|')]
    [TestCase('PictureOnTop', 'TopPicture|is 13 px high and has room for 5 px', '|')]
    [TestCase('SpeedButton', 'CutSpeed|CutSpeed (TSpeedButton, fixed size): the text ''Hilfsmittel'' is 46 px wide', '|')]
    [TestCase('SpeedButtonFits', 'GoodSpeed|', '|')]
    [TestCase('Title', 'Grid1, column 1 |the title ''Hilfsmittel'' is 46 px wide and has room for 37 px: ', '|')]
    [TestCase('TitleFits', 'Grid1, column 2 |', '|')]
    [TestCase('TitleWithItsOwnFont', 'Grid1, column 3 |Font: Tahoma 12 bold', '|')]
    [TestCase('ColumnNotVisible', 'Grid1, column 4 |', '|')]
    [TestCase('ColumnWithoutWidth', 'Grid1, column 5 |', '|')]
    [TestCase('NoTitles', 'Grid2, column 1 |', '|')]
    procedure Said(const pControl, pSaid: string);
    /// <summary>The finding of a title stands on the line of its column.</summary>
    [Test] procedure TitleHasTheLineOfItsColumn;
    /// <summary>The smallest cut that is reported is an option of both rules.</summary>
    [Test] procedure SmallestCutIsAnOption;
    /// <summary>The smallest overlap that is reported is an option: 3 pixels when nothing is set.</summary>
    [Test] procedure SmallestOverlapIsAnOption;
    /// <summary>Form Check with another font: the titles are looked at with it.</summary>
    [Test] procedure TitlesFollowTheNewFont;
    /// <summary>form-check names a control that a rule could not judge, with the reason: in the text, the JSON and the page.</summary>
    [Test] procedure WhatIsNotJudgedIsNamed;
  end;

implementation

uses
  System.IOUtils,
  System.JSON,
  System.StrUtils,
  System.SysUtils,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir;

const
  AREA = 'v311fields';
  APP = 'app';
  LIBRARY_NAME = 'lib';
  RULES = 'dfm-text-cut,dfm-caption-cut,dfm-control-overlap';
  EOL = #13#10;

function Control(const pName, pClass, pMore: string; pWidth, pHeight: Integer; pLeft: Integer = 8; pTop: Integer = 8): string;
begin
  Result:= Format('  object %s: %s', [pName, pClass]) + EOL + Format('    Left = %d', [pLeft]) + EOL + Format('    Top = %d', [pTop]) + EOL + Format('    Width = %d', [pWidth]) + EOL + Format('    Height = %d', [pHeight]) + EOL;
  for var Line in pMore.Split([';'], TStringSplitOptions.ExcludeEmpty) do
    Result:= Result + '    ' + Line + EOL;
  Result:= Result + '  end' + EOL;
end;

{ A bitmap as a form file holds it, only its header: length, 'BM', and the two sizes behind the 14 bytes of the file header. }
function Picture(pWidth, pHeight: Byte): string;
begin
  Result:= Format('Glyph.Data = {;  3A000000424D3A0000000000000036000000280000%s%s;  0000%s0000010018000000000004000000000000000000000000000000000000;  0000}',
    ['00', IntToHex(pWidth, 2) + '00', IntToHex(pHeight, 2) + '00']);
end;

function Column(const pMore: string): string;
begin
  Result:= '      item' + EOL + '        Expanded = False' + EOL;
  for var Line in pMore.Split([';']) do
    Result:= Result + '        ' + Line + EOL;
  Result:= Result + '      end' + EOL;
end;

function Grid(const pName, pOptions, pColumns: string): string;
begin
  Result:= Format('  object %s: TDBGrid', [pName]) + EOL + '    Left = 8' + EOL + '    Top = 200' + EOL + '    Width = 300' + EOL + '    Height = 90' + EOL + pOptions +
    '    TitleFont.Color = clWindowText' + EOL + '    TitleFont.Height = -11' + EOL + '    TitleFont.Name = ''Tahoma''' + EOL + '    TitleFont.Style = []' + EOL +
    '    Columns = <' + EOL + pColumns.TrimRight + '>' + EOL + '  end' + EOL;
end;

procedure AddClasses(const pLibrary: string);
const
  EDITS = 'type' + EOL + '  TBorderStyle = (bsNone, bsSingle);' + EOL + '  TCustomEdit = class(TWinControl)' + EOL + '  published' + EOL + '    property AutoSize: Boolean default True;' + EOL +
    '    property BorderStyle: TBorderStyle default bsSingle;' + EOL + '    property Text: string;' + EOL + '  end;' + EOL + '  TEdit = class(TCustomEdit)' + EOL + '  end;' + EOL;
  UNIT_TEXT = 'unit %s;' + EOL + 'interface' + EOL + 'uses Vcl.Controls, Vcl.StdCtrls;' + EOL + '%s' + EOL + 'implementation' + EOL + 'end.' + EOL;
begin
  TFile.WriteAllText(TPath.Combine(pLibrary, 'Vcl.Mask.pas'), Format(UNIT_TEXT, ['Vcl.Mask', EDITS]));
  TFile.WriteAllText(TPath.Combine(pLibrary, 'Vcl.DBCtrls.pas'), Format(UNIT_TEXT, ['Vcl.DBCtrls', 'type' + EOL + '  TDBText = class(TCustomLabel)' + EOL + '  published' + EOL +
    '    property AutoSize: Boolean default False;' + EOL + '    property DataField: string;' + EOL + '  end;' + EOL]));
  TFile.WriteAllText(TPath.Combine(pLibrary, 'Vcl.DBGrids.pas'), Format(UNIT_TEXT, ['Vcl.DBGrids', 'type' + EOL + '  TDBGrid = class(TCustomControl)' + EOL + '  published' + EOL +
    '    property TitleFont: TFont;' + EOL + '  end;' + EOL]));
end;

procedure TDLTV311FieldsTest.SetupFixture;
const
  FIXED = 'AutoSize = False';
  TITLE = 'Title.Caption = ''Hilfsmittel''';
  TEXT = 'Caption = ''Hilfsmittel''';
  HEAD = 'object FieldForm: TFieldForm' + EOL + '  Left = 0' + EOL + '  Top = 0' + EOL + '  ClientHeight = 400' + EOL + '  ClientWidth = 600' + EOL + '  Font.Height = -11' + EOL + '  Font.Name = ''Tahoma''' + EOL +
    '  Font.Style = []' + EOL + '  PixelsPerInch = 96' + EOL + '  TextHeight = 13' + EOL;
begin
  FWork:= TDLWorkDir.New(AREA);
  var Source:= TPath.Combine(FWork, APP);
  TDirectory.CreateDirectory(Source);
  TDirectory.Copy(TDLPaths.Repo('tests\lint-project\visualcut\' + LIBRARY_NAME), TPath.Combine(FWork, LIBRARY_NAME));
  AddClasses(TPath.Combine(FWork, LIBRARY_NAME));
  TFile.WriteAllText(TPath.Combine(Source, 'uField.dfm'), HEAD +
    Control('LowEdit', 'TEdit', FIXED, 100, 14) + Control('GoodEdit', 'TEdit', FIXED, 100, 17) + Control('BareEdit', 'TEdit', 'BorderStyle = bsNone', 100, 10) + Control('AutoEdit', 'TEdit', '', 100, 10) +
    Control('LowField', 'TDBText', '', 100, 9) + Control('GoodField', 'TDBText', '', 100, 13) + Control('AutoField', 'TDBText', 'AutoSize = True', 100, 9) + Control('CodeField', 'TDBText', '', 100, 9) +
    Control('CutPicture', 'TBitBtn', TEXT + ';' + Picture(16, 16), 50, 25) + Control('GoodPicture', 'TBitBtn', TEXT + ';' + Picture(16, 16), 66, 25) +
    Control('TwoPictures', 'TBitBtn', TEXT + ';' + Picture(32, 16) + ';NumGlyphs = 2', 66, 25) + Control('TopPicture', 'TBitBtn', TEXT + ';' + Picture(16, 16) + ';Layout = blGlyphTop', 100, 25) +
    Control('NoFont', 'TLabel', FIXED + ';' + TEXT + ';Font.Height = -11;Font.Name = ''No Such Font 77'';Font.Style = [];ParentFont = False', 20, 13, 300, 60) +
    Control('CutSpeed', 'TSpeedButton', TEXT, 40, 22, 300, 8) + Control('GoodSpeed', 'TSpeedButton', TEXT, 46, 22) +
    Control('LowerButton', 'TButton', '', 75, 25, 400, 8) + Control('UpperButton', 'TButton', '', 75, 25, 473, 8) + Control('FourButton', 'TButton', '', 75, 25, 400, 100) + Control('FiveButton', 'TButton', '', 75, 25, 471, 100) +
    Grid('Grid1', '', Column(TITLE + ';Width = 40;Visible = True') + Column(TITLE + ';Width = 52;Visible = True') +
      Column(TITLE + ';Title.Font.Height = -16;Title.Font.Name = ''Tahoma'';Title.Font.Style = [fsBold];Width = 52;Visible = True') + Column(TITLE + ';Width = 40;Visible = False') + Column(TITLE + ';Visible = True')) +
    Grid('Grid2', '    Options = [dgEditing, dgColLines]' + EOL, Column(TITLE + ';Width = 40;Visible = True')) + 'end' + EOL);
  TFile.WriteAllText(TPath.Combine(Source, 'uField.pas'), 'unit uField;' + EOL + 'interface' + EOL + 'uses Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.Buttons, Vcl.Mask, Vcl.DBCtrls, Vcl.DBGrids;' + EOL + 'type' + EOL +
    '  TFieldForm = class(TForm)' + EOL + '    CodeField: TDBText;' + EOL + '    procedure Arrange;' + EOL + '  end;' + EOL + 'implementation' + EOL + 'procedure TFieldForm.Arrange;' + EOL + 'begin' + EOL +
    '  CodeField.Height:= 20;' + EOL + 'end;' + EOL + 'end.' + EOL);
  for var Project in TArray<string>.Create(LIBRARY_NAME, APP) do
    TDLProcess.Run(TDLPaths.EngineExe, ['index', TPath.Combine(FWork, Project), '--db', TPath.Combine(FWork, Project + '.sqlite')], FWork);
  FAll:= Lint('{}');
end;

procedure TDLTV311FieldsTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

function TDLTV311FieldsTest.Lint(const pConfig: string): string;
begin
  var Config:= TPath.Combine(FWork, 'config.json');
  TFile.WriteAllText(Config, pConfig);
  Result:= TDLProcess.Run(TDLPaths.EngineExe, ['lint-all', '--quiet', '--json', '--db', TPath.Combine(FWork, APP + '.sqlite'), '--library-db', TPath.Combine(FWork, LIBRARY_NAME + '.sqlite'), '--rule', RULES,
    '--config', Config], FWork).StdOut;
end;

function MessageOf(const pJson, pControl: string; const pField: string = 'message'): string;
begin
  Result:= '';
  var Doc:= TJSONObject.ParseJSONValue(pJson);
  try
    Assert.IsTrue(Doc is TJSONArray, pJson);
    for var Item in TJSONArray(Doc) do
      if Item.GetValue<string>('message', '').StartsWith(pControl) then
        Result:= Result + Item.GetValue<string>(pField, '');
  finally
    Doc.Free;
  end;
end;

procedure TDLTV311FieldsTest.Said(const pControl, pSaid: string);
begin
  var Text:= MessageOf(FAll, pControl);
  if pSaid = '' then
    Assert.AreEqual('', Text)
  else
    Assert.Contains(Text, pSaid);
end;

procedure TDLTV311FieldsTest.TitleHasTheLineOfItsColumn;
begin
  var Lines:= TFile.ReadAllLines(TPath.Combine(FWork, APP + '\uField.dfm'));
  var Line:= StrToIntDef(MessageOf(FAll, 'Grid1, column 1 ', 'start_line'), 0);
  Assert.IsTrue((Line > 0) and (Line < Length(Lines)), FAll);
  Assert.AreEqual('item', Lines[Line - 1].Trim);
  Assert.EndsWith('Columns = <', Lines[Line - 2]);
end;

procedure TDLTV311FieldsTest.SmallestCutIsAnOption;
begin
  var Text:= Lint('{"params": {"dfm-text-cut": {"smallest_cut": 4}, "dfm-caption-cut": {"smallest_cut": 200}}}');
  Assert.AreEqual('', MessageOf(Text, 'LowEdit'));
  Assert.Contains(MessageOf(Text, 'LowField'), '4 rows');
  Assert.AreEqual('', MessageOf(Text, 'CutSpeed'));
  Assert.AreEqual('', MessageOf(Text, 'Grid1'));
end;

procedure TDLTV311FieldsTest.SmallestOverlapIsAnOption;
begin
  { two pixels in the first pair, four in the second }
  Assert.AreEqual('', MessageOf(FAll, 'UpperButton'));
  Assert.Contains(MessageOf(FAll, 'FiveButton'), 'a strip of 4 x 25 px');
  Assert.Contains(MessageOf(Lint('{"params": {"dfm-control-overlap": {"smallest_overlap": 1}}}'), 'UpperButton'), 'a strip of 2 x 25 px');
  Assert.AreEqual('', MessageOf(Lint('{"params": {"dfm-control-overlap": {"smallest_overlap": 5}}}'), 'FiveButton'));
end;

procedure TDLTV311FieldsTest.WhatIsNotJudgedIsNamed;
const
  WHY = 'font No Such Font 77 is not installed on this machine';
begin
  var Page:= TPath.Combine(FWork, 'check.html');
  var Arguments: TArray<string>:= ['form-check', '--db', TPath.Combine(FWork, APP + '.sqlite'), '--library-db', TPath.Combine(FWork, LIBRARY_NAME + '.sqlite')];
  var Text:= TDLProcess.Run(TDLPaths.EngineExe, Arguments, FWork).StdOut;
  Assert.Contains(Text, 'not judged: ');
  Assert.Contains(Text, 'NoFont');
  Assert.Contains(Text, WHY);
  var Doc:= TJSONObject.ParseJSONValue(TDLProcess.Run(TDLPaths.EngineExe, Arguments + ['--json', '--html', Page], FWork).StdOut);
  try
    var Items:= Doc.GetValue<TJSONArray>('forms[0].not_judged');
    Assert.IsTrue(Items.Count > 0);
    { a text that would be cut with the font Windows takes instead is a possible place, with the same reason }
    Assert.DoesNotContain(Items.ToJSON, 'NoFont');
    Assert.Contains(Doc.GetValue<TJSONArray>('forms[0].possible').ToJSON, WHY);
    Assert.DoesNotContain(Items.ToJSON, 'FourButton');
  finally
    Doc.Free;
  end;
  Assert.Contains(TFile.ReadAllText(Page), 'Not judged');
end;

procedure TDLTV311FieldsTest.TitlesFollowTheNewFont;
begin
  var Text:= TDLProcess.Run(TDLPaths.EngineExe, ['form-check', '--json', '--db', TPath.Combine(FWork, APP + '.sqlite'), '--library-db', TPath.Combine(FWork, LIBRARY_NAME + '.sqlite'), '--font-change', 'Tahoma:8=Verdana:14'],
    FWork).StdOut;
  Assert.Contains(Text, 'Grid1, column 2 ');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV311FieldsTest);

end.
