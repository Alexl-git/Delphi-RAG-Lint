unit DLT.V311forms.Recall;

/// <summary>What Form Check must not pass over in silence: a label whose text the program sets is compared with a line of its font, what code writes into
/// an edit does not hide an overlap with it, equal overlaps are all reported, and the report counts the texts it measured and names why it did not
/// measure the others.</summary>
/// <remarks>The form is checked without a library index: the classes of the VCL that nearly every form has are known without one. Numbers: Tahoma 8, a
/// line of 13 pixels. Category v311forms.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>One form, checked once.</summary>
  [TestFixture]
  [Category('v311forms')]
  TDLTV311RecallTest = class
  strict private
    FWork, FJson, FText: string;
  public
    /// <summary>Writes, indexes and checks the form.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Removes the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>What form-check says about a control. '' = nothing.</summary>
    /// <param name="pControl">The control.</param>
    /// <param name="pSaid">A part of the message.</param>
    [TestCase('CodeSetsTheText', 'TextByCode|code sets its text): a line of its font is 13 px high and has room for 9 px: 4 rows of its pixels are cut', '|')]
    [TestCase('CodeSetsTheTextAndItFits', 'TextFits|', '|')]
    [TestCase('NothingAboutTheWidth', 'WideByCode|', '|')]
    [TestCase('CodeSetsTheSize', 'SizeByCode|', '|')]
    [TestCase('HandedToARoutine', 'Handed|', '|')]
    [TestCase('Number', 'Amount|a placeholder that the program replaces): a line of its font is 13 px high and has room for 9 px', '|')]
    [TestCase('NumberLosesOnlyEmptyRows', 'Count|', '|')]
    [TestCase('LettersBelowTheLine', 'Remark|2 rows of its pixels are cut, only of letters that reach below the line (g, j, p); a number loses nothing', '|')]
    [TestCase('NameAsCaption', 'Total|has room for 9 px: 4 rows', '|')]
    [TestCase('FixedText', 'Fixed|the text ''Angabe'' is 13 px high and has room for 9 px', '|')]
    [TestCase('CodeFillsTheEdit', 'BesideFilled|lie under Filled (TEdit', '|')]
    [TestCase('CodeHidesTheEdit', 'BesideHidden|', '|')]
    [TestCase('DeepOverlap', 'DeepUpper|', '|')]
    [TestCase('DataUnderAButton', 'Data1|46 x 5 px of the place for its data lie under OverData1 (TButton', '|')]
    [TestCase('DataBesideAButton', 'Data2|', '|')]
    [TestCase('DataOverALabel', 'UnderData|of the text ''Angabe'' lie under Data3 (TDBText', '|')]
    [TestCase('ClearDataOverALabel', 'UnderClear|', '|')]
    procedure Said(const pControl, pSaid: string);
    /// <summary>Nine buttons lie 14 pixels over nine check boxes, one more lies 10 pixels over one: all ten are reported.</summary>
    [Test] procedure EqualPairsAreAllReported;
    /// <summary>Why nothing is said about a control stands in the report.</summary>
    /// <param name="pControl">The control.</param>
    /// <param name="pWhy">The reason.</param>
    [TestCase('Size', 'SizeByCode|code sets its size', '|')]
    [TestCase('Handed', 'Handed|code hands it to a routine or puts it into a list', '|')]
    [TestCase('Deep', 'DeepUpper|it covers more of another control than a strip at its edge: two that are shown in turn, or one that lies there on purpose', '|')]
    [TestCase('Hidden', 'Hidden|Hidden: code shows or hides it', '|')]
    procedure Why(const pControl, pWhy: string);
    /// <summary>The JSON names every control of a reason, the text only the first five.</summary>
    [Test] procedure JsonNamesThemAll;
    /// <summary>The report says how many texts it measured, how many only in height and how many not, in the text and in the JSON.</summary>
    [Test] procedure TextsAreCounted;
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
  PAIRS = 9;
  BIGS = 7;

function Control(const pName, pClass, pValues: string; pLeft, pTop, pWidth, pHeight: Integer): string;
begin
  Result:= Format('  object %s: %s' + EOL + '    Left = %d' + EOL + '    Top = %d' + EOL + '    Width = %d' + EOL + '    Height = %d' + EOL, [pName, pClass, pLeft, pTop, pWidth, pHeight]);
  for var Value in pValues.Split([';'], TStringSplitOptions.ExcludeEmpty) do
    Result:= Result + '    ' + Value + EOL;
  Result:= Result + '  end' + EOL;
end;

