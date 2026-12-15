unit DLT.V169ttgrid.Events;

/// <summary>1.69 TT-GRID-EVENTS (plan rows PL-TT2 events half + INBOX-tabletools-dfm R-grid-events): `repo read-dfm`
/// stores the event code of a grid column whose view shows a dataset HOME (a dataset with no Firebird table, stored
/// under TABLE_NAME '@Form.Dataset') in the home's field row, as it does for a column on a table.</summary>
/// <remarks>Fixture tests\fixtures\tt-r2 (lane TT-2, 1.67): tvXNAME shows memX.NAME (home @frmTt2.memX) with an
/// OnGetDisplayText, tvQryQTY shows ITEMS.QTY with one. Until 1.69 read-dfm only warned "its event code is not
/// stored yet" for the home column. Positive controls: E2 (the table column's body is still stored) and E4 (a home
/// column with no event gets no event column). Engine calls go through TDLEngine.Run. Category v169ttgrid.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Engine;

type
  /// <summary>read-dfm on the tt-r2 fixture: event code of a dataset-home column.</summary>
  [TestFixture]
  [Category('v169ttgrid')]
  TDLV169TtGridEventsTest = class
  strict private
    FDir: string;
    FDfm: string;
    FRepo: string;
    FPlan: string;   // the dry-run output (stdout + stderr) of read-dfm on a fresh repository
    function Run(const pArgs: array of string): TDLRunResult;
    function PlanLine(const pHead: string): string;
  public
    /// <summary>Copies the fixture, makes a fresh repository, runs read-dfm once without --apply.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>E1: the home row @frmTt2.memX|NAME gets GRID_DISPLAYTEXT_BODY with the body of
    /// tvXNAMEGetDisplayText, and the "not stored yet" warning is gone.</summary>
    [Test] procedure E1_HomeColumnEventStored;
    /// <summary>E2 (positive control): the table row ITEMS|QTY still gets the body of tvQryQTYGetDisplayText.</summary>
    [Test] procedure E2_TableColumnEventStillStored;
    /// <summary>E3: after --apply the repository holds the home body (repo backup text names it).</summary>
    [Test] procedure E3_AppliedBodyInRepository;
    /// <summary>E4 (control): the home row of TOTAL, a column with no event, gets no GRID_ column.</summary>
    [Test] procedure E4_HomeColumnWithoutEvent;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.WorkDir;

const
  FIXTURE = 'tests\fixtures\tt-r2';
  HOME_NAME_ROW = 'insert DL_FIELDS_INFO @frmTt2.memX|NAME:';
  HOME_TOTAL_ROW = 'insert DL_FIELDS_INFO @frmTt2.memX|TOTAL:';
  TABLE_QTY_ROW = 'insert DL_FIELDS_INFO ITEMS|QTY:';
  HOME_BODY = 'UpperCase(AText)';
  TABLE_BODY = '''#'' + AText';
  OLD_WARNING = 'not stored (the column is on the dataset home';

function TDLV169TtGridEventsTest.Run(const pArgs: array of string): TDLRunResult;
begin
  Result := TDLEngine.Run(pArgs, FDir);
end;

function TDLV169TtGridEventsTest.PlanLine(const pHead: string): string;
var
  VLine: string;
begin
  for VLine in FPlan.Replace(#13, '').Split([#10]) do
    if VLine.Contains(pHead) then  // the plan numbers its rows: "[5] insert DL_FIELDS_INFO ..."
      Exit(VLine);
  Result := '';
end;

procedure TDLV169TtGridEventsTest.SetupFixture;
var
  VFx: string;
  VR: TDLRunResult;
begin
  FDir := TDLWorkDir.New('v169ttgrid');
  VFx := TPath.Combine(FDir, 'fx');
  TDirectory.Copy(TDLPaths.Repo(FIXTURE), VFx);
  FDfm := TPath.Combine(VFx, 'uTt2.dfm');
  FRepo := TPath.Combine(FDir, 'x.dlrepo');
  VR := Run(['repo', 'init', '--repo', FRepo]);
  Assert.AreEqual<Integer>(0, VR.ExitCode, 'init: ' + VR.StdErr);
  VR := Run(['repo', 'read-dfm', '--repo', FRepo, '--dfm', FDfm, '--direction', 'dfm-to-repo']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, 'read-dfm: ' + VR.StdErr);
  FPlan := VR.StdOut + #10 + VR.StdErr;
end;

procedure TDLV169TtGridEventsTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FDir);
end;

procedure TDLV169TtGridEventsTest.E1_HomeColumnEventStored;
var
  VRow: string;
begin
  VRow := PlanLine(HOME_NAME_ROW);
  Assert.IsTrue(VRow <> '', 'no home row for NAME:' + #10 + FPlan);
  Assert.Contains(VRow, 'GRID_DISPLAYTEXT_BODY=', 'home column event not stored: [' + VRow + ']' + #10 + FPlan);
  Assert.Contains(VRow, HOME_BODY, 'wrong home body: [' + VRow + ']');
  Assert.DoesNotContain(FPlan, OLD_WARNING, 'the 1.67 "not stored yet" warning is still printed');
end;

procedure TDLV169TtGridEventsTest.E2_TableColumnEventStillStored;
var
  VRow: string;
begin
  VRow := PlanLine(TABLE_QTY_ROW);
  Assert.Contains(VRow, 'GRID_DISPLAYTEXT_BODY=', 'table column event not stored: [' + VRow + ']' + #10 + FPlan);
  Assert.Contains(VRow, TABLE_BODY, 'wrong table body: [' + VRow + ']');
end;

procedure TDLV169TtGridEventsTest.E3_AppliedBodyInRepository;
var
  VRepo, VOut: string;
  VR: TDLRunResult;
begin
  VRepo := TPath.Combine(FDir, 'applied.dlrepo');
  VR := Run(['repo', 'init', '--repo', VRepo]);
  Assert.AreEqual<Integer>(0, VR.ExitCode, 'init: ' + VR.StdErr);
  VR := Run(['repo', 'read-dfm', '--repo', VRepo, '--dfm', FDfm, '--direction', 'dfm-to-repo', '--apply']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, 'read-dfm --apply: ' + VR.StdErr);
  VOut := TPath.Combine(FDir, 'applied.txt');
  VR := Run(['repo', 'backup', '--repo', VRepo, '--out', VOut]);
  Assert.AreEqual<Integer>(0, VR.ExitCode, 'backup: ' + VR.StdErr);
  Assert.Contains(TFile.ReadAllText(VOut), HOME_BODY, 'the applied repository has no home body');
end;

procedure TDLV169TtGridEventsTest.E4_HomeColumnWithoutEvent;
var
  VRow: string;
begin
  VRow := PlanLine(HOME_TOTAL_ROW);
  Assert.IsTrue(VRow <> '', 'no home row for TOTAL:' + #10 + FPlan);
  Assert.DoesNotContain(VRow, 'GRID_', 'a home column without an event got one: [' + VRow + ']');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV169TtGridEventsTest);

end.
