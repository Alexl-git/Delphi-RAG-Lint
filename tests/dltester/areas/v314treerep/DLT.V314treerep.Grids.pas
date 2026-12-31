unit DLT.V314treerep.Grids;

/// <summary>2.14 TREEREP314, point 3, Form Check: titles and cells of the grids of the JEDI library and of TValueListEditor, the grids that nobody could measure, and
/// the height of a DevExpress edit whose form file has none.</summary>
/// <remarks>RED on the code before: the JEDI grid is "not measured", the value list has no title, the edit has no place. The numbers come from controls that were
/// drawn; TValueListEditor is drawn again here. Category v314treerep.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The judgements of TVisualFieldText and the size in TVisualForm, on small form files.</summary>
  [TestFixture]
  [Category('v314treerep')]
  TDLV314treerepGridsTest = class
  strict private
    FWork: string;
  public
    /// <summary>Makes the work folder.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Removes it.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One title in a column that is as wide as the text and pExtra pixels: is it a finding?</summary>
    /// <param name="pClass">The grid.</param>
    /// <param name="pExtra">Pixels beside the text.</param>
    /// <param name="pLine">One more line of the grid.</param>
    /// <param name="pCut">Is a finding expected?</param>
    [Test]
    [TestCase('JediCut', 'TJvDBGrid,3,TabOrder = 0,True')]
    [TestCase('JediFits', 'TJvDBGrid,4,TabOrder = 0,False')]
    [TestCase('JediWraps', 'TJvDBGrid,-20,WordWrap = True,False')]
    [TestCase('JediFills', 'TJvDBGrid,-20,AutoSizeColumns = True,False')]
    [TestCase('JediNoTitles', 'TJvDBGrid,-20,Options = [dgColLines],False')]
    [TestCase('JediUltimCut', 'TJvDBUltimGrid,3,TabOrder = 0,True')]
    [TestCase('JediUltimFits', 'TJvDBUltimGrid,4,TabOrder = 0,False')]
    [TestCase('ControlVcl', 'TDBGrid,-8,TabOrder = 0,True')]
    procedure Titles(const pClass: string; pExtra: Integer; const pLine: string; pCut: Boolean);
    /// <summary>A grid that nobody could draw is named, and nothing is said about its titles.</summary>
    /// <param name="pClass">The grid.</param>
    [Test]
    [TestCase('InfoPower', 'TwwDBGrid')]
    [TestCase('OldDevExpress', 'TdxDBGrid')]
    [TestCase('OldDevExpressTree', 'TdxDBTreeList')]
    procedure NotMeasured(const pClass: string);
    /// <summary>The first title of a value list against the real control: a column of the text and 4 pixels shows it whole, a narrower one does not.</summary>
    /// <param name="pExtra">Pixels beside the text.</param>
    /// <param name="pLine">One more line.</param>
    /// <param name="pCut">Is a finding expected?</param>
    [Test]
    [TestCase('Cut', '-6,TabOrder = 0,True')]
    [TestCase('Fits', '4,TabOrder = 0,False')]
    [TestCase('NoTitles', '-6,DisplayOptions = [doKeyColFixed],False')]
    [TestCase('Shared', '-6,DisplayOptions = [doColumnTitles; doAutoColResize],False')]
    procedure ValueList(pExtra: Integer; const pLine: string; pCut: Boolean);
    /// <summary>Rows that are too low for the font.</summary>
    /// <param name="pClass">The grid.</param>
    /// <param name="pLines">Its lines.</param>
    /// <param name="pCut">Is a finding expected?</param>
    [Test]
    [TestCase('JediLow', 'TJvStringGrid,DefaultRowHeight = 12,True')]
    [TestCase('JediEnough', 'TJvStringGrid,DefaultRowHeight = 13,False')]
    [TestCase('JediDraws', 'TJvStringGrid,DefaultRowHeight = 10;OnDrawCell = X,False')]
    [TestCase('JediFontInCode', 'TJvStringGrid,DefaultRowHeight = 10;OnSetCanvasProperties = X,False')]
    [TestCase('ValuesDefault', 'TValueListEditor,TabOrder = 0,False')]
    [TestCase('ValuesLargeFont', 'TValueListEditor,Font.Height = -19,True')]
    procedure Rows(const pClass, pLines: string; pCut: Boolean);
    /// <summary>The edit gets a height from its font, marked as assumed.</summary>
    /// <param name="pLines">Lines of the edit.</param>
    /// <param name="pHeight">The height; 0 = not known.</param>
    [Test]
    [TestCase('FormFont', 'TabOrder = 0,21')]
    [TestCase('OwnFont', 'ParentFont = False;Style.Font.Height = -19;Style.Font.Name = ''Tahoma'',31')]
    [TestCase('Stored', 'AutoSize = False;Height = 40,40')]
    [TestCase('NoAutoSize', 'AutoSize = False,0')]
    [TestCase('OtherBorder', 'Style.BorderStyle = ebsNone,0')]
    procedure EditHeight(const pLines: string; pHeight: Integer);
    /// <summary>An edit of another library keeps the reason.</summary>
    [Test] procedure OtherEditsStayUnknown;
    /// <summary>lint-all on a form with a value list and its descendant, which only moves the list: one finding, in the file where the title is written.
    /// Control: a descendant that writes the titles itself has its own finding.</summary>
    /// <param name="pHeir">Lines of the list in the descendant.</param>
    /// <param name="pInHeir">Findings in the descendant.</param>
    [Test]
    [TestCase('MovedOnly', 'Left = 20|0', '|')]
    [TestCase('NarrowerOnly', 'Width = 200|0', '|')]
    [TestCase('OwnTitles', 'TitleCaptions.Strings = (;  ''Another hallway number'';  ''B'')|1', '|')]
    procedure AnAncestorIsJudgedOnce(const pHeir: string; pInHeir: Integer);
  end;

