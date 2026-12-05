unit DLT.D2b1.DfmEventHandlerMissing;

/// <summary>Rule dfm-event-handler-missing (project-wide, warning): an event bound to a handler that the
/// root form class and its ancestors do not declare fires; a handler declared on the form, on an
/// ancestor, or on the root class for a child stays silent; an unresolved ancestor chain stays silent.</summary>
/// <remarks>Twin of tests\autotest\run_dfm_event_handler_missing.ps1 (10 checks -> 10 tests, same
/// expectations; the fixture stays in tests\lint-project\dfm-event-handler-missing). Category d2b1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Json;

type
  /// <summary>run_dfm_event_handler_missing.ps1 twin.</summary>
  [TestFixture]
  [Category('d2b1')]
  TDLD2bDfmHandlerMissingTest = class
  strict private
    FWork: string;
    FIndexCode: Integer;
    FFindings: TArray<TDLFinding>;
    function FormHas(pLine: Integer): Boolean;
    function OrphanCount: Integer;
  public
    /// <summary>Indexes a scratch copy of the fixture and lints once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>index exits 0.</summary>
    [Test] procedure IndexExitsZero;
    /// <summary>positive: OnKeyPress = MissingKey flagged (line 4).</summary>
    [Test] procedure MissingKeyFlagged;
    /// <summary>positive: child OnExit = GoneExit flagged (line 7).</summary>
    [Test] procedure GoneExitFlagged;
    /// <summary>negative: handler declared on the form class not flagged (line 2).</summary>
    [Test] procedure FormHandlerSilent;
    /// <summary>negative: handler declared in the ANCESTOR not flagged (line 3).</summary>
    [Test] procedure AncestorHandlerSilent;
    /// <summary>negative: child handler the root class declares not flagged (line 6).</summary>
    [Test] procedure ChildHandlerOfRootSilent;
    /// <summary>negative: unresolved ancestor chain stays silent (uOrphan.dfm).</summary>
    [Test] procedure UnresolvedAncestorSilent;
    /// <summary>exactly two findings.</summary>
    [Test] procedure ExactlyTwoFindings;
    /// <summary>severity is warning.</summary>
    [Test] procedure SeverityWarning;
    /// <summary>message names the handler and the class.</summary>
    [Test] procedure MessageNamesHandlerAndClass;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.D2b1.Common,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;

function TDLD2bDfmHandlerMissingTest.FormHas(pLine: Integer): Boolean;
begin
  Result:= False;
  for var F: TDLFinding in FFindings do
    if F.FilePath.EndsWith('uForm.dfm') and (F.StartLine = pLine) then
      Exit(True);
end;

function TDLD2bDfmHandlerMissingTest.OrphanCount: Integer;
begin
  Result:= 0;
  for var F: TDLFinding in FFindings do
    if F.FilePath.EndsWith('uOrphan.dfm') then
      Inc(Result);
end;

procedure TDLD2bDfmHandlerMissingTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('dfmehm');
  var Fx: string:= TPath.Combine(FWork, 'fx');
  TDirectory.CreateDirectory(Fx);
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo('tests\lint-project\dfm-event-handler-missing')) do
    TFile.Copy(F, TPath.Combine(Fx, TPath.GetFileName(F)), True);
  var Db: string:= TPath.Combine(FWork, 'fx.sqlite');
  FIndexCode:= TDLEngine.Run(['index', Fx, '--db', Db], FWork).ExitCode;
  FFindings:= TD2b.LintAll(Db, 'dfm-event-handler-missing', FWork);
end;

procedure TDLD2bDfmHandlerMissingTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLD2bDfmHandlerMissingTest.IndexExitsZero;
begin
  Assert.AreEqual(0, FIndexCode, 'index exit code');
end;

procedure TDLD2bDfmHandlerMissingTest.MissingKeyFlagged;
begin
  Assert.IsTrue(FormHas(4), 'OnKeyPress = MissingKey (line 4) flagged');  // dl:ok magic-literal@a5bb -- REVIEWED 2026-12-03 DTEST2b: the fixture line number the runner asserts on
end;

procedure TDLD2bDfmHandlerMissingTest.GoneExitFlagged;
begin
  Assert.IsTrue(FormHas(7), 'child OnExit = GoneExit (line 7) flagged');  // dl:ok magic-literal@b21f -- REVIEWED 2026-12-03 DTEST2b: the fixture line number the runner asserts on
end;

procedure TDLD2bDfmHandlerMissingTest.FormHandlerSilent;
begin
  Assert.IsFalse(FormHas(2), 'handler declared on the form class (line 2) flagged');
end;

procedure TDLD2bDfmHandlerMissingTest.AncestorHandlerSilent;
begin
  Assert.IsFalse(FormHas(3), 'handler declared in the ancestor (line 3) flagged');  // dl:ok magic-literal@2af8 -- REVIEWED 2026-12-03 DTEST2b: the fixture line number the runner asserts on
end;

procedure TDLD2bDfmHandlerMissingTest.ChildHandlerOfRootSilent;
begin
  Assert.IsFalse(FormHas(6), 'child handler the root class declares (line 6) flagged');  // dl:ok magic-literal@d086 -- REVIEWED 2026-12-03 DTEST2b: the fixture line number the runner asserts on
end;

procedure TDLD2bDfmHandlerMissingTest.UnresolvedAncestorSilent;
begin
  Assert.AreEqual(0, OrphanCount, 'findings in uOrphan.dfm');
end;

procedure TDLD2bDfmHandlerMissingTest.ExactlyTwoFindings;
begin
  Assert.AreEqual(2, Integer(Length(FFindings)), 'finding count');
end;

procedure TDLD2bDfmHandlerMissingTest.SeverityWarning;
begin
  Assert.IsTrue(Length(FFindings) > 0, 'there is a finding to read');
  Assert.AreEqual('warning', FFindings[0].Severity, 'severity of the first finding');
end;

procedure TDLD2bDfmHandlerMissingTest.MessageNamesHandlerAndClass;
begin
  var N: Integer:= 0;
  for var F: TDLFinding in FFindings do
    if F.Message.Contains('MissingKey') and F.Message.Contains('TMainForm') then
      Inc(N);
  Assert.AreEqual(1, N, 'findings naming MissingKey and TMainForm');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2bDfmHandlerMissingTest);

end.
