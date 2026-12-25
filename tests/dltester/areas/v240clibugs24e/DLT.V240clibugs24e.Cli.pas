unit DLT.V240clibugs24e.Cli;

/// <summary>2.4 CLIBUGS24-E: (a) `query find --doc-tag T|--doc-contains P` returned every symbol carrying the tag or
/// phrase because --kind and --name were parsed and never applied there; both now narrow the rows (--name is an
/// exact, case-insensitive match on the simple name). (c) review-marker-reason-unreviewed measured stamp age against
/// the wall clock at each use; it now uses one day per run, which DRAGLINT_REVIEW_TODAY=yyyy-mm-dd pins.</summary>
/// <remarks>Fixture: unit Ue with documented procedure ZebraProc, documented function ZebraFunc and an undocumented
/// procedure; unit Um with one marker stamped REVIEWED 2026-06-01 (limit 180 days: current until 2026-11-28).
/// Spawned engine, no project index needed beyond the one built here. (b) --in / --file are one flag in ParseArgs, so
/// no test is needed for the help. Category v240clibugs24e.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The --kind/--name filter of query find and the pinned review date.</summary>
  [TestFixture]
  [Category('v240clibugs24e')]
  TDLV240clibugs24eCliTest = class
  strict private
    FDir: string;
    FDb: string;
    function Find(const pArgs: array of string; out pExit: Integer): string;
    function Lint(const pToday: string): string;
  public
    /// <summary>Writes the fixtures and indexes the find project.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>--doc-contains zebra --kind function lists only ZebraFunc.</summary>
    [Test] procedure Find_DocContains_Kind_Narrows;
    /// <summary>--doc-tag summary --name ZebraProc lists only ZebraProc.</summary>
    [Test] procedure Find_DocTag_Name_Narrows;
    /// <summary>Controls: without --kind/--name both routines list; a name that matches nothing gives exit 1.</summary>
    [Test] procedure Find_Controls_UnfilteredListsAll_UnknownNameNone;
    /// <summary>Stamp 2026-06-01: current when today is 2026-11-20, expired when today is 2026-12-05.</summary>
    [Test] procedure ReasonUnreviewed_PinnedToday_IsDeterministic;
    /// <summary>Control: a malformed pin falls back to the system date (the 2026-06-01 stamp is long expired by now).</summary>
    [Test] procedure ReasonUnreviewed_BadPin_FallsBackToSystemDate;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir;

const
  PROC_MS = 180000;
  ENV_TODAY = 'DRAGLINT_REVIEW_TODAY';
  RULE_RU = 'review-marker-reason-unreviewed';

function TDLV240clibugs24eCliTest.Find(const pArgs: array of string; out pExit: Integer): string;
begin
  var Args: TArray<string>:= ['query', 'find'];
  for var A: string in pArgs do Args:= Args + [A];
  Args:= Args + ['--db', FDb];
  var R: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, Args, FDir, PROC_MS);
  pExit:= R.ExitCode;
  Result:= R.StdOut;
end;

function TDLV240clibugs24eCliTest.Lint(const pToday: string): string;
begin
  SetEnvironmentVariable(ENV_TODAY, PChar(pToday));
  try
    var R: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, ['lint', TPath.Combine(FDir, 'Um.pas'),
      '--enable', RULE_RU], FDir, PROC_MS);
    Result:= R.StdOut + R.StdErr;
  finally
    SetEnvironmentVariable(ENV_TODAY, nil);
  end;
end;

