unit DLT.T2n1.Frmenu;

/// <summary>Twin of run_v160_FRMENU_stability.ps1: `repo read-dfm` and `repo read-grid` must not fight over DL_GRID_COLUMNS (read-dfm, read-grid, read-dfm, read-grid, each step applied: the second pass of each verb plans zero changes, no unchecked delete of the other verb's rows) plus the P1..P4 positive controls.</summary>
/// <remarks>Same checks and expectations as the runner (ids S0..S8, P1..P4 and their RED controls). The engine runs in-process (TDLEngine), stdout only. Scratch folder from TC4Fx. Category t2n1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v160_FRMENU_stability.ps1 twin.</summary>
  [TestFixture]
  [Category('t2n1')]
  TDLT2n1FrmenuTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure N2FrmenuCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Engine,
  DLT.TwinKit;

type
  /// <summary>One planned change of a repo verb.</summary>
  TFmChange = record
    Op, Target, Prop, Old, New: string;
    Checked: Boolean;
    /// <summary>The runner's "op target [prop] 'old'->'new' checked=" detail text.</summary>
    /// <returns>The text.</returns>
    function Detail: string;
  end;

  /// <summary>A dry-run plan: exit code, parsed state and changes.</summary>
  TFmPlan = record
    Code: Integer;
    Parsed: Boolean;
    Txt: string;
    Changes: TArray<TFmChange>;
    /// <summary>All changes as detail text.</summary>
    /// <returns>The joined text.</returns>
    function Detail: string;
  end;

