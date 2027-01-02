unit DLT.V314like.Tables;

/// <summary>2.20: `repo setup-like` between datasets that name no table: the user names it with --table, or the field names of the
/// two datasets are the match. Every run says what the match rests on.</summary>
/// <remarks>Forms of tests\fixtures\fieldrepo\mem320. Category v314like.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Engine;

type
  /// <summary>Datasets without a table.</summary>
  [TestFixture]
  [Category('v314like')]
  TDLV314LikeTablesTest = class
  strict private
    FDir: string;
    function Path(const pFile: string): string;
    function TextOf(const pFile: string): string;
    procedure Change(const pFile, pOld, pNew: string);
    function Like(const pMore: array of string): TDLRunResult;
    function Named: TDLRunResult;
    procedure AddCalc;
    class procedure Fails(const pRun: TDLRunResult; pExitCode: Integer; const pWhy: string); static;
  public
    /// <summary>A copy of the forms.</summary>
    [Setup] procedure Setup;
    /// <summary>Drops the work folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Neither dataset names a table: the plan rests on the field names, says how many of how many, and no change is
    /// ticked; --apply writes nothing.</summary>
    [Test] procedure T1_FieldNamesOnly;
    /// <summary>The changes of such a plan can be chosen: the code comes over with the names of the target.</summary>
    [Test] procedure T2_FieldNamesChosen;
    /// <summary>The user names the table of both datasets: the changes are ticked and written.</summary>
    [Test] procedure T3_TableNamed;
    /// <summary>One dataset is on a table, the other names none: refused with the option to add; with it the plan is made.</summary>
    [Test] procedure T4_OneTableKnown;
    /// <summary>A table that contradicts the form, a dataset that is not part of the run, a value without a dataset.</summary>
    [Test] procedure T5_WrongTable;
    /// <summary>No field name in common, or no persistent field: nothing to match by.</summary>
    [Test] procedure T6_NothingInCommon;
    /// <summary>Without --to-dataset the best match by field names is taken; two equally good ones are refused with both named.</summary>
    [Test] procedure T7_TargetFound;
    /// <summary>A dataset the user names stays his choice; the plan names the other one that fits as well.</summary>
    [Test] procedure T8_RivalNamed;
    /// <summary>The JSON states the match, and --list the table and the field names of each dataset.</summary>
    [Test] procedure T9_Json;
    /// <summary>A name without a counterpart blocks the change in a plan by field names too.</summary>
    [Test] procedure T10_BlockedToo;
    /// <summary>A `with` over the field of the event as a class of Data.DB: what its body names is known, and the code comes over.</summary>
    [Test] procedure W1_WithOverTheField;
    /// <summary>Every other `with`, and a parameter whose standard name is a member of the field: the code stays where it is.</summary>
    [Test]
    [TestCase('other', 'with tvMemA do|Sender', '|')]
    [TestCase('two', 'with Sender as TIntegerField, tvMemA do|Sender', '|')]
    [TestCase('class', 'with Sender as TStrangeField do|Sender', '|')]
    procedure W2_OtherWith(const pWith, pSender: string);
    /// <summary>A parameter under another name would get the name of a member of the field.</summary>
    [Test] procedure W3_ParameterHidden;
    /// <summary>A calculated field whose OnCalcFields is blocked is not ticked, its note names the event, and what needs the field is not
    /// ticked either.</summary>
    [Test] procedure C1_CalcFieldStaysEmpty;
    /// <summary>With OnCalcFields free the calculated field is ticked and has no such note.</summary>
    [Test] procedure C2_CalcFieldFilled;
    /// <summary>Without a grid the code gets the name of the target dataset too.</summary>
    /// <summary>A member of a helper whose unit the target does not use: the code would not compile there, so it is not ticked.</summary>
    [Test] procedure M1_MemberOfHelper;
    /// <summary>The index finds the helpers of other units.</summary>
    [Test] procedure M2_MemberFromIndex;
    [Test] procedure G1_DatasetNameWithoutGrid;
    /// <summary>The code of an event of the dataset itself gets the name of the target dataset, with a grid and without one.</summary>
    [Test]
    [TestCase('grid', 'tvMemB')]
    [TestCase('none', 'none')]
    procedure G2_DatasetEvent(const pView: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Paths,
  DLT.WorkDir;

const
  NL = #13#10;
  FORM_A = 'uMemA.dfm';
  FORM_B = 'uMemB.dfm';
  UNIT_A = 'uMemA.pas';
  UNIT_B = 'uMemB.pas';
  BY_NAMES = 'match  field names only: 3 of the 5 fields of memA are in memB, which has 4; 1 of them has another class';
  STATED = '  object memA: TFDMemTable' + NL;
  OPEN_TEXT = 'if memBSTATUS.AsInteger + memBQTY.AsInteger = 0 then';

procedure TDLV314LikeTablesTest.Setup;
begin
  FDir := TDLWorkDir.New('v314tab');
  TDirectory.Copy(TDLPaths.Repo('tests\fixtures\fieldrepo\mem320'), FDir);
end;

procedure TDLV314LikeTablesTest.TearDown;
begin
  TDLWorkDir.Drop(FDir);
end;

function TDLV314LikeTablesTest.Path(const pFile: string): string;
begin
  Result := TPath.Combine(FDir, pFile);
end;

function TDLV314LikeTablesTest.TextOf(const pFile: string): string;
begin
  Result := TFile.ReadAllText(Path(pFile), TEncoding.ANSI);
end;

procedure TDLV314LikeTablesTest.Change(const pFile, pOld, pNew: string);
begin
  Assert.Contains(TextOf(pFile), pOld, 'the text to change');
  TFile.WriteAllText(Path(pFile), TextOf(pFile).Replace(pOld, pNew), TEncoding.ANSI);
end;

{ uMemB like memA of uMemA; pMore names the target. }
function TDLV314LikeTablesTest.Like(const pMore: array of string): TDLRunResult;
var
  VArgs: TArray<string>;
  VArg: string;
begin
  VArgs := ['repo', 'setup-like', '--from', FORM_A, '--dataset', 'memA', '--to', FORM_B];
  for VArg in pMore do
    VArgs := VArgs + [VArg];
  Result := TDLEngine.Run(VArgs, FDir);
end;

class procedure TDLV314LikeTablesTest.Fails(const pRun: TDLRunResult; pExitCode: Integer; const pWhy: string);
begin
  Assert.AreEqual<Integer>(pExitCode, pRun.ExitCode, pRun.Both);
  Assert.Contains(pRun.Both, pWhy);
end;

procedure TDLV314LikeTablesTest.T1_FieldNamesOnly;
var
  VR: TDLRunResult;
  VForm, VUnit: string;
begin
  VForm := TextOf(FORM_B);
  VUnit := TextOf(UNIT_B);
  VR := Like(['--to-dataset', 'memB']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.Contains(VR.Both, 'table  -' + NL);
  Assert.Contains(VR.Both, BY_NAMES);
  Assert.Contains(VR.Both, 'memBSTATUS OnGetText:');
  Assert.Contains(VR.Both, '7 changes, 0 blocked, 7 unchecked');
  VR := Like(['--to-dataset', 'memB', '--apply']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.Contains(VR.Both, 'applied: 0 changes');
  Assert.AreEqual(VForm, TextOf(FORM_B));
  Assert.AreEqual(VUnit, TextOf(UNIT_B));
end;

{ The # plan line and the word all. }
function SelectAll(const pPlan: string): string;
var
  VLine: string;
begin
  Result := '';
  for VLine in pPlan.Split([NL]) do
    if VLine.StartsWith('# plan ') then
      Result := VLine + NL + 'all' + NL;
end;

procedure TDLV314LikeTablesTest.T2_FieldNamesChosen;
var
  VR: TDLRunResult;
begin
  TFile.WriteAllText(Path('chosen.txt'), SelectAll(Like(['--to-dataset', 'memB']).StdOut));
  VR := Like(['--to-dataset', 'memB', '--select', 'chosen.txt']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.Contains(TextOf(UNIT_B), OPEN_TEXT);
  Assert.Contains(TextOf(UNIT_B), 'DisplayTexts[tvMemBQTY.Index] = ''0''');
  Assert.Contains(TextOf(FORM_B), 'OnGetText = memBSTATUSGetText');
  Assert.DoesNotContain(TextOf(UNIT_B), 'FIELD_NAMES', 'the name that stands for no table');
  Assert.DoesNotContain(TextOf(FORM_B), 'TableName');
end;

procedure TDLV314LikeTablesTest.T3_TableNamed;
var
  VR: TDLRunResult;
begin
  VR := Like(['--to-dataset', 'memB', '--table', 'memA=PARTS', '--table', 'memB=parts', '--apply']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.Contains(VR.Both, 'table  PARTS' + NL);
  Assert.Contains(VR.Both, 'match  table PARTS: memA as named with --table, memB as named with --table');
  Assert.Contains(VR.Both, '0 blocked, 1 unchecked', 'the order of the fields');
  Assert.Contains(TextOf(UNIT_B), OPEN_TEXT);
  Assert.DoesNotContain(TextOf(FORM_B), 'TableName', 'the form does not get the table');
end;

procedure TDLV314LikeTablesTest.T4_OneTableKnown;
var
  VR: TDLRunResult;
begin
  Change(FORM_A, STATED, STATED + '    UpdateOptions.UpdateTableName = ''PARTS''' + NL);
  Fails(Like(['--to-dataset', 'memB', '--apply']), 1,
    'memB of uMemB.dfm names no table; memA is on table PARTS: if memB holds rows of it, add --table memB=PARTS');
  VR := Like(['--to-dataset', 'memB', '--table', 'memB=PARTS']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.Contains(VR.Both, 'match  table PARTS: memA as its form states, memB as named with --table');
end;

procedure TDLV314LikeTablesTest.T5_WrongTable;
begin
  Fails(Like(['--to-dataset', 'memB', '--table', 'memX=PARTS']), 1, '--table names memX, which is no dataset of this run (memA, memB)');
  Fails(Like(['--to-dataset', 'memB', '--table', 'PARTS']), 2, '--table');
  Fails(Like(['--to-dataset', 'memB', '--table', 'memA=PARTS', '--table', 'memB=ORDERS']), 1, 'memA is on table PARTS and memB on table ORDERS');
  Change(FORM_A, STATED, STATED + '    UpdateOptions.UpdateTableName = ''PARTS''' + NL);
  Fails(Like(['--to-dataset', 'memB', '--table', 'memA=ORDERS', '--table', 'memB=ORDERS']), 1, 'memA of uMemA.dfm is on table PARTS, not on ORDERS');
end;

procedure TDLV314LikeTablesTest.T6_NothingInCommon;
begin
  Fails(Like(['--to-dataset', 'memEmpty']), 1, 'memEmpty of uMemB.dfm has no persistent fields');
  Change(FORM_B, 'FieldName = ''RID''', 'FieldName = ''KEY''');
  Fails(Like(['--to-dataset', 'memC']), 1, 'no field name of memA is in memC');
end;

procedure TDLV314LikeTablesTest.T7_TargetFound;
var
  VR: TDLRunResult;
begin
  VR := Like([]);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.Contains(VR.Both, 'set up uMemB.dfm memB');
  Assert.Contains(VR.Both, BY_NAMES);
  Change(FORM_B, '  object memEmpty: TFDMemTable' + NL, '  object memEmpty: TFDMemTable' + NL + '    object memEmptyRID: TIntegerField' + NL +
    '      FieldName = ''RID''' + NL + '    end' + NL + '    object memEmptySTATUS: TIntegerField' + NL + '      FieldName = ''STATUS''' + NL + '    end' + NL +
    '    object memEmptyNAME: TStringField' + NL + '      FieldName = ''NAME''' + NL + '    end' + NL + '    object memEmptyOWN: TStringField' + NL +
    '      FieldName = ''OWN''' + NL + '    end' + NL);
  Fails(Like([]), 1, 'memB and memEmpty of uMemB.dfm fit memA equally well (3 of 5 field names): name one with --to-dataset');
end;

procedure TDLV314LikeTablesTest.T8_RivalNamed;
var
  VR: TDLRunResult;
begin
  Change(FORM_B, '  object memC: TFDMemTable' + NL, '  object memC: TFDMemTable' + NL + '    object memCQTY: TStringField' + NL + '      FieldName = ''QTY''' + NL +
    '    end' + NL + '    object memCNAME: TStringField' + NL + '      FieldName = ''NAME''' + NL + '    end' + NL);
  VR := Like(['--to-dataset', 'memB']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.Contains(VR.Both, BY_NAMES + '; memC fits as well');
end;

procedure TDLV314LikeTablesTest.T9_Json;
var
  VRoot: TJSONValue;
begin
  VRoot := TJSONObject.ParseJSONValue(Like(['--to-dataset', 'memB', '--json']).StdOut);
  try
    Assert.IsNotNull(VRoot);
    Assert.AreEqual('', VRoot.GetValue<string>('table'));
    Assert.AreEqual('field-names', VRoot.GetValue<string>('match.basis'));
    Assert.StartsWith('field names only: 3 of the 5', VRoot.GetValue<string>('match.text'));
    Assert.AreEqual<Integer>(3, VRoot.GetValue<Integer>('match.common'));
  finally
    VRoot.Free;
  end;
  Change(FORM_A, STATED, STATED + '    UpdateOptions.UpdateTableName = ''PARTS''' + NL);
  VRoot := TJSONObject.ParseJSONValue(TDLEngine.Run(['repo', 'setup-like', '--list', '--to', FORM_A, '--json'], FDir).StdOut);
  try
    Assert.IsNotNull(VRoot);
    Assert.AreEqual('PARTS', VRoot.GetValue<string>('datasets[0].table'));
    Assert.AreEqual('STATUS', VRoot.GetValue<string>('datasets[0].fieldNames[1]'));
  finally
    VRoot.Free;
  end;
end;

procedure TDLV314LikeTablesTest.T10_BlockedToo;
var
  VR: TDLRunResult;
begin
  Change(UNIT_A, 'memASTATUS.AsInteger + memAQTY', 'grd.Tag + memAQTY');
  Change(UNIT_A, 'DisplayTexts[tvMemAQTY.Index]', 'DisplayTexts[lvl.Index]');
  VR := Like(['--to-dataset', 'memB', '--table', 'memA=PARTS', '--table', 'memB=PARTS']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.DoesNotContain(VR.Both, '0 blocked, 0 unchecked', 'code with a component of the source form');
end;

{ Both datasets on PARTS. }
function TDLV314LikeTablesTest.Named: TDLRunResult;
begin
  Result := Like(['--to-dataset', 'memB', '--table', 'memA=PARTS', '--table', 'memB=PARTS']);
  Assert.AreEqual<Integer>(0, Result.ExitCode, Result.Both);
end;

const
  OLD_BODY = '  if memASTATUS.AsInteger + memAQTY.AsInteger = 0 then' + NL + '    Text := ''Open'';' + NL;

procedure TDLV314LikeTablesTest.W1_WithOverTheField;
var
  VR: TDLRunResult;
  VHead: string;
begin
  for VHead in ['with Sender as TIntegerField do', 'with TIntegerField(Sender) do', 'with Sender do', 'with (Sender as TIntegerField) do'] do
  begin
    TearDown;
    Setup;
    Change(UNIT_A, OLD_BODY, '  ' + VHead + NL + '    if (AsInteger + memAQTY.AsInteger = 0) and not DataSet.Eof then' + NL + '      Text := DisplayName;' + NL);
    VR := Named;
    Assert.DoesNotContain(VR.Both, 'a with statement', VHead);
    Assert.Contains(VR.Both, 'memBSTATUS OnGetText:', VHead);
    Assert.DoesNotContain(VR.Both, 'not checked, declared in neither form', VHead);
    VR := Like(['--to-dataset', 'memB', '--table', 'memA=PARTS', '--table', 'memB=PARTS', '--apply']);
    Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
    Assert.Contains(TextOf(UNIT_B), VHead);
    Assert.Contains(TextOf(UNIT_B), 'if (AsInteger + memBQTY.AsInteger = 0) and not DataSet.Eof then');
  end;
end;

procedure TDLV314LikeTablesTest.W2_OtherWith(const pWith, pSender: string);
var
  VR: TDLRunResult;
begin
  Change(UNIT_A, OLD_BODY, '  ' + pWith + NL + '    if Tag = 0 then' + NL + '      ' + pSender + '.Tag := 1;' + NL);
  VR := Named;
  Assert.Contains(VR.Both, 'a with statement');
  Assert.DoesNotContain(VR.Both, 'memBSTATUS OnGetText:');
end;

procedure TDLV314LikeTablesTest.W3_ParameterHidden;
const
  HEAD = 'memASTATUSGetText(Sender: TField; var Text: string';
  OTHER = 'memASTATUSGetText(Sender: TField; var aText: string';
begin
  Change(UNIT_A, HEAD, OTHER);
  Change(UNIT_A, OLD_BODY, '  with Sender as TIntegerField do' + NL + '    aText := DisplayName;' + NL);
  Assert.Contains(Named.Both, 'a with statement');
end;

{ A calculated field TWICE in memA, shown by the grid. }
procedure TDLV314LikeTablesTest.AddCalc;
begin
  Change(FORM_A, '  object memA: TFDMemTable' + NL, '  object memA: TFDMemTable' + NL + '    OnCalcFields = memACalcFields' + NL + '    object memATWICE: TIntegerField' + NL +
    '      FieldKind = fkCalculated' + NL + '      FieldName = ''TWICE''' + NL + '      Calculated = True' + NL + '    end' + NL);
  Change(FORM_A, '      object tvMemAQTY: TcxGridDBColumn' + NL, '      object tvMemATWICE: TcxGridDBColumn' + NL + '        DataBinding.FieldName = ''TWICE''' + NL +
    '      end' + NL + '      object tvMemAQTY: TcxGridDBColumn' + NL);
  Change(UNIT_A, '    memARID: TIntegerField;' + NL, '    memATWICE: TIntegerField;' + NL + '    memARID: TIntegerField;' + NL + '    tvMemATWICE: TcxGridDBColumn;' + NL);
  Change(UNIT_A, '    procedure memASTATUSGetText', '    procedure memACalcFields(DataSet: TDataSet);' + NL + '    procedure memASTATUSGetText');
  Change(UNIT_A, '{$R *.dfm}' + NL, '{$R *.dfm}' + NL + NL + 'procedure TfrmMemA.memACalcFields(DataSet: TDataSet);' + NL + 'begin' + NL +
    '  memATWICE.AsInteger := 2 * memAQTY.AsInteger;' + NL + 'end;' + NL);
end;

procedure TDLV314LikeTablesTest.C1_CalcFieldStaysEmpty;
var
  VR: TDLRunResult;
begin
  AddCalc;
  Change(FORM_B, '  object memB: TFDMemTable' + NL, '  object memB: TFDMemTable' + NL + '    OnCalcFields = memBCalcFields' + NL);
  Change(UNIT_B, '    lvl: TcxGridLevel;' + NL, '    lvl: TcxGridLevel;' + NL + '    procedure memBCalcFields(DataSet: TDataSet);' + NL);
  Change(UNIT_B, '{$R *.dfm}' + NL, '{$R *.dfm}' + NL + NL + 'procedure TfrmMemB.memBCalcFields(DataSet: TDataSet);' + NL + 'begin' + NL + '  Tag := 1;' + NL + 'end;' + NL);
  VR := Named;
  Assert.IsMatch('memBTWICE: [^\r\n]*fkCalculated[^\r\n]*\r?\n  \(unchecked\)\r?\n  note: the field stays empty: change \d+, the OnCalcFields of memB that computes it, is blocked',
    VR.Both);
  Assert.IsMatch('\(unchecked\)\r?\n  note: change \d+ is not ticked', VR.Both, 'the column of the field');
  VR := Like(['--to-dataset', 'memB', '--table', 'memA=PARTS', '--table', 'memB=PARTS', '--apply']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.DoesNotContain(TextOf(FORM_B), 'TWICE');
end;

procedure TDLV314LikeTablesTest.C2_CalcFieldFilled;
var
  VR: TDLRunResult;
begin
  AddCalc;
  VR := Named;
  Assert.DoesNotContain(VR.Both, 'stays empty');
  Assert.Contains(VR.Both, '0 blocked, 1 unchecked');
end;

procedure TDLV314LikeTablesTest.G1_DatasetNameWithoutGrid;
var
  VR: TDLRunResult;
begin
  Change(UNIT_A, 'memASTATUS.AsInteger + memAQTY', 'memA.RecordCount + memAQTY');
  VR := Like(['--to-dataset', 'memB', '--table', 'memA=PARTS', '--table', 'memB=PARTS', '--view', 'none', '--apply']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.Contains(TextOf(UNIT_B), 'if memB.RecordCount + memBQTY.AsInteger = 0 then');
end;

procedure TDLV314LikeTablesTest.G2_DatasetEvent(const pView: string);
var
  VR: TDLRunResult;
  VArgs: TArray<string>;
begin
  Change(FORM_A, STATED, STATED + '    AfterOpen = memAAfterOpen' + NL);
  Change(UNIT_A, '    procedure memASTATUSGetText', '    procedure memAAfterOpen(DataSet: TDataSet);' + NL + '    procedure memASTATUSGetText');
  Change(UNIT_A, '{$R *.dfm}' + NL, '{$R *.dfm}' + NL + NL + 'procedure TfrmMemA.memAAfterOpen(DataSet: TDataSet);' + NL + 'begin' + NL +
    '  Tag := memA.RecordCount + memAQTY.AsInteger;' + NL + 'end;' + NL);
  VArgs := ['--to-dataset', 'memB', '--table', 'memA=PARTS', '--table', 'memB=PARTS'];
  if pView = 'none' then
    VArgs := VArgs + ['--view', 'none']
  else
    VArgs := VArgs + ['--to-view', pView];
  TFile.WriteAllText(Path('chosen.txt'), SelectAll(Like(VArgs).StdOut)); // events of a dataset are never ticked
  VR := Like(VArgs + ['--select', 'chosen.txt']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.Contains(TextOf(UNIT_B), 'Tag := memB.RecordCount + memBQTY.AsInteger;');
end;

procedure TDLV314LikeTablesTest.M1_MemberOfHelper;
const
  NOTE = 'not checked, declared in neither form: IsDigit (System.Character)';
var
  VR: TDLRunResult;
begin
  Change(UNIT_A, OLD_BODY, '  if Text.Chars[0].IsDigit then' + NL + '    Text := ''Open'';' + NL);
  Assert.DoesNotContain(Named.Both, 'IsDigit', 'control: the source does not use the unit, so it is a member of something else');
  Change(UNIT_A, 'Vcl.Forms,', 'Vcl.Forms, System.Character, Vcl.Dialogs,');
  VR := Named;
  Assert.IsMatch('memBSTATUS OnGetText: [^\r\n]*\r?\n  \(unchecked\)', VR.Both);
  Assert.Contains(VR.Both, NOTE);
  Change(UNIT_B, 'Vcl.Forms,', 'Vcl.Forms, System.Character,');
  Assert.DoesNotContain(Named.Both, NOTE);
end;

procedure TDLV314LikeTablesTest.M2_MemberFromIndex;
var
  VR: TDLRunResult;
begin
  TDirectory.CreateDirectory(Path('lib'));
  TFile.WriteAllText(Path('lib\uTextHelp.pas'), 'unit uTextHelp;' + NL + 'interface' + NL + 'type' + NL + '  TTextHelp = record helper for string' + NL +
    '    function Twice: string;' + NL + '  end;' + NL + 'implementation' + NL + 'function TTextHelp.Twice: string;' + NL + 'begin' + NL + '  Result := Self + Self;' + NL +
    'end;' + NL + 'end.' + NL);
  VR := TDLEngine.Run(['index', 'lib', '--db', 'lib.sqlite'], FDir);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Change(UNIT_A, OLD_BODY, '  Text := Text.Twice;' + NL);
  Change(UNIT_A, 'Vcl.Forms,', 'Vcl.Forms, uTextHelp,');
  VR := Like(['--to-dataset', 'memB', '--table', 'memA=PARTS', '--table', 'memB=PARTS', '--library-db', 'lib.sqlite']);
  Assert.Contains(VR.Both, 'not checked, declared in neither form: Twice (uTextHelp)');
  Assert.DoesNotContain(Named.Both, 'Twice', 'control: without an index nobody knows');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV314LikeTablesTest);

end.