procedure TDLV240clibugs24eCliTest.SetupFixture;
begin
  FDir:= TDLWorkDir.New('v240clibugs24e');
  FDb:= TPath.Combine(FDir, 'Pe.sqlite');
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FDir, 'Ue.pas'),
    'unit Ue;'#10#10'interface'#10#10 +
    '/// <summary>zebra</summary>'#10'procedure ZebraProc;'#10 +
    '/// <summary>zebra</summary>'#10'function ZebraFunc: Integer;'#10 +
    'procedure BareProc;'#10#10'implementation'#10#10 +
    'procedure ZebraProc;'#10'begin'#10'end;'#10 +
    'function ZebraFunc: Integer;'#10'begin'#10'  Result:= 0;'#10'end;'#10 +
    'procedure BareProc;'#10'begin'#10'end;'#10#10'end.'#10);
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FDir, 'Pe.dpr'), 'program Pe;'#10#10'uses'#10'  Ue in ''Ue.pas'';'#10#10'begin'#10'end.'#10);
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FDir, 'Pe.dproj'),
    '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"><PropertyGroup><MainSource>Pe.dpr</MainSource>' +
    '<Platform Condition="''$(Platform)''==''''">Win32</Platform></PropertyGroup><ItemGroup><DCCReference Include="Ue.pas"/>' +
    '</ItemGroup></Project>'#10);
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FDir, 'Um.pas'),
    'unit Um;'#10#10'interface'#10#10'procedure P;'#10#10'implementation'#10#10'uses'#10'  System.SysUtils;'#10#10 +
    'procedure P;'#10'var'#10'  I: Integer;'#10'  S: string;'#10'begin'#10'  S:= '''';'#10'  for I:= 0 to 999 do'#10'  begin'#10 +
    '    S:= S + IntToStr(I); // dl:ok concat-in-loop -- REVIEWED 2026-06-01 bounded'#10'  end;'#10'  Writeln(S);'#10'end;'#10#10'end.'#10);
  var R: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, ['index', '--project', TPath.Combine(FDir, 'Pe.dproj'),
    '--db', FDb, '--library-db', 'none'], FDir, PROC_MS);
  Assert.AreEqual(0, R.ExitCode, 'FATAL: index: ' + R.StdOut + R.StdErr);
end;

procedure TDLV240clibugs24eCliTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FDir);
end;

procedure TDLV240clibugs24eCliTest.Find_DocContains_Kind_Narrows;
begin
  var Code: Integer;
  var Out_: string:= Find(['--doc-contains', 'zebra', '--kind', 'function'], Code);
  Assert.AreEqual(0, Code, Out_);
  Assert.IsTrue(Out_.Contains('Ue.ZebraFunc'), 'the function lists: ' + Out_);
  Assert.IsFalse(Out_.Contains('Ue.ZebraProc'), 'the procedure is filtered out: ' + Out_);
end;

procedure TDLV240clibugs24eCliTest.Find_DocTag_Name_Narrows;
begin
  var Code: Integer;
  var Out_: string:= Find(['--doc-tag', 'summary', '--name', 'ZebraProc'], Code);
  Assert.AreEqual(0, Code, Out_);
  Assert.IsTrue(Out_.Contains('Ue.ZebraProc'), 'the named routine lists: ' + Out_);
  Assert.IsFalse(Out_.Contains('Ue.ZebraFunc'), 'the other routine is filtered out: ' + Out_);
end;

procedure TDLV240clibugs24eCliTest.Find_Controls_UnfilteredListsAll_UnknownNameNone;
begin
  var Code: Integer;
  var Out_: string:= Find(['--doc-contains', 'zebra'], Code);
  Assert.IsTrue(Out_.Contains('Ue.ZebraProc') and Out_.Contains('Ue.ZebraFunc'), 'unfiltered lists both: ' + Out_);
  Find(['--doc-contains', 'zebra', '--name', 'NoSuchName'], Code);
  Assert.AreEqual(1, Code, 'no row matches: exit 1');
end;

procedure TDLV240clibugs24eCliTest.ReasonUnreviewed_PinnedToday_IsDeterministic;
begin
  var Current: string:= Lint('2026-11-20');
  Assert.IsFalse(Current.Contains(RULE_RU), '172 days old, limit 180: silent: ' + Current);
  var Expired: string:= Lint('2026-12-05');
  Assert.IsTrue(Expired.Contains(RULE_RU), '187 days old, limit 180: reported: ' + Expired);
  Assert.IsTrue(Expired.Contains('187 days ago'), 'the age is measured from the pinned day: ' + Expired);
end;

procedure TDLV240clibugs24eCliTest.ReasonUnreviewed_BadPin_FallsBackToSystemDate;
begin
  Assert.IsTrue(Lint('not-a-date').Contains(RULE_RU), 'a malformed pin is ignored: the stamp is expired on the system date');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV240clibugs24eCliTest);

end.
