unit DLT.V312forms.Decided;

/// <summary>Form Check reads in the code what the user sees: which text a label gets, and whether two controls are visible at the same time.
/// A place is then a finding or none; it stays a possible one only when the code does not tell.</summary>
/// <remarks>The form and its unit are written by the test. Every label is of Tahoma 8. Category v312forms.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>One form, one control for every way of the code.</summary>
  [TestFixture]
  [Category('v312forms')]
  TDLTV312DecidedTest = class
  strict private
    FWork: string;
    FFound: string;
    FPossible: string;
    FCovered: string;
  public
    /// <summary>Writes the project, indexes it and asks form-check once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Removes the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>What Form Check says about a control: found, possible or none, and a part of the message.</summary>
    [Test]
    [TestCase('NumberFits', 'lblFits|none|', '|')]
    [TestCase('NumberNeverFits', 'lblTiny|found|The text is set in line', '|')]
    [TestCase('NumberMayFit', 'lblThree|possible|', '|')]
    [TestCase('AllTextsFit', 'lblUnit|none|', '|')]
    [TestCase('OneTextTooLong', 'lblLong|found|''A long text of the program''', '|')]
    [TestCase('ConstantTooLong', 'lblConst|found|''The name of the customer''', '|')]
    [TestCase('PartNotKnown', 'lblPlan|found|it is longer still', '|')]
    [TestCase('TextNotKnown', 'lblOpen|possible|', '|')]
    [TestCase('FloatFits', 'lblFloat|none|', '|')]
    [TestCase('TextOfAnOtherControl', 'lblShort|none|', '|')]
    [TestCase('TextOfAnotherForm', 'lblMine|none|', '|')]
    [TestCase('TextOfAFormNotKnown', 'lblWhose|possible|', '|')]
    [TestCase('NumberThatStays', 'lblSum|found|''000000.00''', '|')]
    [TestCase('TimeOfDay', 'lblClock|possible|', '|')]
    [TestCase('LineOfSigns', 'lblLine|possible|', '|')]
    [TestCase('NobodySeesIt', 'Label31|none|', '|')]
    [TestCase('NobodyKnowsIt', 'Label24|found|''Label24''', '|')]
    [TestCase('FoundByName', 'Label25|possible|', '|')]
    [TestCase('NotFoundByName', 'StaticText7|found|''StaticText7''', '|')]
    [TestCase('CopiedLabel', 'lblCopy|none|', '|')]
    [TestCase('Binding', 'lblBound|possible|', '|')]
    [TestCase('NeverTogether', 'lblTurnA|none|', '|')]
    [TestCase('NotAndAnd', 'lblTurnB|none|', '|')]
    [TestCase('OtherNumber', 'lblTurnC|none|', '|')]
    [TestCase('InOneBlock', 'lblTurnD|none|', '|')]
    [TestCase('SameCondition', 'lblSame|found|under btnSame', '|')]
    [TestCase('OtherAlwaysThere', 'lblOften|found|under btnOften', '|')]
    [TestCase('OtherCondition', 'lblOther|possible|', '|')]
    [TestCase('TwoBlocks', 'lblBlocks|possible|', '|')]
    [TestCase('Or', 'lblOr|possible|', '|')]
    [TestCase('OnlyHidden', 'lblGone|possible|', '|')]
    [TestCase('WithSomethingElse', 'lblWith|found|under btnWith', '|')]
    [TestCase('WithItsPlace', 'lblMoved|possible|', '|')]
    [TestCase('TextOfCodeMeets', 'lblReach|found|''Customer number''', '|')]
    [TestCase('TextOfCodeFits', 'lblHold|none|', '|')]
    [TestCase('MemoHidesLines', 'memHint|found|so 4 lines are not seen', '|')]
    [TestCase('MemoGetsText', 'memLog|possible|', '|')]
    [TestCase('RowsTooLow', 'grdLow|found|rows of 10 px', '|')]
    [TestCase('RowsSetInCode', 'grdCode|possible|', '|')]
    [TestCase('AlignedLabelOfAnOldSize', 'lblTop|none|', '|')]
    [TestCase('AlignedLabelTooLong', 'lblTopLong|found|are cut', '|')]
    [TestCase('AlignedLabelInItsMargins', 'lblInMargins|found|rows of its pixels are cut', '|')]
    [TestCase('AlignedLabelInPadding', 'lblInPadding|found|rows of its pixels are cut', '|')]
    [TestCase('AlignedLabelWithRoom', 'lblSmallMargins|none|', '|')]
    procedure Said(const pControl, pKind, pText: string);
    /// <summary>dfm-controls-same-place names a label that lies wholly under a panel, also when its text is a place holder.</summary>
    /// <param name="pControl">The label.</param>
    [TestCase('Label', 'Label31')]
    [TestCase('Gap', 'lblHole')]
    [TestCase('Number', 'lblSumUnder')]
    procedure IsCovered(const pControl: string);
    /// <summary>dfm-label-overlap runs without being asked for; the rules about cut texts and about controls on one place wait for it.</summary>
    /// <param name="pRule">The rule.</param>
    /// <param name="pIsOn">Is it on by default?</param>
    [TestCase('LabelOverlap', 'dfm-label-overlap,True')]
    [TestCase('TextCut', 'dfm-text-cut,False')]
    [TestCase('CaptionCut', 'dfm-caption-cut,False')]
    [TestCase('SamePlace', 'dfm-controls-same-place,False')]
    procedure Runs(const pRule: string; pIsOn: Boolean);
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  System.SysUtils,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir;

