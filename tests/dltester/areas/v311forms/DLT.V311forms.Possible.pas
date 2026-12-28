unit DLT.V311forms.Possible;

/// <summary>The places Form Check is silent about because code or a text of the program decides: they are listed as possible with the reason, apart from the
/// findings, and only counted in the summary.</summary>
/// <remarks>The form is checked without a library index. Tahoma 8. Category v311forms.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>One form, checked once.</summary>
  [TestFixture]
  [Category('v311forms')]
  TDLTV311PossibleTest = class
  strict private
    FWork, FJson, FText, FHtml: string;
  public
    /// <summary>Writes, indexes and checks the form.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Removes the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>What the list of possible places says about a control, and that no finding of the rule is about it.</summary>
    /// <param name="pControl">The control.</param>
    /// <param name="pRule">The rule; '' = the control is not in the list.</param>
    /// <param name="pWhy">The reason, whole.</param>
    /// <param name="pSaid">A part of the message.</param>
    [TestCase('CodeSetsTheText', 'WideByCode|dfm-text-cut|code sets its text|the text ''Angabe des Betrags'' is', '|')]
    [TestCase('Placeholder', 'Number|dfm-text-cut|its text is a number, a time or a placeholder that the program replaces|the text ''000000.00'' is', '|')]
    [TestCase('CodeSetsTheSize', 'LowByCode|dfm-text-cut|code sets its size|a line of its font is 13 px high and has room for 9 px', '|')]
    [TestCase('Button', 'Press|dfm-caption-cut|code sets its size|the text ''Alle Angaben des Kunden'' is', '|')]
    [TestCase('ButtonWithDots', 'Dots|dfm-caption-cut|its text is a number, a time or a placeholder that the program replaces|the text ''...'' is', '|')]
    [TestCase('Column', 'Grid|dfm-caption-cut|code sets its size|the title ''Alle Angaben des Kunden'' is', '|')]
    [TestCase('NeighbourIsHidden', 'BesideHidden|dfm-label-overlap|Hidden: code shows or hides it|lie under Hidden (TEdit', '|')]
    [TestCase('NeighbourIsAnUnknownClass', 'BesideOwn|dfm-label-overlap|Own: what kind of control a TOwnBox is, is not known|lie under Own (TOwnBox', '|')]
    [TestCase('NeighbourIsANumber', 'BesideNumber|dfm-label-overlap|Sum: its text is a number, a time or a placeholder that the program replaces|lie across the text of Sum (TLabel', '|')]
    [TestCase('NameAsCaption', 'Check1|dfm-caption-cut|the caption is a place holder, the text at run time is not known|the text ''Check1'' is', '|')]
    [TestCase('FontIsMissing', 'WideGone|dfm-text-cut|font Font of nobody is not installed on this machine|the text ''Alle Angaben des Kunden'' is', '|')]
    [TestCase('DrawnButton', 'BesideSpeed|dfm-label-overlap|Speed: a TSpeedButton has no window of its own, what of the text shows through it is not known|lie under Speed (TSpeedButton', '|')]
    [TestCase('ItFits', 'FitsByCode|||', '|')]
    [TestCase('Finding', 'Fixed|||', '|')]
    [TestCase('NotShown', 'Never|||', '|')]
    procedure Named(const pControl, pRule, pWhy, pSaid: string);
    /// <summary>The places are not counted as findings, in no form of the report, and the summary has their number.</summary>
    [Test] procedure OnlyCounted;
    /// <summary>A control in the list is not named a second time under "not judged"; one that is not in the list still is.</summary>
    [Test] procedure ReasonStandsOnce;
    /// <summary>The page has the list, closed, with a link to each line.</summary>
    [Test] procedure PageHasTheList;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir;

const
  AREA = 'v311forms';
  EOL = #13#10;
  { the lines of Named with a rule }
  PLACES = 12;

function Control(const pName, pClass, pValues: string; pLeft, pTop, pWidth, pHeight: Integer): string;
begin
  Result:= Format('  object %s: %s' + EOL + '    Left = %d' + EOL + '    Top = %d' + EOL + '    Width = %d' + EOL + '    Height = %d' + EOL, [pName, pClass, pLeft, pTop, pWidth, pHeight]);
  if pValues <> '' then
    Result:= Result + '    ' + pValues.TrimRight([';']).Replace(';', EOL + '    ') + EOL;
  Result:= Result + '  end' + EOL;
end;

