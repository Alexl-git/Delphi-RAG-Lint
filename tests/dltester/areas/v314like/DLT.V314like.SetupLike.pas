unit DLT.V314like.SetupLike;

/// <summary>2.14: `repo setup-like`: one dataset and its grid set up like another one, as one plan, one Apply and one undo.</summary>
/// <remarks>Spec: docs\wiki\repo-setup-like.md. Fixture tests\fixtures\fieldrepo\like314: uSrc has the dataset qA with fields, events, calculated
/// fields and the grid tvqA with columns in an order of its own, and qB with fields only; uNew has the empty dataset qN; the SQL of qP
/// in uPart returns two columns. Category v314like.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Engine;

type
  /// <summary>The command over copies of the fixture forms.</summary>
  [TestFixture]
  [Category('v314like')]
  TDLV314LikeTest = class
  strict private
    FDir: string;
    function Path(const pFile: string): string;
    function TextOf(const pFile: string): string;
    procedure Change(const pFile, pOld, pNew: string);
    function Like(const pTo, pToDataset: string; const pMore: array of string): TDLRunResult;
    function Undo(const pTo: string): TDLRunResult;
    function Fields(const pPlan, pPart: string): string;
    procedure Refused(const pRun: TDLRunResult; const pWhy: string);
    procedure MakeRepository;
    procedure ColumnCode(const pCode: string);
    procedure ViewCode(const pCode: string);
    procedure NotWritten(const pUnit, pState, pWhy: string);
  public
    /// <summary>A copy of the forms.</summary>
    [Setup] procedure Setup;
    /// <summary>Drops the work folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Without --apply: the whole plan with its plan id, no file changed or made.</summary>
    [Test] procedure P1_PlanWritesNothing;
    /// <summary>--json: one document; each change has a part and the ids of the changes it needs.</summary>
    [Test] procedure P2_PlanAsJson;
    /// <summary>--apply on an empty dataset: fields in the order of the source with captions, formats, classes and Visible; columns in
    /// the order of the source grid with its own captions and widths; field events, OnCalcFields and the draw event of a column.</summary>
    [Test] procedure A1_ApplyOnAnEmptyDataset;
    /// <summary>A second run finds nothing to do.</summary>
    [Test] procedure A2_SecondRunIsEmpty;
    /// <summary>2.20: an editor that no item of the target uses is counted as blocked in the first run as in the second; the column is made.</summary>
    [Test] procedure A5_LeftOutEditorIsCountedTwice;
    /// <summary>The code of the calculated fields stands in an order in which each is computed before it is read.</summary>
    [Test] procedure A3_CalcOrder;
    /// <summary>--apply with --dry-run writes nothing.</summary>
    [Test] procedure A4_DryRunWins;
    /// <summary>Another dataset of the same form: its fields get the properties, Visible = False too; the source dataset stays as it
    /// is.</summary>
    [Test] procedure S1_SameForm;
    /// <summary>--undo gives both files their old bytes; a second one is refused.</summary>
    [Test] procedure U1_Undo;
    /// <summary>--undo is refused when a file was changed after the run; nothing is written.</summary>
    [Test] procedure U2_UndoAfterAnEdit;
    /// <summary>--select writes the chosen changes only; what they need must be chosen too; another plan id is refused.</summary>
    [Test] procedure C1_Select;
    /// <summary>What the SQL of the target does not return is blocked with the reason, and with it what needs it; the rest is written.</summary>
    [Test] procedure B1_SqlReturnsLess;
    /// <summary>Columns in another order are put in the order of the source; fields in another order only when the change is chosen.</summary>
    [Test] procedure O1_Order;
    /// <summary>A handler written by hand in the target stays, with the reason in the plan.</summary>
    [Test] procedure H1_OwnHandlerStays;
    /// <summary>Refused with the reason, nothing written: the same dataset twice, a dataset or view that is not there, a source without
    /// fields, two tables, two grids on one dataset, an inherited form.</summary>
    [Test] procedure R1_Refusals;
    /// <summary>--view none leaves the grid alone.</summary>
    [Test] procedure R2_WithoutGrid;
    /// <summary>--list names the datasets of a form with the number of fields and the grids; a project without a repository is no
    /// error.</summary>
    [Test] procedure L1_ListAndProjectWithoutRepository;
    /// <summary>With a repository: it is not changed, and what it holds about captions from elsewhere does not matter.</summary>
    [Test] procedure D1_RepositoryIsOnlyRead;
    /// <summary>A repository of an older version works and keeps its version.</summary>
    [Test] procedure D2_OlderRepository;
    /// <summary>2.19: a column event that names columns of the source grid gets those of the target with the same field, also behind Self, the
    /// variable of the form and a cast; strings, comments, longer names and a local variable of that name stay.</summary>
    [Test] procedure N1_ColumnNamesInColumnCode;
    /// <summary>2.19: the event of the view too, with the view, the fields and the dataset.</summary>
    [Test] procedure N2_ColumnNamesInViewCode;
    /// <summary>2.19: a column without a counterpart (the SQL of the target lacks its field) blocks the event of a column and of the view; the
    /// message names it.</summary>
    [Test] procedure N3_NoCounterpart;
    /// <summary>2.19: two columns of the target show the field: which one is meant is not clear, blocked with the name.</summary>
    [Test] procedure N4_TwoCounterparts;
    /// <summary>2.19: another component or method of the source form in the code of a column blocks the change.</summary>
    [Test] procedure N5_OtherNamesOfTheSourceForm;
    /// <summary>2.19: a name of a unit both forms use is no doubt; without that unit in the target the change is unchecked and names it.</summary>
    [Test] procedure N6_NamesOfUsedUnits;
    /// <summary>2.19: on one form the event of the second grid names the columns of the second grid, a field event too.</summary>
    [Test] procedure N7_SameForm;
    /// <summary>2.19: an event needs the change that brings a column its code names.</summary>
    [Test] procedure N8_SelectNeedsTheColumn;
    /// <summary>2.19: the code of a field that uses a unit the target does not use is unchecked and names it.</summary>
    [Test] procedure N9_FieldCodeOfAnotherUnit;
    /// <summary>2.19: --library-db tells which unit declares a name: known when the target uses that unit, else named in the note.</summary>
    [Test] procedure N10_LibraryIndex;
    /// <summary>2.19: a column without a field has a counterpart too, the one this run adds.</summary>
    [Test] procedure N11_ColumnWithoutField;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  System.JSON,
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.Schema,
  DLT.Paths,
  DLT.WorkDir;