const
  AREA = 'v312decided';
  EOL = #13#10;
  ROW = 30;
  LOW_PANEL = 30;

{ ---------- the project ---------- }

type
  TForms = record
    Body, Fields: string;
    Top: Integer;
    procedure Add(const pName, pClass, pCaption: string; pLeft, pWidth, pHeight: Integer; pFixed: Boolean);
    { a label of fixed size, alone in its row }
    procedure Fixed(const pName, pCaption: string; pWidth: Integer);
    { a label of about 90 pixels and a button that starts at 60 }
    procedure Pair(const pEnd: string; const pCaption: string = 'Customer number');
    { a control with other lines instead of a caption }
    procedure Other(const pName, pClass: string; const pLines: TArray<string>; pHeight: Integer = LOW_PANEL);
  end;

procedure TForms.Add(const pName, pClass, pCaption: string; pLeft, pWidth, pHeight: Integer; pFixed: Boolean);
begin
  Body:= Body + Format('  object %s: %s', [pName, pClass]) + EOL + Format('    Left = %d', [pLeft]) + EOL + Format('    Top = %d', [Top]) + EOL + Format('    Width = %d', [pWidth]) + EOL +
    Format('    Height = %d', [pHeight]) + EOL + (if pFixed then '    AutoSize = False' + EOL else '') + Format('    Caption = ''%s''', [pCaption]) + EOL + '  end' + EOL;
  Fields:= Fields + Format('    %s: %s;', [pName, pClass]) + EOL;
end;

procedure TForms.Fixed(const pName, pCaption: string; pWidth: Integer);
begin
  Add(pName, 'TLabel', pCaption, 8, pWidth, 13, True);
  Inc(Top, ROW);
end;

procedure TForms.Pair(const pEnd, pCaption: string);
begin
  Add('lbl' + pEnd, 'TLabel', pCaption, 8, 80, 13, False);
  Add('btn' + pEnd, 'TButton', 'OK', 60, 75, 25, False);
  Inc(Top, ROW);
end;

