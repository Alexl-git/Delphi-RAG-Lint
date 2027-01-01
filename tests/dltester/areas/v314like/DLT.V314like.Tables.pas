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
    procedure Fails(const pRun: TDLRunResult; pExitCode: Integer; const pWhy: string);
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

procedure TDLV314LikeTablesTest.Fails(const pRun: TDLRunResult; pExitCode: Integer; const pWhy: string);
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
  Assert.Contains(VR.Both, '8 changes, 0 blocked, 8 unchecked');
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
  Assert.Contains(VR.Both, '0 unchecked');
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

initialization
  TDUnitX.RegisterTestFixture(TDLV314LikeTablesTest);

end.