const
  NL = #13#10;
  NEW_FORM = 'uNew.dfm';
  NEW_UNIT = 'uNew.pas';
  SOURCE_FORM = 'uSrc.dfm';
  FIELD_ORDER = 'ORDER_ID,CUSTOMER_ID,QTY,PRICE,STATUS,NOTE,CUST_NAME,AMOUNT,GROSS,REBATE';
  COLUMN_ORDER = 'QTY,ORDER_ID,AMOUNT,GROSS,REBATE,PRICE,CUST_NAME';
  SOURCE_UNIT = 'uSrc.pas';
  DRAW_STATEMENT = '    ACanvas.Font.Style := [];';
  DRAW_PARAMS = 'Sender: TcxCustomGridTableView; ACanvas: TcxCanvas; AViewInfo: TcxGridTableDataCellViewInfo; var ADone: Boolean';
  COLUMN_EVENT = ' tvqNPRICE OnCustomDrawCell:';
  VIEW_EVENT = ' tvqN OnCustomDrawCell:';

procedure TDLV314LikeTest.Setup;
begin
  FDir := TDLWorkDir.New('v314like');
  TDirectory.Copy(TDLPaths.Repo('tests\fixtures\fieldrepo\like314'), FDir);
end;

procedure TDLV314LikeTest.TearDown;
begin
  TDLWorkDir.Drop(FDir);
end;

function TDLV314LikeTest.Path(const pFile: string): string;
begin
  Result := TPath.Combine(FDir, pFile);
end;

function TDLV314LikeTest.TextOf(const pFile: string): string;
begin
  Result := TFile.ReadAllText(Path(pFile), TEncoding.ANSI);
end;

procedure TDLV314LikeTest.Change(const pFile, pOld, pNew: string);
begin
  Assert.Contains(TextOf(pFile), pOld, 'the text to change');
  TFile.WriteAllText(Path(pFile), TextOf(pFile).Replace(pOld, pNew), TEncoding.ANSI);
end;

{ Like qA of uSrc. }
function TDLV314LikeTest.Like(const pTo, pToDataset: string; const pMore: array of string): TDLRunResult;
var
  VArgs: TArray<string>;
  VArg: string;
begin
  VArgs := ['repo', 'setup-like', '--from', SOURCE_FORM, '--dataset', 'qA', '--to', pTo, '--to-dataset', pToDataset];
  for VArg in pMore do
    VArgs := VArgs + [VArg];
  Result := TDLEngine.Run(VArgs, FDir);
end;

function TDLV314LikeTest.Undo(const pTo: string): TDLRunResult;
begin
  Result := TDLEngine.Run(['repo', 'setup-like', '--undo', '--to', pTo], FDir);
end;

procedure TDLV314LikeTest.Refused(const pRun: TDLRunResult; const pWhy: string);
begin
  Assert.AreEqual<Integer>(1, pRun.ExitCode, pRun.Both);
  Assert.Contains(pRun.Both, pWhy);
end;

{ The field names behind each `pPart` of a form, in the order of the text. }
function TDLV314LikeTest.Fields(const pPlan, pPart: string): string;
var
  VLine: string;