procedure TDLTV311RecallTest.SetupFixture;
const
  FIXED = 'AutoSize = False;';
  HEAD = 'object OldForm: TOldForm' + EOL + '  Left = 0' + EOL + '  Top = 0' + EOL + '  ClientHeight = 500' + EOL + '  ClientWidth = 700' + EOL + '  Font.Height = -11' + EOL + '  Font.Name = ''Tahoma''' + EOL +
    '  Font.Style = []' + EOL + '  PixelsPerInch = 96' + EOL + '  TextHeight = 13' + EOL;
  SOURCE = 'unit uOld;' + EOL + 'interface' + EOL + 'uses Controls, Forms, StdCtrls;' + EOL + 'type' + EOL + '  TOldForm = class(TForm)' + EOL + '    TextByCode, TextFits, WideByCode, SizeByCode, Handed: TLabel;' + EOL +
    '    Filled, Hidden: TEdit;' + EOL + '    procedure Arrange;' + EOL + '  end;' + EOL + 'implementation' + EOL + 'procedure TOldForm.Arrange;' + EOL + 'begin' + EOL + '  TextByCode.Caption:= ''Betrag'';' + EOL +
    '  TextFits.Caption:= ''Betrag'';' + EOL + '  WideByCode.Caption:= ''x'';' + EOL + '  SizeByCode.Height:= 20;' + EOL + '  (FindComponent(Name) as TLabel).Caption:= Name;' + EOL + '  Translate(Handed);' + EOL + '  Filled.Text:= '''';' + EOL + '  Hidden.Visible:= False;' + EOL +
    'end;' + EOL + 'end.' + EOL;
begin
  FWork:= TDLWorkDir.New(AREA);
  var Form:= HEAD + Control('TextByCode', 'TLabel', FIXED + 'Caption = ''Angabe''', 8, 8, 100, 9) + Control('TextFits', 'TLabel', FIXED + 'Caption = ''Angabe''', 8, 30, 100, 13) +
    Control('WideByCode', 'TLabel', FIXED + 'Caption = ''Angabe des Betrags''', 8, 50, 20, 13) + Control('SizeByCode', 'TLabel', FIXED + 'Caption = ''Angabe''', 8, 70, 100, 9) +
    Control('Handed', 'TLabel', FIXED + 'Caption = ''Angabe''', 8, 90, 100, 9) + Control('Amount', 'TLabel', FIXED + 'Caption = ''0,00''', 8, 110, 100, 9) +
    Control('Count', 'TLabel', FIXED + 'Caption = ''125''', 120, 110, 60, 11) + Control('Remark', 'TLabel', FIXED + 'Caption = ''Remark''', 120, 130, 60, 11) +
    Control('Total', 'TLabel', FIXED + 'Caption = ''Total''', 8, 130, 100, 9) + Control('Fixed', 'TLabel', FIXED + 'Caption = ''Angabe''', 8, 150, 100, 9) +
    Control('BesideFilled', 'TLabel', 'Caption = ''Angabe des Betrags''', 8, 180, 40, 13) + Control('Filled', 'TEdit', '', 60, 176, 80, 21) +
    Control('BesideHidden', 'TLabel', 'Caption = ''Angabe des Betrags''', 8, 210, 40, 13) + Control('Hidden', 'TEdit', '', 60, 206, 80, 21) +
    Control('DeepLower', 'TEdit', FIXED, 8, 240, 80, 40) + Control('DeepUpper', 'TEdit', FIXED, 20, 250, 80, 40) +
    Control('Data1', 'TDBText', '', 8, 300, 54, 15) + Control('OverData1', 'TButton', '', 16, 308, 57, 25) + Control('Data2', 'TDBText', '', 8, 340, 54, 30) + Control('OverData2', 'TButton', '', 16, 356, 57, 25) +
    Control('UnderData', 'TLabel', 'Caption = ''Angabe''', 8, 400, 36, 13) + Control('Data3', 'TDBText', '', 24, 398, 54, 15) +
    Control('UnderClear', 'TLabel', 'Caption = ''Angabe''', 8, 430, 36, 13) + Control('Data4', 'TDBText', 'Transparent = True', 24, 428, 54, 15);
  for var I:= 0 to PAIRS do
    Form:= Form + Control('Check' + I.ToString, 'TCheckBox', 'Caption = ''Alle Angaben des Kunden''', 300, 8 + 40 * I, 140, 17) +
      Control('Upper' + I.ToString, 'TButton', 'Caption = ''...''', if I < PAIRS then 426 else 430, 4 + 40 * I, 60, 25);
  var Code:= SOURCE;
  var Big: TArray<string>:= nil;
  for var I:= 0 to BIGS - 1 do
  begin
    Big:= Big + [Control('Big' + I.ToString, 'TLabel', FIXED + 'Caption = ''Angabe'';Font.Name = ''Font of nobody'';ParentFont = False', 520, 8 + 20 * I, 60, 18)];
    Code:= Code.Replace('SizeByCode, Handed: TLabel', Format('Big%d, SizeByCode, Handed: TLabel', [I]));
  end;
  Form:= Form + string.Join('', Big);
  TFile.WriteAllText(TPath.Combine(FWork, 'uOld.dfm'), Form.Replace('Alle Angaben des Kunden', 'Alle Angaben des neuen Kunden') + 'end' + EOL);
  TFile.WriteAllText(TPath.Combine(FWork, 'uOld.pas'), Code);
  var Db:= TPath.Combine(FWork, 'old.sqlite');
  TDLProcess.Run(TDLPaths.EngineExe, ['index', FWork, '--db', Db, '--library-db', 'none'], FWork);
  FJson:= TDLProcess.Run(TDLPaths.EngineExe, ['form-check', '--db', Db, '--library-db', 'none', '--json'], FWork).StdOut;
  FText:= TDLProcess.Run(TDLPaths.EngineExe, ['form-check', '--db', Db, '--library-db', 'none'], FWork).StdOut;