procedure TDLTV311PossibleTest.SetupFixture;
const
  FIXED = 'AutoSize = False;';
  HEAD = 'object OldForm: TOldForm' + EOL + '  Left = 0' + EOL + '  Top = 0' + EOL + '  ClientHeight = 500' + EOL + '  ClientWidth = 700' + EOL + '  Font.Height = -11' + EOL + '  Font.Name = ''Tahoma''' + EOL +
    '  Font.Style = []' + EOL + '  PixelsPerInch = 96' + EOL + '  TextHeight = 13' + EOL;
  COLUMN = 'Columns = <;  item;    FieldName = ''NAME'';    Title.Caption = ''Alle Angaben des Kunden'';    Width = 30;    Visible = True;  end>';
  SOURCE = 'unit uOld;' + EOL + 'interface' + EOL + 'uses Controls, Forms, StdCtrls, DBGrids;' + EOL + 'type' + EOL + '  TOldForm = class(TForm)' + EOL + '    WideByCode, LowByCode, FitsByCode: TLabel;' + EOL +
    '    Hidden: TEdit;' + EOL + '    Press: TButton;' + EOL + '    Grid: TDBGrid;' + EOL + '    procedure Arrange;' + EOL + '  end;' + EOL + 'implementation' + EOL + 'procedure TOldForm.Arrange;' + EOL + 'begin' + EOL +
    '  WideByCode.Caption:= ''x'';' + EOL + '  FitsByCode.Caption:= ''x'';' + EOL + '  LowByCode.Height:= 20;' + EOL + '  (FindComponent(Name) as TLabel).Caption:= Name;' + EOL + '  Press.Width:= 200;' + EOL + '  Grid.Width:= 200;' + EOL + '  Hidden.Visible:= False;' + EOL +
    'end;' + EOL + 'end.' + EOL;
begin
  FWork:= TDLWorkDir.New(AREA);
  TFile.WriteAllText(TPath.Combine(FWork, 'uOld.dfm'), HEAD + Control('WideByCode', 'TLabel', FIXED + 'Caption = ''Angabe des Betrags''', 8, 8, 20, 13) +
    Control('Number', 'TLabel', FIXED + 'Caption = ''000000.00''', 8, 30, 20, 13) + Control('LowByCode', 'TLabel', FIXED + 'Caption = ''0,00''', 8, 50, 100, 9) +
    Control('Press', 'TButton', 'Caption = ''Alle Angaben des Kunden''', 8, 70, 60, 25) + Control('Dots', 'TButton', 'Caption = ''...''', 8, 100, 6, 25) +
    Control('Grid', 'TDBGrid', COLUMN, 8, 130, 200, 60) +
    Control('BesideHidden', 'TLabel', 'Caption = ''Angabe des Betrags''', 8, 210, 40, 13) + Control('Hidden', 'TEdit', '', 60, 206, 80, 21) +
    Control('BesideOwn', 'TLabel', 'Caption = ''Angabe des Betrags''', 8, 240, 40, 13) + Control('Own', 'TOwnBox', '', 60, 236, 80, 21) +
    Control('BesideNumber', 'TLabel', 'Caption = ''Angabe des Betrags''', 8, 270, 40, 13) + Control('Sum', 'TLabel', 'Caption = ''000000.00''', 60, 270, 60, 13) +
    Control('FitsByCode', 'TLabel', FIXED + 'Caption = ''Angabe''', 8, 300, 100, 13) + Control('Fixed', 'TLabel', FIXED + 'Caption = ''Angabe''', 8, 320, 100, 9) +
    Control('Check1', 'TCheckBox', 'Caption = ''Check1''', 8, 380, 20, 17) + Control('BesideSpeed', 'TLabel', 'Caption = ''Angabe des Betrags''', 300, 8, 40, 13) + Control('Speed', 'TSpeedButton', '', 352, 4, 80, 21) +
    Control('WideGone', 'TLabel', FIXED + 'Caption = ''Alle Angaben des Kunden'';Font.Name = ''Font of nobody'';ParentFont = False', 300, 40, 20, 13) + Control('Gone', 'TLabel', FIXED + 'Caption = ''Angabe'';Font.Name = ''Font of nobody'';ParentFont = False', 8, 400, 100, 13) +
    Control('BesideNever', 'TLabel', 'Caption = ''Angabe des Betrags''', 8, 350, 40, 13) + Control('Never', 'TEdit', 'Visible = False', 60, 346, 80, 21) + 'end' + EOL);
  TFile.WriteAllText(TPath.Combine(FWork, 'uOld.pas'), SOURCE);
  var Db:= TPath.Combine(FWork, 'old.sqlite');
  var Page:= TPath.Combine(FWork, 'page.html');
  TDLProcess.Run(TDLPaths.EngineExe, ['index', FWork, '--db', Db, '--library-db', 'none'], FWork);
  FJson:= TDLProcess.Run(TDLPaths.EngineExe, ['form-check', '--db', Db, '--library-db', 'none', '--json'], FWork).StdOut;
  FText:= TDLProcess.Run(TDLPaths.EngineExe, ['form-check', '--db', Db, '--library-db', 'none', '--html', Page], FWork).StdOut;
  FHtml:= TFile.ReadAllText(Page, TEncoding.UTF8);
  FText:= FText + TDLProcess.Run(TDLPaths.EngineExe, ['form-check', '--db', Db, '--library-db', 'none'], FWork).StdOut;