begin
  Result := '';
  for VLine in pPlan.Split([NL]) do
    if Trim(VLine).StartsWith(pPart + ' = ''') then
      Result := Result + (if Result = '' then '' else ',') + Trim(VLine).Split([''''])[1];
end;

{ The object block of one component. }
function BlockOf(const pDfm, pComponent: string): string;
var
  VFirst, VEnd: Integer;
begin
  VFirst := pDfm.IndexOf('object ' + pComponent + ':');
  if VFirst < 0 then
    Exit('');
  VEnd := pDfm.IndexOf(' end' + NL, VFirst);
  Result := pDfm.Substring(VFirst, VEnd - VFirst);
end;

{ The id of the change with this text in front of its arrow. }
function IdOf(const pPlan, pText: string): string;
var
  VLine: string;
begin
  Result := '';
  for VLine in pPlan.Split([NL]) do
    if VLine.StartsWith('[') and VLine.Contains(pText) then
      Exit(VLine.Substring(1, VLine.IndexOf(']') - 1));
  Assert.Fail('no change with ' + pText + NL + pPlan);
end;

function PlanLine(const pPlan: string): string;
var
  VLine: string;
begin
  Result := '';
  for VLine in pPlan.Split([NL]) do
    if VLine.StartsWith('# plan ') then
      Exit(VLine);
end;

procedure TDLV314LikeTest.A5_LeftOutEditorIsCountedTwice;

  { the two lines about the editor, without the ids }
  function EditorLines(const pPlan: string): string;
  var
    VLine: string;
  begin
    Result := '';
    for VLine in pPlan.Split([NL]) do
      if VLine.StartsWith('[') and VLine.Contains('tvqNQTY Properties') then
        Result := Result + VLine.Substring(VLine.IndexOf(']')) + NL;
  end;

var
  VFirst, VSecond: string;
  VRun: TDLRunResult;
begin
  Change(SOURCE_FORM, '        DataBinding.FieldName = ''QTY''' + NL + '        Width = 50', '        DataBinding.FieldName = ''QTY''' + NL +
    '        PropertiesClassName = ''TcxSpinEditProperties''' + NL + '        Properties.MinValue = 1.000000000000000000' + NL + '        Width = 50');
  VRun := Like(NEW_FORM, 'qN', ['--apply']);
  Assert.AreEqual<Integer>(0, VRun.ExitCode, VRun.Both);
  VFirst := VRun.Both;
  Assert.Contains(VFirst, ', 2 blocked, 0 unchecked');
  Assert.Contains(BlockOf(TextOf(NEW_FORM), 'tvqNQTY'), 'Width = 50', 'the column itself is made');
  VSecond := Like(NEW_FORM, 'qN', []).Both;
  Assert.Contains(VSecond, ', 2 changes, 2 blocked, 0 unchecked');
  Assert.AreNotEqual('', EditorLines(VSecond), 'control');
  Assert.AreEqual(EditorLines(VSecond), EditorLines(VFirst));
end;

procedure TDLV314LikeTest.P1_PlanWritesNothing;
var
  VR: TDLRunResult;
  VForm, VUnit: string;
begin
  VForm := TextOf(NEW_FORM);
  VUnit := TextOf(NEW_UNIT);
  VR := Like(NEW_FORM, 'qN', []);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.Contains(VR.Both, 'table  ORDERS');
  Assert.Contains(VR.Both, 'like   uSrc.dfm qA, grid tvqA');
  Assert.Contains(VR.Both, 'set up uNew.dfm qN, grid tvqN');
  Assert.Contains(VR.Both, '21 changes, 0 blocked, 0 unchecked');
  Assert.Contains(VR.Both, 'note: caption ''Pieces'', width 50');
  Assert.Contains(VR.Both, 'qN has no persistent field yet');
  Assert.Contains(VR.Both, 'dry run: nothing written');
  Assert.IsTrue(PlanLine(VR.Both) <> '', 'plan id');
  Assert.AreEqual(VForm, TextOf(NEW_FORM));
  Assert.AreEqual(VUnit, TextOf(NEW_UNIT));
  Assert.AreEqual<Integer>(6, Length(TDirectory.GetFiles(FDir)), 'no new file');
end;

procedure TDLV314LikeTest.P2_PlanAsJson;
var
  VR: TDLRunResult;
  VRoot: TJSONValue;
  VRows, VChanges: TJSONArray;
  VRow: TJSONValue;
  VParts: string;
begin
  VR := Like(NEW_FORM, 'qN', ['--json']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  VRoot := TJSONObject.ParseJSONValue(VR.StdOut);
  try
    Assert.IsNotNull(VRoot, VR.StdOut);
    Assert.AreEqual('ORDERS', VRoot.GetValue<string>('table'));
    Assert.AreEqual('tvqN', VRoot.GetValue<string>('target.view'));
    Assert.AreEqual<Integer>(0, VRoot.GetValue<Integer>('applied'));
    VRows := VRoot.GetValue<TJSONArray>('rows');
    VChanges := VRoot.GetValue<TJSONArray>('changeSet.changes');
    Assert.AreEqual<Integer>(21, VRows.Count);
    Assert.AreEqual<Integer>(21, VChanges.Count);
    VParts := '';
    for VRow in VRows do
      VParts := VParts + VRow.GetValue<string>('part')[1];
    Assert.AreEqual('ffffffffffccccccceeeg', VParts);
    Assert.AreEqual<Integer>(3, VRows.Items[10].GetValue<Integer>('needs[0]'), 'the first column needs the field QTY');
  finally
    VRoot.Free;
  end;
end;

procedure TDLV314LikeTest.A1_ApplyOnAnEmptyDataset;
var
  VR: TDLRunResult;
  VForm, VUnit: string;
begin
  VR := Like(NEW_FORM, 'qN', ['--apply']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.Contains(VR.Both, 'applied: 21 changes');
  VForm := TextOf(NEW_FORM);
  VUnit := TextOf(NEW_UNIT);
  Assert.AreEqual(FIELD_ORDER, Fields(VForm, 'FieldName'));
  Assert.AreEqual(COLUMN_ORDER, Fields(VForm, 'DataBinding.FieldName'));
  Assert.Contains(BlockOf(VForm, 'qNPRICE'), 'DisplayLabel = ''Unit price''');
  Assert.Contains(BlockOf(VForm, 'qNPRICE'), 'DisplayFormat = ''#,##0.00''');
  Assert.Contains(BlockOf(VForm, 'qNPRICE'), 'Precision = 15');
  Assert.Contains(BlockOf(VForm, 'qNCUSTOMER_ID'), 'Visible = False');
  Assert.Contains(BlockOf(VForm, 'qNSTATUS'), ': TSmallintField');
  Assert.Contains(BlockOf(VForm, 'qNSTATUS'), 'OnGetText = qNSTATUSGetText');
  Assert.Contains(BlockOf(VForm, 'tvqNQTY'), 'Caption = ''Pieces''');
  Assert.Contains(BlockOf(VForm, 'tvqNQTY'), 'Width = 50');
  Assert.DoesNotContain(BlockOf(VForm, 'tvqNORDER_ID'), 'Caption');
  Assert.Contains(BlockOf(VForm, 'tvqNPRICE'), 'OnCustomDrawCell = tvqNPRICECustomDrawCell');
  Assert.Contains(VForm, 'OnCalcFields = qNCalcFields');
  Assert.Contains(VUnit, '    qNSTATUS: TSmallintField;');
  Assert.Contains(VUnit, 'if qNQTY.AsInteger < 0 then');
  Assert.Contains(VUnit, 'if qNPRICE.AsCurrency > 100 then');
  Assert.DoesNotContain(VUnit, 'qAQTY');
end;

procedure TDLV314LikeTest.A2_SecondRunIsEmpty;
var
  VR: TDLRunResult;
  VForm: string;
begin
  Like(NEW_FORM, 'qN', ['--apply']);
  VForm := TextOf(NEW_FORM);
  VR := Like(NEW_FORM, 'qN', ['--apply']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.Contains(VR.Both, ', 0 changes, 0 blocked, 0 unchecked');
  Assert.DoesNotContain(VR.Both, 'warning:');
  Assert.DoesNotContain(VR.Both, 'written:');
  Assert.AreEqual(VForm, TextOf(NEW_FORM));
end;

procedure TDLV314LikeTest.A3_CalcOrder;
var
  VUnit: string;
begin
  Like(NEW_FORM, 'qN', ['--apply']);
  VUnit := TextOf(NEW_UNIT);
  Assert.IsTrue(VUnit.Contains('qNGROSS.AsCurrency := '), 'control');
  Assert.IsTrue(VUnit.IndexOf('qNGROSS.AsCurrency := ') < VUnit.IndexOf('qNREBATE.AsCurrency := '), 'GROSS before REBATE');
  Assert.IsTrue(VUnit.IndexOf('qNREBATE.AsCurrency := ') < VUnit.IndexOf('qNAMOUNT.AsCurrency := '), 'REBATE before AMOUNT');
end;

procedure TDLV314LikeTest.A4_DryRunWins;
var
  VR: TDLRunResult;
  VForm: string;
begin
  VForm := TextOf(NEW_FORM);
  VR := Like(NEW_FORM, 'qN', ['--apply', '--dry-run']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.Contains(VR.Both, 'dry run: nothing written');
  Assert.AreEqual(VForm, TextOf(NEW_FORM));
end;

procedure TDLV314LikeTest.S1_SameForm;
var
  VR: TDLRunResult;
  VForm, VOld: string;
begin
  VOld := TextOf(SOURCE_FORM);
  VR := Like(SOURCE_FORM, 'qB', ['--apply']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  VForm := TextOf(SOURCE_FORM);
  Assert.Contains(BlockOf(VForm, 'qBNOTE'), 'DisplayLabel = ''Remark''');
  Assert.Contains(BlockOf(VForm, 'qBCUSTOMER_ID'), 'Visible = False');
  Assert.Contains(BlockOf(VForm, 'qBQTY'), 'OnValidate = qBQTYValidate');
  Assert.Contains(BlockOf(VForm, 'qBGROSS'), 'FieldKind = fkCalculated');
  Assert.AreEqual(COLUMN_ORDER + ',' + COLUMN_ORDER, Fields(VForm, 'DataBinding.FieldName'));
  Assert.AreEqual(VOld.Substring(0, VOld.IndexOf('object qB:')), VForm.Substring(0, VForm.IndexOf('object qB:')), 'the source dataset');
end;

procedure TDLV314LikeTest.U1_Undo;
var
  VForm, VUnit: string;
  VR: TDLRunResult;
begin
  VForm := TextOf(NEW_FORM);
  VUnit := TextOf(NEW_UNIT);
  Like(NEW_FORM, 'qN', ['--apply']);
  Assert.AreNotEqual(VForm, TextOf(NEW_FORM), 'control');
  VR := Undo(NEW_FORM);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.AreEqual(VForm, TextOf(NEW_FORM));
  Assert.AreEqual(VUnit, TextOf(NEW_UNIT));
  Refused(Undo(NEW_FORM), 'there is no run to take back');
end;

procedure TDLV314LikeTest.U2_UndoAfterAnEdit;
var
  VUnit: string;
begin
  Like(NEW_FORM, 'qN', ['--apply']);
  Change(NEW_FORM, 'Caption = ''New''', 'Caption = ''Edited''');
  VUnit := TextOf(NEW_UNIT);
  Refused(Undo(NEW_FORM), NEW_FORM);
  Assert.Contains(TextOf(NEW_FORM), 'Caption = ''Edited''');
  Assert.AreEqual(VUnit, TextOf(NEW_UNIT));
end;

procedure TDLV314LikeTest.C1_Select;
var
  VR: TDLRunResult;
  VPlan, VForm, VField, VColumn: string;
begin
  VForm := TextOf(NEW_FORM);
  VPlan := Like(NEW_FORM, 'qN', []).StdOut;
  VField := IdOf(VPlan, 'uNew.dfm qNQTY:');
  VColumn := IdOf(VPlan, 'uNew.dfm tvqNQTY:');
  TFile.WriteAllText(Path('pick.txt'), PlanLine(VPlan) + NL + VColumn + NL);
  VR := Like(NEW_FORM, 'qN', ['--select', 'pick.txt']);
  Refused(VR, 'change ' + VColumn + ' needs change ' + VField);
  Assert.AreEqual(VForm, TextOf(NEW_FORM), 'nothing written');
  TFile.WriteAllText(Path('pick.txt'), PlanLine(VPlan) + NL + VColumn + NL + VField + NL);
  VR := Like(NEW_FORM, 'qN', ['--select', 'pick.txt']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.Contains(VR.Both, 'applied: 2 changes');
  Assert.AreEqual('QTY', Fields(TextOf(NEW_FORM), 'FieldName'));
  Assert.AreEqual('QTY', Fields(TextOf(NEW_FORM), 'DataBinding.FieldName'));
  VR := Like(NEW_FORM, 'qN', ['--select', 'pick.txt']);
  Assert.AreEqual<Integer>(1, VR.ExitCode, 'the plan of before: ' + VR.Both);
end;

procedure TDLV314LikeTest.B1_SqlReturnsLess;
var
  VR: TDLRunResult;
begin
  VR := Like('uPart.dfm', 'qP', ['--apply']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.Contains(VR.Both, 'BLOCKED: the SQL does not return it');
  Assert.Contains(VR.Both, 'BLOCKED: it needs change ' + IdOf(VR.StdOut, 'uPart.dfm qPPRICE:') + ', which is blocked');
  Assert.AreEqual('ORDER_ID,QTY', Fields(TextOf('uPart.dfm'), 'FieldName'));
  Assert.AreEqual('QTY,ORDER_ID', Fields(TextOf('uPart.dfm'), 'DataBinding.FieldName'));
  Assert.Contains(BlockOf(TextOf('uPart.dfm'), 'qPORDER_ID'), 'DisplayLabel = ''Order no.''');
end;

procedure TDLV314LikeTest.O1_Order;
var
  VR: TDLRunResult;
  VForm, VMixed, VBlock: string;
begin
  Like(NEW_FORM, 'qN', ['--apply']);
  VForm := TextOf(NEW_FORM);
  { the first column and the first field behind the second ones }
  VBlock := '      ' + BlockOf(VForm, 'tvqNQTY') + ' end' + NL;
  VMixed := VForm.Replace(VBlock, '').Replace('      object tvqNAMOUNT:', VBlock + '      object tvqNAMOUNT:');
  VBlock := '    ' + BlockOf(VForm, 'qNORDER_ID') + ' end' + NL;
  VMixed := VMixed.Replace(VBlock, '').Replace('    object qNQTY:', VBlock + '    object qNQTY:');
  Assert.AreEqual<Integer>(Length(VForm), Length(VMixed), 'control: only moved');
  Assert.AreEqual('ORDER_ID,QTY,AMOUNT,GROSS,REBATE,PRICE,CUST_NAME', Fields(VMixed, 'DataBinding.FieldName'), 'control');
  TFile.WriteAllText(Path(NEW_FORM), VMixed, TEncoding.ANSI);
  VR := Like(NEW_FORM, 'qN', []);
  Assert.Contains(VR.Both, '2 changes, 0 blocked, 1 unchecked');
  Assert.Contains(VR.Both, 'Fields[0]');
  TFile.WriteAllText(Path('pick.txt'), PlanLine(VR.StdOut) + NL + '1' + NL + '2' + NL);
  VR := Like(NEW_FORM, 'qN', ['--select', 'pick.txt']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.AreEqual(VForm, TextOf(NEW_FORM));
end;

procedure TDLV314LikeTest.H1_OwnHandlerStays;
const
  OWN = '  ShowMessage(''mine'');';
var
  VR: TDLRunResult;
begin
  Change(NEW_FORM, '  object qN: TFDQuery' + NL, '  object qN: TFDQuery' + NL + '    OnCalcFields = qNCalcFields' + NL);
  Change(NEW_UNIT, '    lvlqN: TcxGridLevel;' + NL, '    lvlqN: TcxGridLevel;' + NL + '    procedure qNCalcFields(DataSet: TDataSet);' + NL);
  Change(NEW_UNIT, '{$R *.dfm}' + NL, '{$R *.dfm}' + NL + NL + 'procedure TfrmNew.qNCalcFields(DataSet: TDataSet);' + NL + 'begin' + NL + OWN + NL + 'end;' + NL);
  VR := Like(NEW_FORM, 'qN', ['--apply']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.Contains(VR.Both, 'qNCalcFields');
  Assert.Contains(TextOf(NEW_UNIT), OWN);
  Assert.DoesNotContain(TextOf(NEW_UNIT), 'qNGROSS.AsCurrency := ');
  Assert.Contains(TextOf(NEW_UNIT), 'if qNQTY.AsInteger < 0 then');
end;

procedure TDLV314LikeTest.R1_Refusals;
const
  SECOND_GRID = '  object tvqC: TcxGridDBTableView' + NL + '    DataController.DataSource = dsqN' + NL + '  end' + NL;
var
  VForm: string;
begin
  VForm := TextOf(NEW_FORM);
  Refused(Like(SOURCE_FORM, 'qA', ['--apply']), 'source and target are the same dataset');
  Refused(Like(NEW_FORM, 'qX', ['--apply']), 'uNew.dfm has no dataset qX');
  Refused(Like(NEW_FORM, 'qN', ['--to-view', 'tvqX', '--apply']), 'tvqX');
  Refused(TDLEngine.Run(['repo', 'setup-like', '--from', NEW_FORM, '--dataset', 'qN', '--to', SOURCE_FORM, '--to-dataset', 'qB', '--apply'], FDir),
    'qN of uNew.dfm has no persistent fields');
  Assert.AreEqual<Integer>(2, TDLEngine.Run(['repo', 'setup-like', '--to', NEW_FORM], FDir).ExitCode, 'usage');
  Assert.AreEqual(VForm, TextOf(NEW_FORM), 'nothing written');
  Change(NEW_FORM, '  object lvlqN', SECOND_GRID + '  object lvlqN');
  Refused(Like(NEW_FORM, 'qN', ['--apply']), 'is shown by 2 grids of uNew.dfm (tvqN, tvqC)');
  Assert.AreEqual<Integer>(0, Like(NEW_FORM, 'qN', ['--to-view', 'tvqN']).ExitCode, 'a named view is clear');
  TFile.WriteAllText(Path(NEW_FORM), VForm.Replace('UpdateTableName = ''ORDERS''', 'UpdateTableName = ''INVOICES''').Replace('FROM ORDERS', 'FROM INVOICES'),
    TEncoding.ANSI);
  Refused(Like(NEW_FORM, 'qN', ['--apply']), 'qA is on table ORDERS and qN on table INVOICES');
  TFile.WriteAllText(Path(NEW_FORM), VForm.Replace('object frmNew:', 'inherited frmNew:'), TEncoding.ANSI);
  Refused(Like(NEW_FORM, 'qN', ['--apply']), 'is an inherited form');
end;

procedure TDLV314LikeTest.R2_WithoutGrid;
var
  VR: TDLRunResult;
begin
  VR := Like(NEW_FORM, 'qN', ['--view', 'none', '--apply']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.AreEqual(FIELD_ORDER, Fields(TextOf(NEW_FORM), 'FieldName'));
  Assert.AreEqual('', Fields(TextOf(NEW_FORM), 'DataBinding.FieldName'));
end;

procedure TDLV314LikeTest.L1_ListAndProjectWithoutRepository;
var
  VR: TDLRunResult;
  VRoot: TJSONValue;
begin
  VR := TDLEngine.Run(['repo', 'setup-like', '--list', '--to', SOURCE_FORM], FDir);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.Contains(VR.StdOut, 'qryCust (TFDQuery), 0 fields, grids: -');
  Assert.Contains(VR.StdOut, 'qA (TFDQuery), 10 fields, grids: tvqA');
  VR := TDLEngine.Run(['repo', 'setup-like', '--list', '--to', SOURCE_FORM, '--json'], FDir);
  VRoot := TJSONObject.ParseJSONValue(VR.StdOut);
  try
    Assert.IsNotNull(VRoot, VR.StdOut);
    Assert.AreEqual('tvqB', VRoot.GetValue<string>('datasets[2].views[0]'));
    Assert.AreEqual<Integer>(6, VRoot.GetValue<Integer>('datasets[2].fields'));
  finally
    VRoot.Free;
  end;
  TFile.WriteAllText(Path('App.dproj'), '<Project/>');
  VR := Like(NEW_FORM, 'qN', ['--project', 'App.dproj']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.Contains(VR.Both, '21 changes');
end;

{ A repository with another caption for QTY. }
procedure TDLV314LikeTest.MakeRepository;
var
  VR: TDLRunResult;
begin
  TFile.Copy(TDLPaths.Repo('tests\fixtures\fieldrepo\flow3131\d.sql'), Path('d.sql'));
  TFile.WriteAllText(Path('uOld.dfm'), TextOf(SOURCE_FORM).Replace('''Quantity''', '''Elsewhere''').Replace('''Remark''', '''Old remark'''), TEncoding.ANSI);
  TFile.Copy(Path('uSrc.pas'), Path('uOld.pas'));
  VR := TDLEngine.Run(['repo', 'init', '--repo', 'r.sqlite'], FDir);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  VR := TDLEngine.Run(['repo', 'seed-fb', '--ddl', 'd.sql', '--apply', '--repo', 'r.sqlite'], FDir);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  VR := TDLEngine.Run(['repo', 'read-dfm', '--dfm', 'uOld.dfm', '--dataset', 'qA', '--direction', 'dfm-to-repo', '--apply', '--repo', 'r.sqlite'], FDir);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
end;

procedure TDLV314LikeTest.D1_RepositoryIsOnlyRead;
var
  VR: TDLRunResult;
  VOld: TBytes;
begin
  MakeRepository;
  VOld := TFile.ReadAllBytes(Path('r.sqlite'));
  VR := Like(NEW_FORM, 'qN', ['--repo', 'r.sqlite', '--apply']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.Contains(BlockOf(TextOf(NEW_FORM), 'qNQTY'), 'DisplayLabel = ''Quantity''');
  Assert.Contains(BlockOf(TextOf(NEW_FORM), 'qNNOTE'), 'DisplayLabel = ''Remark''');
  Assert.AreEqual(COLUMN_ORDER, Fields(TextOf(NEW_FORM), 'DataBinding.FieldName'));
  Assert.AreEqual<Integer>(Length(VOld), Length(TFile.ReadAllBytes(Path('r.sqlite'))));
  Assert.IsTrue(CompareMem(Pointer(VOld), Pointer(TFile.ReadAllBytes(Path('r.sqlite'))), Length(VOld)), 'the repository is unchanged');
  Refused(Like(NEW_FORM, 'qN', ['--repo', 'none.sqlite']), 'the repository does not exist');
end;

procedure TDLV314LikeTest.D2_OlderRepository;
const
  OLD_VERSION = 6; // before FIELD_PROPS
var
  VR: TDLRunResult;
  VConn: TFDConnection;
begin
  CreateRepository(Path('old.sqlite'), OLD_VERSION);
  VR := Like(NEW_FORM, 'qN', ['--repo', 'old.sqlite', '--apply']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.Contains(BlockOf(TextOf(NEW_FORM), 'qNPRICE'), 'Precision = 15');
  VConn := OpenRepository(Path('old.sqlite'), True);
  try
    Assert.AreEqual<Integer>(OLD_VERSION, RepoSchemaVersion(VConn));
  finally
    VConn.Free;
  end;
end;

{ More statements for the draw event of the column PRICE. }
procedure TDLV314LikeTest.ColumnCode(const pCode: string);
begin
  Change(SOURCE_UNIT, DRAW_STATEMENT, DRAW_STATEMENT + NL + pCode);
end;

{ The draw event of the view tvqA. }
procedure TDLV314LikeTest.ViewCode(const pCode: string);
begin
  Change(SOURCE_FORM, 'object tvqA: TcxGridDBTableView' + NL, 'object tvqA: TcxGridDBTableView' + NL + '      OnCustomDrawCell = tvqACustomDrawCell' + NL);
  Change(SOURCE_UNIT, '    procedure qACalcFields(DataSet: TDataSet);' + NL, '    procedure qACalcFields(DataSet: TDataSet);' + NL +
    '    procedure tvqACustomDrawCell(' + DRAW_PARAMS + ');' + NL);
  Change(SOURCE_UNIT, '{$R *.dfm}' + NL, '{$R *.dfm}' + NL + NL + 'procedure TfrmSrc.tvqACustomDrawCell(' + DRAW_PARAMS + ');' + NL + 'begin' + NL + pCode + NL +
    'end;' + NL);
end;

{ The lines of one change: its head and what stands under it. }
function ChangeText(const pPlan, pHead: string): string;
var
  VLine: string;
  VIsIn: Boolean;
begin
  Result := '';
  VIsIn := False;
  for VLine in pPlan.Split([NL]) do
  begin
    if VLine.StartsWith('[') or VLine.StartsWith('#') then
      VIsIn := VLine.Contains(pHead);
    if VIsIn then
      Result := Result + VLine + NL;
  end;
  Assert.IsTrue(Result <> '', 'no change with ' + pHead + NL + pPlan);
end;

{ The change stands in the plan with the reason, and --apply leaves the handler out. }
procedure TDLV314LikeTest.NotWritten(const pUnit, pState, pWhy: string);
var
  VR: TDLRunResult;
  VText: string;
begin
  VR := Like(NEW_FORM, 'qN', ['--apply']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  VText := ChangeText(VR.StdOut, pUnit);
  Assert.Contains(VText, pState);
  Assert.Contains(VText, pWhy);
  Assert.DoesNotContain(TextOf(NEW_UNIT), if pUnit = VIEW_EVENT then '.tvqNCustomDrawCell(' else '.tvqNPRICECustomDrawCell(');
end;

procedure TDLV314LikeTest.N1_ColumnNamesInColumnCode;
var
  VR: TDLRunResult;
  VUnit: string;
begin
  ColumnCode(
    '  // tvqAPRICE in a comment' + NL +
    '  ADone := AViewInfo.GridRecord.DisplayTexts[tvqAPRICE.Index] = ''tvqAPRICE'';' + NL +
    '  ADone := Self.tvqAQTY.Visible and frmSrc.tvqAQTY.Visible and TfrmSrc(Sender.Owner).tvqAGROSS.Visible;' + NL +
    '  var tvqAPRICE2 := tvqAORDER_ID.Index;' + NL +
    '  ADone := tvqAPRICE2 > tvqA.ColumnCount;' + NL +
    '  var tvqAAMOUNT := 1;' + NL +
    '  ADone := tvqAAMOUNT > 0;');
  VR := Like(NEW_FORM, 'qN', ['--apply']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.Contains(VR.Both, '21 changes, 0 blocked, 0 unchecked');
  VUnit := TextOf(NEW_UNIT);
  Assert.Contains(VUnit, '// tvqAPRICE in a comment');
  Assert.Contains(VUnit, 'DisplayTexts[tvqNPRICE.Index] = ''tvqAPRICE'';');
  Assert.Contains(VUnit, 'ADone := Self.tvqNQTY.Visible and Self.tvqNQTY.Visible and TfrmNew(Sender.Owner).tvqNGROSS.Visible;');
  Assert.Contains(VUnit, 'var tvqAPRICE2 := tvqNORDER_ID.Index;');
  Assert.Contains(VUnit, 'ADone := tvqAPRICE2 > tvqN.ColumnCount;');
  Assert.Contains(VUnit, 'var tvqAAMOUNT := 1;');
  Assert.Contains(VUnit, 'ADone := tvqAAMOUNT > 0;');
  Assert.Contains(Like(NEW_FORM, 'qN', []).Both, ', 0 changes, 0 blocked', 'a second run finds nothing to do');
end;

procedure TDLV314LikeTest.N2_ColumnNamesInViewCode;
var
  VR: TDLRunResult;
  VUnit: string;
begin
  ViewCode('  if AViewInfo.GridRecord.Values[tvqAAMOUNT.Index] > 1000 then' + NL +
    '    ADone := qA.Active and (qAPRICE.AsCurrency > 1) and (Self.tvqA.ColumnCount > 1) and (frmSrc.tvqAQTY.Index > 0);');
  VR := Like(NEW_FORM, 'qN', ['--apply']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.Contains(VR.Both, '22 changes, 0 blocked, 0 unchecked');
  VUnit := TextOf(NEW_UNIT);
  Assert.Contains(VUnit, 'Values[tvqNAMOUNT.Index] > 1000 then');
  Assert.Contains(VUnit, 'ADone := qN.Active and (qNPRICE.AsCurrency > 1) and (Self.tvqN.ColumnCount > 1) and (Self.tvqNQTY.Index > 0);');
  Assert.Contains(BlockOf(TextOf(NEW_FORM), 'tvqN'), 'OnCustomDrawCell = tvqNCustomDrawCell');
  Assert.Contains(Like(NEW_FORM, 'qN', []).Both, ', 0 changes, 0 blocked', 'a second run finds nothing to do');
end;

procedure TDLV314LikeTest.N3_NoCounterpart;
const
  PART_FORM = 'uPart.dfm';
  WHY = 'BLOCKED: the code uses tvqAPRICE, which has no counterpart here: no column of tvqP shows PRICE';
  ASSIGNED = '        OnCustomDrawCell = tvqAPRICECustomDrawCell' + NL;
var
  VR: TDLRunResult;
begin
  { the draw event is the one of QTY here; the SQL of qP does not return PRICE }
  Change(SOURCE_FORM, ASSIGNED, '');
  Change(SOURCE_FORM, '        Caption = ''Pieces''' + NL, '        Caption = ''Pieces''' + NL + ASSIGNED);
  Change(SOURCE_UNIT, '  if qAPRICE.AsCurrency > 100 then', '  if qAQTY.AsInteger > 100 then');
  ColumnCode('  ADone := tvqAPRICE.Visible;');
  ViewCode('  ADone := Self.tvqAPRICE.Visible;');
  VR := Like(PART_FORM, 'qP', ['--apply']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.Contains(ChangeText(VR.StdOut, ' tvqPQTY OnCustomDrawCell:'), WHY);
  Assert.Contains(ChangeText(VR.StdOut, ' tvqP OnCustomDrawCell:'), WHY);
  Assert.DoesNotContain(TextOf('uPart.pas'), 'DrawCell');
  Assert.Contains(TextOf('uPart.pas'), 'tvqPQTY: TcxGridDBColumn;', 'control: the rest is written');
end;

{ An index of a library with one unit: Vcl.Graphics, which declares clInfoBk. }
procedure TDLV314LikeTest.N10_LibraryIndex;
var
  VR: TDLRunResult;
begin
  TDirectory.CreateDirectory(Path('lib'));
  TFile.WriteAllText(Path('lib\Vcl.Graphics.pas'), 'unit Vcl.Graphics;' + NL + 'interface' + NL + 'const' + NL + '  clInfoBk = 1;' + NL + 'implementation' + NL +
    'end.' + NL);
  VR := TDLEngine.Run(['index', 'lib', '--db', 'lib.sqlite'], FDir);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Change(SOURCE_UNIT, 'Vcl.Forms,', 'Vcl.Forms, Vcl.Graphics, Vcl.Dialogs,');
  ColumnCode('  ACanvas.Brush.Color := clInfoBk;');
  VR := Like(NEW_FORM, 'qN', ['--library-db', 'lib.sqlite']);
  Assert.Contains(ChangeText(VR.StdOut, COLUMN_EVENT), 'not checked, declared in neither form: clInfoBk (Vcl.Graphics)');
  Change(NEW_UNIT, 'Vcl.Forms,', 'Vcl.Forms, Graphics,');
  VR := Like(NEW_FORM, 'qN', []);
  Assert.Contains(ChangeText(VR.StdOut, COLUMN_EVENT), 'clInfoBk', 'control: without the index nobody knows');
  VR := Like(NEW_FORM, 'qN', ['--library-db', 'lib.sqlite', '--apply']);
  Assert.DoesNotContain(ChangeText(VR.StdOut, COLUMN_EVENT), 'not checked');
  Assert.Contains(TextOf(NEW_UNIT), 'clInfoBk');
end;

{ A column without a field comes to the target as a column of its own, and the code names that one. }
procedure TDLV314LikeTest.N11_ColumnWithoutField;
const
  FREE_COLUMN = '      object tvqAFREE: TcxGridDBColumn' + NL + '        Caption = ''Free''' + NL + '      end' + NL;
  AHEAD_IN_FORM = '      object tvqAORDER_ID: TcxGridDBColumn' + NL;
  AHEAD_IN_UNIT = '    tvqAORDER_ID: TcxGridDBColumn;' + NL;
var
  VR: TDLRunResult;
  VUnit: string;
begin
  Change(SOURCE_FORM, AHEAD_IN_FORM, FREE_COLUMN + AHEAD_IN_FORM);
  Change(SOURCE_UNIT, AHEAD_IN_UNIT, AHEAD_IN_UNIT + '    tvqAFREE: TcxGridDBColumn;' + NL);
  ColumnCode('  ADone := tvqAFREE.Visible;');
  VR := Like(NEW_FORM, 'qN', ['--apply']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  VUnit := TextOf(NEW_UNIT);
  Assert.Contains(VUnit, 'ADone := tvqNFREE.Visible;');
  Assert.Contains(VUnit, 'tvqNFREE: TcxGridDBColumn;');
end;

procedure TDLV314LikeTest.N4_TwoCounterparts;
begin
  Like(NEW_FORM, 'qN', ['--view', 'none', '--apply']);
  Change(NEW_FORM, '      DataController.DataSource = dsqN' + NL, '      DataController.DataSource = dsqN' + NL +
    '      object colOne: TcxGridDBColumn' + NL + '        DataBinding.FieldName = ''QTY''' + NL + '      end' + NL +
    '      object colTwo: TcxGridDBColumn' + NL + '        DataBinding.FieldName = ''QTY''' + NL + '      end' + NL);
  Change(NEW_UNIT, '    lvlqN: TcxGridLevel;' + NL, '    lvlqN: TcxGridLevel;' + NL + '    colOne: TcxGridDBColumn;' + NL + '    colTwo: TcxGridDBColumn;' + NL);
  ColumnCode('  ADone := tvqAQTY.Visible;');
  NotWritten(COLUMN_EVENT, 'BLOCKED', 'tvqAQTY, which has no counterpart here: QTY is shown by colOne and colTwo');
end;

procedure TDLV314LikeTest.N5_OtherNamesOfTheSourceForm;
begin
  ColumnCode('  ADone := grdqA.Visible;');
  NotWritten(COLUMN_EVENT, 'BLOCKED', 'grdqA');
end;

procedure TDLV314LikeTest.N6_NamesOfUsedUnits;
const
  COLOR_CODE = '  ACanvas.Brush.Color := clInfoBk;';
var
  VR: TDLRunResult;
begin
  Change(SOURCE_UNIT, 'Vcl.Forms,', 'Vcl.Forms, Vcl.Graphics,');
  ColumnCode(COLOR_CODE);
  ViewCode(COLOR_CODE);
  NotWritten(COLUMN_EVENT, 'not checked', 'clInfoBk');
  Undo(NEW_FORM);
  NotWritten(VIEW_EVENT, 'not checked', 'clInfoBk');
  Undo(NEW_FORM);
  Change(NEW_UNIT, 'Vcl.Forms,', 'Vcl.Forms, Vcl.Graphics,');
  VR := Like(NEW_FORM, 'qN', ['--apply']);
  Assert.Contains(VR.Both, '22 changes, 0 blocked, 0 unchecked');
  Assert.Contains(TextOf(NEW_UNIT), 'clInfoBk');
end;

procedure TDLV314LikeTest.N7_SameForm;
var
  VR: TDLRunResult;
  VUnit: string;
begin
  ColumnCode('  ADone := tvqAQTY.Visible;');
  Change(SOURCE_UNIT, '  if qAQTY.AsInteger < 0 then', '  tvqAPRICE.Visible := True;' + NL + '  if qAQTY.AsInteger < 0 then');
  VR := Like(SOURCE_FORM, 'qB', ['--apply']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  VUnit := TextOf(SOURCE_UNIT);
  Assert.Contains(VUnit, 'ADone := tvqBQTY.Visible;');
  Assert.Contains(VUnit, 'tvqBPRICE.Visible := True;');
  Assert.Contains(VUnit, 'ADone := tvqAQTY.Visible;', 'the code of the source stays');
  Assert.Contains(VUnit, 'tvqAPRICE.Visible := True;', 'the code of the source stays');
end;

procedure TDLV314LikeTest.N8_SelectNeedsTheColumn;
var
  VPlan, VPick, VForm: string;
  VPart: string;
  VR: TDLRunResult;
begin
  ColumnCode('  ADone := tvqAQTY.Visible;');
  VForm := TextOf(NEW_FORM);
  VPlan := Like(NEW_FORM, 'qN', []).StdOut;
  VPick := PlanLine(VPlan) + NL;
  for VPart in ['qNPRICE:', 'tvqNPRICE:', 'tvqNPRICE OnCustomDrawCell:'] do
    VPick := VPick + IdOf(VPlan, ' ' + VPart) + NL;
  TFile.WriteAllText(Path('pick.txt'), VPick);
  VR := Like(NEW_FORM, 'qN', ['--select', 'pick.txt']);
  Refused(VR, 'needs change ' + IdOf(VPlan, ' tvqNQTY:'));
  Assert.AreEqual(VForm, TextOf(NEW_FORM), 'nothing written');
end;

procedure TDLV314LikeTest.N9_FieldCodeOfAnotherUnit;
var
  VR: TDLRunResult;
  VText: string;
begin
  Change(NEW_UNIT, 'System.Math, ', '');
  VR := Like(NEW_FORM, 'qN', ['--apply']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  VText := ChangeText(VR.StdOut, ' qN OnCalcFields:');
  Assert.Contains(VText, 'not checked');
  Assert.Contains(VText, 'RoundTo');
  Assert.DoesNotContain(TextOf(NEW_UNIT), 'RoundTo');
  Assert.Contains(TextOf(NEW_UNIT), 'qNSTATUSGetText', 'control: code without such a name is written');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV314LikeTest);

end.