end;

procedure TDLTV311RecallTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

{ The messages about texts and overlaps whose first control is this one. }
function MessagesOf(const pJson, pControl: string): string;
begin
  Result:= '';
  var Doc:= TJSONObject.ParseJSONValue(pJson);
  try
    Assert.IsTrue(Doc is TJSONObject, pJson);
    for var Item in TJSONObject(Doc).FindValue('forms[0].findings') as TJSONArray do
      if Item.GetValue<string>('message').StartsWith(pControl) then
        Result:= Result + Item.GetValue<string>('message') + EOL;
  finally
    Doc.Free;
  end;
end;

procedure TDLTV311RecallTest.Said(const pControl, pSaid: string);
begin
  var Text:= MessagesOf(FJson, pControl + ' (');
  if pSaid = '' then
    Assert.AreEqual('', Text)
  else
    Assert.Contains(Text, pSaid);
end;

procedure TDLTV311RecallTest.EqualPairsAreAllReported;
begin
  for var I:= 0 to PAIRS do
    Assert.Contains(MessagesOf(FJson, Format('Upper%d (', [I])), Format('covers a strip of %d x', [if I < PAIRS then 14 else 10]));
end;

procedure TDLTV311RecallTest.Why(const pControl, pWhy: string);
begin
  var Named:= False;
  for var Line in FText.Split([EOL]) do
    if Line.Contains(pControl) then
    begin
      var Silent: Boolean:= Line.Contains('not judged: ') and Line.EndsWith(': ' + pWhy);
      var Possible: Boolean:= Line.Contains('possible, look yourself: ') and Line.EndsWith('Not certain: ' + pWhy + '.');
      Named:= Named or Silent or Possible;
    end;
  Assert.IsTrue(Named, FText);
end;

procedure TDLTV311RecallTest.JsonNamesThemAll;
begin
  Assert.Contains(FText, 'Big0, Big1, Big2, Big3, Big4 and 2 more: font Font of nobody is not installed on this machine');
  Assert.Contains(FJson, 'Big0, Big1, Big2, Big3, Big4, Big5, Big6: font Font of nobody is not installed on this machine');
end;

procedure TDLTV311RecallTest.TextsAreCounted;
begin
  { By height: TextByCode, WideByCode, Amount, Total, Count, Remark, four data fields and four edits. Not: SizeByCode, seven with a font that is not there, Handed, and the captions '...' of
    the ten buttons. The rest wholly: Fixed, TextFits (the text that code gives it is known), four labels beside or under something, ten check boxes. }
  var Doc:= TJSONObject.ParseJSONValue(FJson);
  try
    Assert.AreEqual<Integer>(16, Doc.GetValue<Integer>('texts.measured'));
    Assert.AreEqual<Integer>(14, Doc.GetValue<Integer>('texts.height_only'));
    Assert.AreEqual<Integer>(19, Doc.GetValue<Integer>('texts.not_measured'));
  finally
    Doc.Free;
  end;
  Assert.Contains(FText, 'texts: 16 measured, 14 compared in height only (data, or a text the program sets), 19 not measured (');
  Assert.Contains(FText, '7: font Font of nobody is not installed on this machine');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV311RecallTest);

end.