procedure TForms.Other(const pName, pClass: string; const pLines: TArray<string>; pHeight: Integer = LOW_PANEL);
begin
  Body:= Body + Format('  object %s: %s'#13#10'    Left = 200'#13#10'    Top = %d'#13#10'    Width = 180'#13#10'    Height = %d', [pName, pClass, Top, pHeight]) + EOL + '    ' + string.Join(EOL + '    ', pLines) + EOL + '  end' + EOL;
  Fields:= Fields + Format('    %s: %s;', [pName, pClass]) + EOL;
  Inc(Top, ROW + ROW + pHeight - LOW_PANEL);
end;

procedure WriteForm(const pFolder, pName: string; const pForm: TForms; const pCode: string);
begin
  TFile.WriteAllText(TPath.Combine(pFolder, 'u' + pName + '.dfm'), Format('object %s: T%0:s', [pName]) + EOL + '  Left = 0' + EOL + '  Top = 0' + EOL + '  ClientHeight = 1200' + EOL + '  ClientWidth = 600' + EOL +
    '  Font.Charset = DEFAULT_CHARSET' + EOL + '  Font.Height = -11' + EOL + '  Font.Name = ''Tahoma''' + EOL + '  Font.Style = []' + EOL + '  PixelsPerInch = 96' + EOL + '  TextHeight = 13' + EOL + pForm.Body + 'end' + EOL);
  TFile.WriteAllText(TPath.Combine(pFolder, 'u' + pName + '.pas'), Format('unit u%s;', [pName]) + EOL + 'interface' + EOL + 'uses Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.Grids, System.SysUtils, System.Classes;' + EOL + 'type' + EOL +
    Format('  T%s = class(TForm)', [pName]) + EOL + pForm.Fields + '    procedure Arrange(Kind: Integer; Ready: Boolean);' + EOL + '  end;' + EOL + 'implementation' + EOL + 'const' + EOL +
    '  NAME_OF_CUSTOMER = ''The name of the customer'';' + EOL + Format('procedure T%s.Arrange(Kind: Integer; Ready: Boolean);', [pName]) + EOL + 'begin' + EOL + pCode + 'end;' + EOL + 'end.' + EOL);
end;

const
  CODE =
    '  lblFits.Caption:= IntToStr(Kind);' + EOL +
    '  lblTiny.Caption:= IntToStr(Kind);' + EOL +
    '  lblThree.Caption:= IntToStr(Kind);' + EOL +
    '  if Ready then lblUnit.Caption:= ''mm'' else lblUnit.Caption:= ''in'';' + EOL +
    '  lblLong.Caption:= ''ok'';' + EOL +
    '  lblLong.Caption:= ''A long text of the program'';' + EOL +
    '  lblConst.Caption:= NAME_OF_CUSTOMER;' + EOL +
    '  lblPlan.Caption:= Format(''Plan %s of the year %d'', [Name, Kind]);' + EOL +
    '  lblOpen.Caption:= Name;' + EOL +
    '  lblFloat.Caption:= FormatFloat(''0.00'', Kind) + '' kg'';' + EOL +
    '  lblCopy.Caption:= ''Go'';' + EOL +
    '  lblShort.Caption:= ''''; { lblShort.Caption:= ''a long text in a comment'' }' + EOL +
    '  lblTurnA.Visible:= Kind = 1;' + EOL +
    '  btnTurnA.Visible:= Kind <> 1;' + EOL +
    '  lblTurnB.Visible:= (not Ready) and (Kind > 3);' + EOL +
    '  btnTurnB.Visible:= Ready;' + EOL +
    '  lblTurnC.Visible:= Kind = 1;' + EOL +
    '  btnTurnC.Visible:= (Kind = 2) and Ready;' + EOL +
    '  if Ready then begin' + EOL +
    '    lblTurnD.Visible:= True;' + EOL +
    '    btnTurnD.Visible:= False;' + EOL +
    '  end' + EOL +
    '  else begin' + EOL +
    '    lblTurnD.Hide;' + EOL +
    '    btnTurnD.Show;' + EOL +
    '  end;' + EOL +
    '  lblSame.Visible:= (Kind = 1);' + EOL +
    '  btnSame.Visible:= Kind=1;' + EOL +
    '  lblOften.Visible:= Kind = 1;' + EOL +
    '  lblOther.Visible:= Kind > 1;' + EOL +
    '  btnOther.Visible:= Ready;' + EOL +
    '  if Ready then begin lblBlocks.Visible:= True; end;' + EOL +
    '  if Kind = 2 then begin btnBlocks.Visible:= False; end;' + EOL +
    '  lblOr.Visible:= (Kind = 1) or Ready;' + EOL +
    '  btnOr.Visible:= not Ready;' + EOL +
    '  lblGone.Visible:= False;' + EOL +
    '  with btnWith do begin' + EOL +
    '    Cursor:= crHandPoint;' + EOL +
    '    if Ready then begin Tag:= 3; end;' + EOL +
    '  end;' + EOL +
    '  btnMoved.Tag:= 1;' + EOL +
    '  with btnMoved do Left:= 300;' + EOL +
    '  lblReach.Caption:= ''Customer number'';' + EOL +
    '  memHint.Tag:= 2;' + EOL +
    '  memLog.Lines.Add(''One line more'');' + EOL +
    '  grdCode.DefaultRowHeight:= Kind;' + EOL +
    '  Names.lblMine.Caption:= ''A long text of the program'';' + EOL +
    '  Someone.lblWhose.Caption:= ''A long text of the program'';' + EOL +
    '  lblTop.Caption:= ''0.00'';' + EOL +
    '  lblTopLong.Caption:= ''A long text of the program that no panel of this width can show'';' + EOL +
    '  lblHold.Caption:= ''Name'';' + EOL;

procedure TDLTV312DecidedTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New(AREA);
  var App:= TPath.Combine(FWork, 'app');
  TDirectory.CreateDirectory(App);
  TDirectory.Copy(TDLPaths.Repo('tests\lint-project\visualrealign\lib'), TPath.Combine(FWork, 'lib'));
  var Main:= Default(TForms);
  Main.Fixed('lblFits', 'lblFits', 33);
  Main.Fixed('lblTiny', 'lblTiny', 3);
  Main.Fixed('lblThree', 'lblThree', 20);
  Main.Fixed('lblUnit', 'lblUnit', 20);
  Main.Fixed('lblLong', 'Unit', 60);
  Main.Fixed('lblConst', 'lblConst', 60);
  Main.Fixed('lblPlan', 'lblPlan', 60);
  Main.Fixed('lblOpen', 'lblOpen', 20);
  Main.Fixed('lblFloat', 'lblFloat', 65);
  Main.Fixed('lblShort', 'lblShort', 20);
  Main.Fixed('lblSum', '000000.00', 20);
  Main.Fixed('lblClock', '00:00:00', 20);
  Main.Fixed('lblLine', '---------------', 20);
  Main.Fixed('lblMine', 'Mine', 30);
  Main.Fixed('lblWhose', 'lblWhose', 20);
  Main.Fixed('lblCopy', 'lblShort', 20);
  Main.Fixed('Label24', 'Label24', 20);
  { wholly under a panel }
  Main.Add('Label31', 'TLabel', 'Label31', 8, 20, 13, True);
  Main.Add('pnlOver', 'TPanel', '', 0, 100, 20, False);
  Inc(Main.Top, ROW);
  Main.Add('lblHole', 'TLabel', 'Rest   Ppk=', 8, 40, 13, True);
  Main.Add('pnlHole', 'TPanel', '', 0, 100, 20, False);
  Inc(Main.Top, ROW);
  Main.Add('lblSumUnder', 'TLabel', '12:30', 8, 40, 13, True);
  Main.Add('pnlSum', 'TPanel', '', 0, 100, 20, False);
  Inc(Main.Top, ROW);
  Main.Fixed('lblBound', '{Binding of the customer}', 20);
  for var Name in ['TurnA', 'TurnB', 'TurnC', 'TurnD', 'Same', 'Often', 'Other', 'Blocks', 'Or', 'Gone', 'With', 'Moved'] do
    Main.Pair(Name);
  Main.Pair('Reach', 'lblReach and more');
  Main.Pair('Hold', 'lblHold and more');
  for var Name in ['memHint', 'memLog'] do
    Main.Other(Name, 'TMemo', ['Lines.Strings = (', '  ''One''', '  ''Two''', '  ''Three''', '  ''Four''', '  ''Five''', '  ''Six'')', 'ReadOnly = True']);
  for var Name in ['grdLow', 'grdCode'] do
    Main.Other(Name, 'TStringGrid', ['DefaultRowHeight = 10']);
  { labels on a page that was never opened: the width in the file is that of a text and not that of the panel }
  { the panel is 67 px high: 37 px are left between the margins, the text needs 45 px }
  for var Name in ['lblInMargins', 'lblInPadding', 'lblSmallMargins'] do
  begin
    var Lines: TArray<string>:= nil;
    if Name = 'lblInPadding' then
      Lines:= Lines + ['Padding.Top = 15', 'Padding.Bottom = 15'];
    Lines:= Lines + ['object ' + Name + ': TLabel', '  Left = 0', '  Top = 15', '  Width = 300', '  Height = 37', '  Align = alLeft', '  Caption = ''Proposal Preview''', '  Layout = tlCenter', '  Font.Height = -32',
      '  Font.Name = ''Segoe UI''', '  Font.Style = [fsBold]', '  ParentFont = False'];
    if Name <> 'lblInPadding' then
      Lines:= Lines + ['  AlignWithMargins = True'];
    if Name = 'lblInMargins' then
      Lines:= Lines + ['  Margins.Top = 15', '  Margins.Bottom = 15'];
    Main.Other('pnl' + Name, 'TPanel', Lines + ['end'], 67);
    Main.Fields:= Main.Fields + Format('    %s: TLabel;', [Name]) + EOL;
  end;
  for var Name in ['lblTop', 'lblTopLong'] do
  begin
    Main.Other('pnl' + Name, 'TPanel', ['object ' + Name + ': TLabel', '  Left = 0', '  Top = 0', '  Width = 4', '  Height = 13', '  Align = alTop', 'end']);
    Main.Fields:= Main.Fields + Format('    %s: TLabel;', [Name]) + EOL;
  end;
  WriteForm(App, 'Main', Main, CODE);
  var Names:= Default(TForms);
  Names.Fixed('Label25', 'Label25', 20);
  Names.Add('StaticText7', 'TStaticText', 'StaticText7', 8, 20, 17, True);
  WriteForm(App, 'Names', Names, '  (FindComponent(''Label'' + IntToStr(Kind)) as TLabel).Caption:= Name;' + EOL + '  if Components[Kind] is TDataModule then Tag:= 1;' + EOL);
  TFile.WriteAllText(TPath.Combine(FWork, 'empty.json'), '{}');
  for var Project in TArray<string>.Create('lib', 'app') do
    TDLProcess.Run(TDLPaths.EngineExe, ['index', TPath.Combine(FWork, Project), '--db', TPath.Combine(FWork, Project + '.sqlite')], FWork);
  var Answer:= TDLProcess.Run(TDLPaths.EngineExe, ['form-check', '--db', TPath.Combine(FWork, 'app.sqlite'), '--library-db', TPath.Combine(FWork, 'lib.sqlite'), '--json'], FWork);
  var Doc:= TJSONObject.ParseJSONValue(Answer.StdOut);
  try
    Assert.IsTrue(Doc is TJSONObject, Answer.StdOut + Answer.StdErr);
    for var Form in TJSONObject(Doc).GetValue<TJSONArray>('forms') do
    begin
      for var Item in Form.GetValue<TJSONArray>('findings') do
        if Item.GetValue<string>('rule', '').StartsWith('dfm-text-cut') or Item.GetValue<string>('rule', '').StartsWith('dfm-label-overlap') then
          FFound:= FFound + Item.GetValue<string>('control', '') + ' ' + Item.GetValue<string>('message', '') + EOL
        else if Item.GetValue<string>('rule', '') = 'dfm-controls-same-place' then
          FCovered:= FCovered + Item.GetValue<string>('control', '') + ' ' + Item.GetValue<string>('message', '') + EOL;
      for var Item in Form.GetValue<TJSONArray>('possible') do
        if Item.GetValue<string>('rule', '').StartsWith('dfm-text-cut') or Item.GetValue<string>('rule', '').StartsWith('dfm-label-overlap') then
          FPossible:= FPossible + Item.GetValue<string>('control', '') + ' ' + Item.GetValue<string>('message', '') + EOL;
    end;
  finally
    Doc.Free;
  end;