implementation

uses
  System.IOUtils,
  System.JSON,
  System.SysUtils,
  System.Types,
  DLT.Paths,
  DLT.Process,
  DLT.V300FormV1.Classes,
  DLT.WorkDir,
  DRagLint.Visual.FieldText,
  DRagLint.Visual.Model,
  DRagLint.Visual.Text;

const
  EOL = #13#10;
  PIXELS = 96;
  WORDS = 'Hallway number';
  FONT_NAME = 'Tahoma';
  FONT_HEIGHT = -11;

type
  TAsk = reference to procedure(const pMeter: TVisualTextMeter; const pField: TVisualObject);

procedure WithField(const pWork, pClass, pLines: string; const pAsk: TAsk);
begin
  var Path: string:= TPath.Combine(pWork, 'uField.dfm');
  TFile.WriteAllText(Path, 'object Host: TForm' + EOL + '  ClientHeight = 500' + EOL + '  ClientWidth = 500' + EOL + '  Font.Height = -11' + EOL + '  Font.Name = ''Tahoma''' + EOL + '  PixelsPerInch = 96' + EOL +
    '  object Field: ' + pClass + EOL + '    Left = 8' + EOL + '    Top = 8' + EOL + '    Width = 400' + EOL + '    ' + pLines.Replace(';', EOL + '    ') + EOL + '  end' + EOL + 'end' + EOL, TEncoding.ASCII);
  var Meter: TVisualTextMeter:= TVisualTextMeter.Create;
  var Form: TVisualForm:= TVisualForm.Read(Path, TDLVisualTable.Create);
  try
    pAsk(Meter, Form.Find('Field'));
  finally
    Form.Free;
    Meter.Free;
  end;
end;

function WidthOf(const pText: string): Integer;
begin
  var Meter: TVisualTextMeter:= TVisualTextMeter.Create;
  try
    Result:= Meter.Measure(TVisualFont.Make(FONT_NAME, FONT_HEIGHT, ''), pText, TVisualTextStyle.Plain).Width;
  finally
    Meter.Free;
  end;
end;