function TFmChange.Detail: string;
begin
  Result:= Op + ' ' + Target + ' [' + Prop + '] ''' + Old + '''->''' + New + ''' checked=' + BoolToStr(Checked, True);
end;

function TFmPlan.Detail: string;
begin
  Result:= '';
  for var C: TFmChange in Changes do
    Result:= Result + (if Result = '' then '' else ' | ') + C.Detail;
end;

/// <summary>Runs `repo verb --json` and reads the change set.</summary>
function GetPlan(pFx: TC4Fx; const pVerb, pDfm, pRepo: string): TFmPlan;
begin
  var A: TArray<string>:= ['repo', pVerb, '--repo', pRepo, '--dfm', pDfm, '--json'];
  if pVerb = 'read-dfm' then
    A:= A + ['--direction', 'dfm-to-repo'];
  var R: TDLRunResult:= TTwinKit.Eng(pFx, A);
  Result.Code:= R.ExitCode;
  Result.Txt:= R.StdOut;
  Result.Changes:= nil;
  var B: Integer:= R.StdOut.IndexOf('{');
  var E: Integer:= R.StdOut.LastIndexOf('}');
  var J: TJSONValue:= (if (B >= 0) and (E > B) then TJSONObject.ParseJSONValue(R.StdOut.Substring(B, E - B + 1)) else nil);
  try
    Result.Parsed:= J <> nil;
    for var O: TJSONObject in C4Objs(J, 'changeSet.changes') do
    begin
      var C: TFmChange;
      C.Op:= C4Str(O, 'op');
      C.Target:= C4Str(O, 'target');
      C.Prop:= C4Str(O, 'prop');
      C.Old:= C4Str(O, 'old');
      C.New:= C4Str(O, 'new');
      C.Checked:= C4IsTrue(O, 'checked');
      Result.Changes:= Result.Changes + [C];
    end;
  finally
    J.Free;
  end;
end;

/// <summary>Changes whose target starts with DL_GRID_COLUMNS.</summary>
function ColRows(const pPlan: TFmPlan): TArray<TFmChange>;
begin
  Result:= nil;
  for var C: TFmChange in pPlan.Changes do
    if C.Target.StartsWith('DL_GRID_COLUMNS', True) then
      Result:= Result + [C];
end;

/// <summary>Writes an edited copy of the fixture DFM.</summary>
function EditDfm(pFx: TC4Fx; const pName, pText: string): string;
begin
  Result:= pFx.P(pName);
  TFile.WriteAllText(Result, pText, TEncoding.ASCII);
end;

procedure TDLT2n1FrmenuTest.SetupFixture;  // dl:ok cyclomatic-complexity@d660 -- REVIEWED 2026-12-04 DTEST2n: one-script twin: straight-line list of the runner checks
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2nfrmenu');
  try
    TTwinKit.CopyOne(Fx, 'tests\fieldrepo\gridread\uGridRead.dfm', '');
    var Dfm: string:= Fx.P('uGridRead.dfm');
    var Repo: string:= Fx.P('fields.dlrepo');
    FRec.Add('S0 repo init', TTwinKit.Eng(Fx, ['repo', 'init', '--repo', Repo]).ExitCode = 0);

    var P: TFmPlan:= GetPlan(Fx, 'read-dfm', Dfm, Repo);
    FRec.Add('S1 read-dfm pass 1 dry run exit 0', P.Code = 0, 'exit ' + IntToStr(P.Code) + ': ' + P.Txt);
    var Rc: Integer:= TTwinKit.Eng(Fx, ['repo', 'read-dfm', '--repo', Repo, '--dfm', Dfm, '--direction', 'dfm-to-repo', '--apply']).ExitCode;
    FRec.Add('S1 read-dfm pass 1 apply exit 0', Rc = 0, 'exit ' + IntToStr(Rc));
    P:= GetPlan(Fx, 'read-grid', Dfm, Repo);
    FRec.Add('S2 read-grid pass 1 dry run exit 0', P.Code = 0, 'exit ' + IntToStr(P.Code));
    var Dels: Integer:= 0;
    for var C: TFmChange in P.Changes do
      if C.Op = 'delete' then
        Inc(Dels);
    FRec.Add('S2 read-grid pass 1 plans no delete of rows read-dfm stored', Dels = 0, P.Detail);
    Rc:= TTwinKit.Eng(Fx, ['repo', 'read-grid', '--repo', Repo, '--dfm', Dfm, '--apply']).ExitCode;
    FRec.Add('S2 read-grid pass 1 apply exit 0', Rc = 0, 'exit ' + IntToStr(Rc));

    P:= GetPlan(Fx, 'read-dfm', Dfm, Repo);
    FRec.Add('S3 read-dfm pass 2 plans ZERO changes after read-grid', (P.Code = 0) and P.Parsed and (Length(P.Changes) = 0), P.Detail);
    P:= GetPlan(Fx, 'read-grid', Dfm, Repo);
    FRec.Add('S4 read-grid pass 2 plans ZERO changes after read-dfm', (P.Code = 0) and P.Parsed and (Length(P.Changes) = 0), P.Detail);
    var Unchecked: Integer:= 0;
    for var C: TFmChange in P.Changes do
      if (C.Op = 'delete') and not C.Checked then
        Inc(Unchecked);
    FRec.Add('S4 no unchecked delete of the other verb''s rows', Unchecked = 0, P.Detail);

    var Repo2: string:= Fx.P('fields2.dlrepo');
    TTwinKit.Eng(Fx, ['repo', 'init', '--repo', Repo2]);
    Rc:= TTwinKit.Eng(Fx, ['repo', 'read-grid', '--repo', Repo2, '--dfm', Dfm, '--apply']).ExitCode;
    FRec.Add('S5 read-grid first apply exit 0', Rc = 0, 'exit ' + IntToStr(Rc));
    P:= GetPlan(Fx, 'read-dfm', Dfm, Repo2);
    Dels:= 0;
    for var C: TFmChange in P.Changes do
      if (C.Op = 'delete') and (C.Target.StartsWith('DL_GRID_COLUMNS', True) or C.Target.StartsWith('DL_FIELDS_INFO', True)) then
        Inc(Dels);
    FRec.Add('S6 read-dfm after read-grid plans no delete of grid rows', Dels = 0, P.Detail);
    TTwinKit.Eng(Fx, ['repo', 'read-dfm', '--repo', Repo2, '--dfm', Dfm, '--direction', 'dfm-to-repo', '--apply']);
    P:= GetPlan(Fx, 'read-grid', Dfm, Repo2);
    FRec.Add('S7 read-grid after read-dfm (this order) plans ZERO changes', (P.Code = 0) and P.Parsed and (Length(P.Changes) = 0), P.Detail);
    P:= GetPlan(Fx, 'read-dfm', Dfm, Repo2);
    FRec.Add('S8 read-dfm pass 2 (this order) plans ZERO changes', (P.Code = 0) and P.Parsed and (Length(P.Changes) = 0), P.Detail);

    // positive controls: the stability rules must not blunt read-dfm's real changes
    var Text: string:= TFile.ReadAllText(Dfm, TEncoding.ASCII);
    var Both: string:= Fx.P('fields3.dlrepo');
    TTwinKit.Eng(Fx, ['repo', 'init', '--repo', Both]);
    TTwinKit.Eng(Fx, ['repo', 'read-dfm', '--repo', Both, '--dfm', Dfm, '--direction', 'dfm-to-repo', '--apply']);
    TTwinKit.Eng(Fx, ['repo', 'read-grid', '--repo', Both, '--dfm', Dfm, '--apply']);
    var Gone: string:= EditDfm(Fx, 'uGone.dfm', TRegEx.Replace(Text, '      object tvOrdersNOTE: TcxGridDBColumn.*?      end'#13'?'#10, '', [roSingleLine]));
    P:= GetPlan(Fx, 'read-dfm', Gone, Both);
    var D: Integer:= 0;
    for var C: TFmChange in ColRows(P) do
      if (C.Op = 'delete') and C.Target.Contains('NOTE') then
        Inc(D);
    FRec.Add('P1 read-dfm plans a delete for a cx column removed from the DFM', D >= 1, P.Detail);
    var P0: TFmPlan:= GetPlan(Fx, 'read-dfm', Dfm, Both);
    var D0: Integer:= 0;
    for var C: TFmChange in ColRows(P0) do
      if (C.Op = 'delete') and C.Target.Contains('NOTE') then
        Inc(D0);
    FRec.Add('P1c RED: the P1 predicate is false for the UNedited DFM (no NOTE delete)', D0 = 0, P0.Detail);
    var Moved: string:= EditDfm(Fx, 'uMoved.dfm', Text.Replace('DataBinding.FieldName = ''QTY'''#13#10'        PropertiesClassName', 'DataBinding.FieldName = ''QTY2'''#13#10'        PropertiesClassName'));
    P:= GetPlan(Fx, 'read-dfm', Moved, Both);
    var U: Integer:= 0;
    for var C: TFmChange in ColRows(P) do
      if (C.Op = 'update') and (C.New = 'QTY2') then
        Inc(U);
    FRec.Add('P2 read-dfm plans an update for a changed binding', U >= 1, P.Detail);
    var U0: Integer:= 0;
    for var C: TFmChange in ColRows(P0) do
      if (C.Op = 'update') and (C.New = 'QTY2') then
        Inc(U0);
    FRec.Add('P2c RED: the P2 predicate is false for the UNedited DFM (no QTY2 update)', U0 = 0, P0.Detail);

    var DfmOnly: string:= Fx.P('fields4.dlrepo');
    TTwinKit.Eng(Fx, ['repo', 'init', '--repo', DfmOnly]);
    TTwinKit.Eng(Fx, ['repo', 'read-dfm', '--repo', DfmOnly, '--dfm', Dfm, '--direction', 'dfm-to-repo', '--apply']);
    var Unbound: string:= EditDfm(Fx, 'uUnbound.dfm', Text.Replace('        DataBinding.FieldName = ''QTY'''#13#10'        PropertiesClassName', '        PropertiesClassName'));
    P:= GetPlan(Fx, 'read-dfm', Unbound, DfmOnly);
    var Cl: Integer:= 0;
    for var C: TFmChange in ColRows(P) do
      if (C.Op = 'update') and C.Target.Contains('QTY') and (C.Old = 'QTY') and (C.New = '') then
        Inc(Cl);
    FRec.Add('P3 a row that loses its binding is cleared (update to empty)', Cl >= 1, P.Detail);
    P:= GetPlan(Fx, 'read-dfm', Unbound, Both);
    var K: Integer:= 0;
    for var C: TFmChange in ColRows(P) do
      if (C.Op = 'update') and C.Target.Contains('QTY') and (C.New = '') and TRegEx.IsMatch(C.Prop, 'FIELD|TABLE', [roIgnoreCase]) then
        Inc(K);
    FRec.Add('P4 a read-grid-owned row keeps its cells when the column reads unbound', K = 0, P.Detail);
    var P4: TFmPlan:= GetPlan(Fx, 'read-dfm', Unbound, DfmOnly);
    var K4: Integer:= 0;
    for var C: TFmChange in ColRows(P4) do
      if (C.Op = 'update') and C.Target.Contains('QTY') and (C.New = '') and TRegEx.IsMatch(C.Prop, 'FIELD|TABLE', [roIgnoreCase]) then
        Inc(K4);
    FRec.Add('P4c RED: the P4 predicate matches (>= 1) on a read-dfm-only repository', K4 >= 1, P4.Detail);
  finally
    Fx.Free;
  end;
end;

procedure TDLT2n1FrmenuTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2n1FrmenuTest.N2FrmenuCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('N2FrmenuCheck', ['S0 repo init', 'S1 read-dfm pass 1 dry run exit 0', 'S1 read-dfm pass 1 apply exit 0', 'S2 read-grid pass 1 dry run exit 0',
    'S2 read-grid pass 1 plans no delete of rows read-dfm stored', 'S2 read-grid pass 1 apply exit 0', 'S3 read-dfm pass 2 plans ZERO changes after read-grid',
    'S4 read-grid pass 2 plans ZERO changes after read-dfm', 'S4 no unchecked delete of the other verb''s rows', 'S5 read-grid first apply exit 0',
    'S6 read-dfm after read-grid plans no delete of grid rows', 'S7 read-grid after read-dfm (this order) plans ZERO changes', 'S8 read-dfm pass 2 (this order) plans ZERO changes',
    'P1 read-dfm plans a delete for a cx column removed from the DFM', 'P1c RED: the P1 predicate is false for the UNedited DFM (no NOTE delete)',
    'P2 read-dfm plans an update for a changed binding', 'P2c RED: the P2 predicate is false for the UNedited DFM (no QTY2 update)',
    'P3 a row that loses its binding is cleared (update to empty)', 'P4 a read-grid-owned row keeps its cells when the column reads unbound',
    'P4c RED: the P4 predicate matches (>= 1) on a read-dfm-only repository']);
  TDUnitX.RegisterTestFixture(TDLT2n1FrmenuTest);

end.