end;

procedure TDLTV311PossibleTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

{ `why` + tab + message of each entry of a list about a control; pRule '' = of every rule. }
function EntriesOf(const pJson, pList, pControl, pRule: string): string;
begin
  Result:= '';
  var Doc:= TJSONObject.ParseJSONValue(pJson);
  try
    Assert.IsTrue(Doc is TJSONObject, pJson);
    var List:= TJSONObject(Doc).FindValue('forms[0].' + pList);
    Assert.IsTrue(List is TJSONArray, 'the report has no list ' + pList);
    for var Item in TJSONArray(List) do
      if (Item.GetValue<string>('control') = pControl) and ((pRule = '') or (Item.GetValue<string>('rule') = pRule)) then
        Result:= Result + Item.GetValue<string>('why', '') + #9 + Item.GetValue<string>('message') + EOL;
  finally
    Doc.Free;
  end;
end;

procedure TDLTV311PossibleTest.Named(const pControl, pRule, pWhy, pSaid: string);
begin
  var Entry:= EntriesOf(FJson, 'possible', pControl, pRule);
  if pRule = '' then
  begin
    Assert.AreEqual('', Entry);
    Exit;
  end;
  Assert.StartsWith(pWhy + #9, Entry);
  Assert.Contains(Entry, pSaid);
  Assert.AreEqual('', EntriesOf(FJson, 'findings', pControl, pRule));
end;

procedure TDLTV311PossibleTest.OnlyCounted;
begin
  Assert.Contains(EntriesOf(FJson, 'findings', 'Fixed', 'dfm-text-cut'), 'has room for 9 px'); { the positive control }
  var Doc:= TJSONObject.ParseJSONValue(FJson);
  try
    Assert.AreEqual<Integer>(PLACES, Doc.GetValue<Integer>('possible'));
    Assert.AreEqual<Integer>(PLACES, (Doc.FindValue('forms[0].possible') as TJSONArray).Count);
    Assert.AreEqual<Integer>((Doc.FindValue('forms[0].findings') as TJSONArray).Count, Doc.GetValue<Integer>('findings'));
    Assert.Contains(FText, Format('Form Check: %d finding(s) in 1 form(s)', [Doc.GetValue<Integer>('findings')]));
  finally
    Doc.Free;
  end;
  Assert.Contains(FText, Format('; %d possible place(s) to look at yourself' + EOL, [PLACES]));
  Assert.Contains(FText, '  possible, look yourself: line ');
  Assert.Contains(FText, ' Not certain: Hidden: code shows or hides it.' + EOL);
end;

procedure TDLTV311PossibleTest.ReasonStandsOnce;
begin
  for var Line in FText.Split([EOL]) do
    if Line.Contains('not judged: ') then
      Assert.IsFalse(Line.Contains('WideByCode') or Line.Contains('Hidden'), Line);
  Assert.Contains(FText, 'not judged: Gone: font Font of nobody is not installed on this machine');
end;

procedure TDLTV311PossibleTest.PageHasTheList;
begin
  Assert.Contains(FHtml, Format('<details><summary><b>Possible, look yourself (%d)</b></summary>', [PLACES]));
  Assert.Contains(FHtml, '<i>Not certain: Hidden: code shows or hides it.</i> <span class="rule">dfm-label-overlap, <a href=');
  Assert.Contains(FHtml, Format('; %d possible places to look at yourself', [PLACES]));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV311PossibleTest);

end.