procedure CheckTitles(const pWork, pClass, pLines: string; pCut: Boolean);
begin
  WithField(pWork, pClass, pLines,
    procedure(const pMeter: TVisualTextMeter; const pField: TVisualObject)
    begin
      var Found: string:= '';
      for var Loss: TVisualTextLoss in TVisualFieldText.OfTitles(pMeter, pField, PIXELS, 1) do
      begin
        Assert.AreEqual('', Loss.NotJudged);
        Found:= Found + Loss.Text;
      end;
      Assert.AreEqual(pCut, Found <> '', Found);
      if pCut then Assert.Contains(Found, WORDS);
    end);
end;

procedure TDLV314treerepGridsTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('v314grids');
end;

procedure TDLV314treerepGridsTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLV314treerepGridsTest.Titles(const pClass: string; pExtra: Integer; const pLine: string; pCut: Boolean);
begin
  CheckTitles(FWork, pClass, pLine + Format(';Columns = <;  item;    FieldName = ''F'';    Title.Caption = ''%s'';    Width = %d;    Visible = True;  end>', [WORDS, WidthOf(WORDS) + pExtra]), pCut);
end;

procedure TDLV314treerepGridsTest.NotMeasured(const pClass: string);
begin
  WithField(FWork, pClass, 'TabOrder = 0',
    procedure(const pMeter: TVisualTextMeter; const pField: TVisualObject)
    begin
      Assert.IsTrue(TVisualFieldText.HasTitles(pField));
      var All: TArray<TVisualTextLoss>:= TVisualFieldText.OfTitles(pMeter, pField, PIXELS, 1);
      Assert.AreEqual<Integer>(1, Length(All));
      Assert.AreEqual('', All[0].Text);
      Assert.Contains(All[0].NotJudged, pClass);
    end);
end;

procedure TDLV314treerepGridsTest.ValueList(pExtra: Integer; const pLine: string; pCut: Boolean);
begin
  CheckTitles(FWork, 'TValueListEditor', pLine.Replace(';', ',') + Format(';TitleCaptions.Strings = (;  ''%s'';  ''B'');ColWidths = (;  %d;  90)', [WORDS, WidthOf(WORDS) + pExtra]), pCut);
end;

procedure TDLV314treerepGridsTest.Rows(const pClass, pLines: string; pCut: Boolean);
begin
  WithField(FWork, pClass, pLines,
    procedure(const pMeter: TVisualTextMeter; const pField: TVisualObject)
    begin
      var Loss: TVisualTextLoss:= TVisualFieldText.OfCells(pMeter, pField, PIXELS, 1);
      Assert.AreEqual('', Loss.NotJudged);
      Assert.AreEqual(pCut, Loss.Text <> '', Loss.Text);
    end);
end;

procedure TDLV314treerepGridsTest.EditHeight(const pLines: string; pHeight: Integer);
begin
  WithField(FWork, 'TcxTextEdit', pLines,
    procedure(const pMeter: TVisualTextMeter; const pField: TVisualObject)
    begin
      Assert.AreEqual(pHeight > 0, pField.Bounds.Known, pField.Bounds.Why);
      if pHeight = 0 then Exit;
      Assert.AreEqual<Integer>(pHeight, pField.Height.Value);
      Assert.AreEqual(pField.Has('Height'), pField.Height.Origin = voStored);
      Assert.AreEqual(not pField.Has('Height'), pField.Height.Origin = voAssumed);
    end);
end;

procedure TDLV314treerepGridsTest.OtherEditsStayUnknown;
begin
  WithField(FWork, 'TdxEdit', 'TabOrder = 0',
    procedure(const pMeter: TVisualTextMeter; const pField: TVisualObject)
    begin
      Assert.IsFalse(pField.Bounds.Known);
      Assert.Contains(pField.Bounds.Why, 'Height');
    end);
end;