end;

procedure TDLTV312DecidedTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

{ The line about a control; '' = there is none. }
function LineOf(const pText, pControl: string): string;
begin
  Result:= '';
  for var Line in pText.Split([EOL]) do
    if Line.StartsWith(pControl + ' ') then
      Exit(Line);
end;

procedure TDLTV312DecidedTest.Said(const pControl, pKind, pText: string);
begin
  var Found:= LineOf(FFound, pControl);
  var Possible:= LineOf(FPossible, pControl);
  var Kind:= if Found <> '' then 'found' else if Possible <> '' then 'possible' else 'none';
  Assert.AreEqual(pKind, Kind, Found + Possible);
  if pText <> '' then
    Assert.Contains(Found + Possible, pText);
end;

procedure TDLTV312DecidedTest.IsCovered(const pControl: string);
begin
  Assert.Contains(LineOf(FCovered, pControl), 'lies wholly under');
end;

procedure TDLTV312DecidedTest.Runs(const pRule: string; pIsOn: Boolean);
begin
  var Answer:= TDLProcess.Run(TDLPaths.EngineExe, ['rules', '--json'], FWork).StdOut;
  var Row:= TRegEx.Match(Answer, '"id":\s*"' + pRule + '"[^{}]*?"default_enabled":\s*(true|false)');
  Assert.IsTrue(Row.Success, pRule + ' is not listed');
  Assert.AreEqual(pIsOn, SameText(Row.Groups[1].Value, 'true'), pRule);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV312DecidedTest);

end.