procedure TDLV314treerepGridsTest.AnAncestorIsJudgedOnce(const pHeir: string; pInHeir: Integer);
const
  UNIT_TEXT = 'unit %0:s;' + EOL + 'interface' + EOL + 'uses Vcl.Controls, Vcl.Forms, Vcl.ValEdit%3:s;' + EOL + 'type' + EOL + '  %1:s = class(%2:s)' + EOL + '%4:s  end;' + EOL + 'implementation' + EOL + '{$R *.dfm}' + EOL + 'end.' + EOL;
  VALEDIT = 'unit Vcl.ValEdit;' + EOL + 'interface' + EOL + 'uses Vcl.Controls;' + EOL + 'type' + EOL + '  TValueListEditor = class(TCustomControl)' + EOL + '  end;' + EOL + 'implementation' + EOL + 'end.' + EOL;
begin
  var Folder: string:= TPath.Combine(FWork, TPath.GetGUIDFileName);
  var Source: string:= TPath.Combine(Folder, 'app');
  TDirectory.CreateDirectory(Source);
  TDirectory.Copy(TDLPaths.Repo('tests\lint-project\visualcut\lib'), TPath.Combine(Folder, 'lib'));
  TFile.WriteAllText(TPath.Combine(Folder, 'lib\Vcl.ValEdit.pas'), VALEDIT);
  TFile.WriteAllText(TPath.Combine(Source, 'uBase.pas'), Format(UNIT_TEXT, ['uBase', 'TBaseForm', 'TForm', '', '    List: TValueListEditor;' + EOL]));
  TFile.WriteAllText(TPath.Combine(Source, 'uHeir.pas'), Format(UNIT_TEXT, ['uHeir', 'THeirForm', 'TBaseForm', ', uBase', '']));
  TFile.WriteAllText(TPath.Combine(Source, 'uBase.dfm'), 'object BaseForm: TBaseForm' + EOL + '  Left = 0' + EOL + '  Top = 0' + EOL + '  ClientHeight = 400' + EOL + '  ClientWidth = 600' + EOL + '  Font.Height = -11' + EOL +
    '  Font.Name = ''Tahoma''' + EOL + '  Font.Style = []' + EOL + '  PixelsPerInch = 96' + EOL + '  TextHeight = 13' + EOL + '  object List: TValueListEditor' + EOL + '    Left = 8' + EOL + '    Top = 8' + EOL +
    '    Width = 300' + EOL + '    Height = 100' + EOL + '    TitleCaptions.Strings = (' + EOL + '      ''' + WORDS + '''' + EOL + '      ''B'')' + EOL + '    ColWidths = (' + EOL + '      40' + EOL + '      200)' + EOL + '  end' + EOL + 'end' + EOL);
  TFile.WriteAllText(TPath.Combine(Source, 'uHeir.dfm'), 'inherited HeirForm: THeirForm' + EOL + '  PixelsPerInch = 96' + EOL + '  TextHeight = 13' + EOL + '  inherited List: TValueListEditor' + EOL + '    ' + pHeir.Replace(';', EOL + '    ') + EOL + '  end' + EOL + 'end' + EOL);
  for var Part: string in ['lib', 'app'] do
    TDLProcess.Run(TDLPaths.EngineExe, ['index', TPath.Combine(Folder, Part), '--db', TPath.Combine(Folder, Part + '.sqlite')], Folder);
  var Text: string:= TDLProcess.Run(TDLPaths.EngineExe, ['lint-all', '--quiet', '--json', '--db', TPath.Combine(Folder, 'app.sqlite'), '--library-db', TPath.Combine(Folder, 'lib.sqlite'), '--rule', 'dfm-caption-cut'], Folder).StdOut;
  var InBase: Integer:= 0;
  var InHeir: Integer:= 0;
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(Text);
  try
    Assert.IsTrue(Doc is TJSONArray, Text);
    for var Item: TJSONValue in TJSONArray(Doc) do
      if Item.ToJSON.Contains('uHeir.dfm') then Inc(InHeir)
      else if Item.ToJSON.Contains('uBase.dfm') then Inc(InBase);
  finally
    Doc.Free;
  end;
  Assert.AreEqual<Integer>(1, InBase, 'control: the ancestor has its finding. ' + Text);
  Assert.AreEqual<Integer>(pInHeir, InHeir, Text);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV314treerepGridsTest);

end.
