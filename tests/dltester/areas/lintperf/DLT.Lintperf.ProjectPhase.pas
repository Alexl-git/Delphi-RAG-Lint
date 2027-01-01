unit DLT.Lintperf.ProjectPhase;

/// <summary>lint-all's project-phase hot spots of 1.68 LINTPERF3 stay fixed, the profile names them, and a
/// lane's copy set never treats the run's --library-db as a sibling project.</summary>
/// <remarks>Shape checks with a POSITIVE CONTROL each (the counter over a copy of the source with the
/// offending call put back must see it): the ui-call seed scan compiles DIALOG_RE once, not once per body
/// line; TUsesAuditor reads symbols a file at a time; the DI reachability walk reads the call index once,
/// not one scan of every reference per BFS level, and memoises SymbolIdsNamed. Behaviour checks on the
/// launched engine: DRAGLINT_PROFILE prints a 'v151 project checks' phase and per-lane rows (the v151
/// CheckProject lanes were charged to doc-drift, the per-file lanes to DeadCodeChecker.Check), and a
/// --library-db that sits beside a --db copy is not discovered as a peer while a project copy given with --shared-db
/// is (2.8: no database is a peer for its place alone). Category lintperf.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>1.68 LINTPERF3 guards: APP2 seed scan, uses auditor, DI walk, profile split, library peer.</summary>
  [TestFixture]
  [Category('lintperf')]
  TDLLintperfProjectPhaseTest = class
  strict private
    FWork: string;
    FDb: string;
    FLibDb: string;
    FIndexCode: Integer;
    class function Src(const pRel: string): string; static;
    class function Count(const pText, pPattern: string): Integer; static;
    function LintAll(const pEnvName, pEnvValue: string; const pExtra: array of string): string;
  public
    /// <summary>Indexes the fixture project and its library folder into one copy-set folder.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>APP2: no TRegEx class-function call over a body line; one compiled regex per seed scan.</summary>
    [Test] procedure App2DialogRegexCompiledOnce;
    /// <summary>APP2 control: the per-line class-function call put back is counted.</summary>
    [Test] procedure App2ControlSeesPerLineRegex;
    /// <summary>Uses auditor: the store's GetSymbolById is called only inside the block cache.</summary>
    [Test] procedure UsesAuditorOneSymbolReadSite;
    /// <summary>Uses auditor control: a direct GetSymbolById put back is counted.</summary>
    [Test] procedure UsesAuditorControlSeesDirectRead;
    /// <summary>DI: IsLive asks the call index, not a per-level scan of every reference; SymbolIdsNamed is memoised.</summary>
    [Test] procedure DiWalkReadsCallIndexOnce;
    /// <summary>DI control: the per-level reference query put back is counted.</summary>
    [Test] procedure DiControlSeesPerLevelScan;
    /// <summary>handler-never-raised (OOA2): the per-file check asks TypeIsUsed through the run-scoped memo.</summary>
    [Test] procedure Ooa2TypeIsUsedMemoised;
    /// <summary>OOA2 control: a direct per-spot TypeIsUsed put back is counted.</summary>
    [Test] procedure Ooa2ControlSeesDirectQuery;
    /// <summary>The fixture indexes with exit 0 (project and library).</summary>
    [Test] procedure FixtureIndexes;
    /// <summary>DRAGLINT_PROFILE: the v151 project lanes have their own phase and per-lane rows, and the
    /// per-file v151 lanes their own scan slot.</summary>
    [Test] procedure ProfileSplitsV151Rows;
    /// <summary>A --library-db beside the --db copy is no peer; a project copy given with --shared-db is.</summary>
    [Test] procedure LibraryBesideCopyIsNoPeer;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir;

const
  APP2_UNIT = 'src\lint\v152\DRagLint.V152.APP2.Support.pas';
  AUDIT_UNIT = 'src\lint\DRagLint.Lint.UsesAudit.pas';
  DI_UNIT = 'src\lint\v164\DRagLint.V164.DI.Project.pas';
  OOA2_UNIT = 'src\lint\v156\DRagLint.V156.OOA2.Support.pas';
  OOA2_DIRECT_RE = 'if TypeIsUsed\(ACtx\.Store';
  APP2_LINE_RE = 'TRegEx\.IsMatch\(Lines\[';
  AUDIT_READ_RE = 'FStore\.GetSymbolById\(';
  DI_LEVEL_RE = 'WHERE lower\(r\.name_text\) IN \(';
  INDEX_TIMEOUT_MS = 120000;
  LINT_TIMEOUT_MS = 180000;
  PEER_RULE = 'unused-global';
  FIXTURE_DPR =
    'program LpCon;'#13#10 +
    '{$APPTYPE CONSOLE}'#13#10 +
    'uses'#13#10 +
    '  LpUnit in ''LpUnit.pas'';'#13#10 +
    'begin'#13#10 +
    '  LpUnit.Run;'#13#10 +
    'end.'#13#10;
  FIXTURE_UNIT =
    'unit LpUnit;'#13#10 +
    'interface'#13#10 +
    'procedure Run;'#13#10 +
    'var'#13#10 +
    '  GCount: Integer;'#13#10 +
    '  GUnused: Integer;  { an unused interface global: unused-global asks the peers about it }'#13#10 +
    'implementation'#13#10 +
    'uses'#13#10 +
    '  LpLib;'#13#10 +
    'procedure Run;'#13#10 +
    'begin'#13#10 +
    '  GCount:= LibValue;'#13#10 +
    'end;'#13#10 +
    'end.'#13#10;
  LIB_UNIT =
    'unit LpLib;'#13#10 +
    'interface'#13#10 +
    'function LibValue: Integer;'#13#10 +
    'implementation'#13#10 +
    'function LibValue: Integer;'#13#10 +
    'begin'#13#10 +
    '  Result:= 1;'#13#10 +
    'end;'#13#10 +
    'end.'#13#10;

class function TDLLintperfProjectPhaseTest.Src(const pRel: string): string;
begin
  Result:= TFile.ReadAllText(TDLPaths.Repo(pRel), TEncoding.ANSI);
end;

class function TDLLintperfProjectPhaseTest.Count(const pText, pPattern: string): Integer;
begin
  Result:= TRegEx.Matches(pText, pPattern).Count;
end;

procedure TDLLintperfProjectPhaseTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('lintperf-proj');
  var Prj: string:= TPath.Combine(FWork, 'prj');
  var Lib: string:= TPath.Combine(FWork, 'lib');
  var Dbs: string:= TPath.Combine(FWork, 'dbs');
  TDirectory.CreateDirectory(Prj);
  TDirectory.CreateDirectory(Lib);
  TDirectory.CreateDirectory(Dbs);
  TFile.WriteAllText(TPath.Combine(Prj, 'LpCon.dpr'), FIXTURE_DPR, TEncoding.ANSI);
  TFile.WriteAllText(TPath.Combine(Prj, 'LpUnit.pas'), FIXTURE_UNIT, TEncoding.ANSI);
  TFile.WriteAllText(TPath.Combine(Lib, 'LpLib.pas'), LIB_UNIT, TEncoding.ANSI);
  FDb:= TPath.Combine(Dbs, 'lpcon.sqlite');
  FLibDb:= TPath.Combine(Dbs, 'lplib.sqlite');
  FIndexCode:= TDLProcess.Run(TDLPaths.EngineExe, ['index', Lib, '--db', FLibDb], FWork, INDEX_TIMEOUT_MS).ExitCode;
  if FIndexCode = 0 then
    FIndexCode:= TDLProcess.Run(TDLPaths.EngineExe, ['index', Prj, '--db', FDb, '--library-db', FLibDb], FWork, INDEX_TIMEOUT_MS).ExitCode;
  { a second project copy beside the first: the positive control of the peer test }
  if FIndexCode = 0 then TFile.Copy(FDb, TPath.Combine(Dbs, 'lppeer.sqlite'));
end;

procedure TDLLintperfProjectPhaseTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

function TDLLintperfProjectPhaseTest.LintAll(const pEnvName, pEnvValue: string; const pExtra: array of string): string;
var
  Args: TArray<string>;
begin
  Args:= ['lint-all', '--db', FDb, '--library-db', FLibDb, '--json', '--quiet'];
  for var A: string in pExtra do Args:= Args + [A];
  SetEnvironmentVariable(PChar(pEnvName), PChar(pEnvValue));
  try
    Result:= TDLProcess.Run(TDLPaths.EngineExe, Args, FWork, LINT_TIMEOUT_MS).StdErr;
  finally
    SetEnvironmentVariable(PChar(pEnvName), nil);
  end;
end;

procedure TDLLintperfProjectPhaseTest.App2DialogRegexCompiledOnce;
begin
  var S: string:= Src(APP2_UNIT);
  Assert.AreEqual(0, Count(S, APP2_LINE_RE), 'TRegEx class-function calls over a body line');
  Assert.IsTrue(S.Contains('Re:= TRegEx.Create(DIALOG_RE, [roIgnoreCase]);') and S.Contains('PlainFileOf(Plain, Path, Re)'),
    'one compiled regex, the dialog lines read once per file');
end;

procedure TDLLintperfProjectPhaseTest.App2ControlSeesPerLineRegex;
begin
  var Bad: string:= Src(APP2_UNIT).Replace('ARe.IsMatch(Lines[I])', 'TRegEx.IsMatch(Lines[I], DIALOG_RE, [roIgnoreCase])');
  Assert.AreEqual(1, Count(Bad, APP2_LINE_RE), 'control: the per-line class-function call is counted');
end;

procedure TDLLintperfProjectPhaseTest.UsesAuditorOneSymbolReadSite;
begin
  var S: string:= Src(AUDIT_UNIT);
  Assert.AreEqual(1, Count(S, AUDIT_READ_RE), 'GetSymbolById call sites (only SymbolById)');
  Assert.IsTrue(S.Contains('FStore.FindSymbolsByFile(FStore.GetFilePath(Result.FileId))'), 'the block read');
end;

procedure TDLLintperfProjectPhaseTest.UsesAuditorControlSeesDirectRead;
begin
  var Bad: string:= Src(AUDIT_UNIT).Replace('Sm:= SymbolById(ARef.SymbolId);', 'Sm:= FStore.GetSymbolById(ARef.SymbolId);');
  Assert.AreEqual(2, Count(Bad, AUDIT_READ_RE), 'control: the direct read is counted');
end;

procedure TDLLintperfProjectPhaseTest.DiWalkReadsCallIndexOnce;
begin
  var S: string:= Src(DI_UNIT);
  Assert.AreEqual(0, Count(S, DI_LEVEL_RE), 'per-level reference scans in IsLive');
  Assert.IsTrue(S.Contains('if FBoundCallers <> nil then Exit;') and S.Contains('FIdsNamed.TryGetValue(ANorm + #1 + AKindsSql, Result)'),
    'the call index loads once and SymbolIdsNamed is memoised');
end;

procedure TDLLintperfProjectPhaseTest.DiControlSeesPerLevelScan;
begin
  var Bad: string:= Src(DI_UNIT).Replace('      LoadCallIndex;'#13#10,
    '      Q := Query(''SELECT 1 FROM refs r WHERE lower(r.name_text) IN ('' + Names + '')'');'#13#10);
  Assert.AreEqual(1, Count(Bad, DI_LEVEL_RE), 'control: the per-level scan is counted');
end;

procedure TDLLintperfProjectPhaseTest.Ooa2TypeIsUsedMemoised;
begin
  var S: string:= Src(OOA2_UNIT);
  Assert.AreEqual(0, Count(S, OOA2_DIRECT_RE), 'per-spot TypeIsUsed calls outside the memo');
  Assert.IsTrue(S.Contains('if TypeIsUsedMemo(ACtx.Store, Spot.Id) then Continue;') and S.Contains('V151RunGeneration'),
    'the run-scoped memo is asked');
end;

procedure TDLLintperfProjectPhaseTest.Ooa2ControlSeesDirectQuery;
begin
  var Bad: string:= Src(OOA2_UNIT).Replace('if TypeIsUsedMemo(ACtx.Store, Spot.Id)', 'if TypeIsUsed(ACtx.Store, Spot.Id)');
  Assert.AreEqual(1, Count(Bad, OOA2_DIRECT_RE), 'control: the direct per-spot query is counted');
end;

procedure TDLLintperfProjectPhaseTest.FixtureIndexes;
begin
  Assert.AreEqual(0, FIndexCode, 'index exit code');
end;

procedure TDLLintperfProjectPhaseTest.ProfileSplitsV151Rows;
begin
  Assert.AreEqual(0, FIndexCode, 'index exit code');
  var Err: string:= LintAll('DRAGLINT_PROFILE', '1', []);
  Assert.IsTrue(Err.Contains('-> doc-drift ...'), 'control: the profile ran (doc-drift phase). stderr: ' + Err);
  Assert.IsTrue(Err.Contains('-> v151 project checks ...'), 'v151 project phase row. stderr: ' + Err);
  Assert.IsTrue(Err.Contains('V151Dispatch.CheckFile'), 'per-file v151 scan slot');
  Assert.IsTrue(Err.Contains('v151 lane '), 'per-lane rows');
end;

procedure TDLLintperfProjectPhaseTest.LibraryBesideCopyIsNoPeer;
begin
  Assert.AreEqual(0, FIndexCode, 'index exit code');
  var Trace: string:= TPath.Combine(FWork, 'peer-trace.txt');
  var Config: string:= TPath.Combine(FWork, 'all-sections.json'); { peers are asked for interface names only (2.18) }
  TFile.WriteAllText(Config, '{"params":{"unused-global":{"sections":"all"}}}', TEncoding.ASCII);
  LintAll('DRAGLINT_PEER_TRACE', Trace, ['--config', Config, '--rule', PEER_RULE, '--shared-db', TPath.Combine(ExtractFilePath(FDb), 'lppeer.sqlite')]);
  var T: string:= if TFile.Exists(Trace) then TFile.ReadAllText(Trace) else '';
  Assert.IsTrue(T.Contains('sibling-discovered lppeer ->'), 'control: the project copy given with --shared-db is a peer. trace: ' + T);
  Assert.IsFalse(T.Contains('sibling-discovered lplib ->'), 'the --library-db beside --db was discovered as a peer. trace: ' + T);
  Assert.IsFalse(T.Contains('sibling-open ' + FLibDb), 'the --library-db was opened as a sibling. trace: ' + T);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLLintperfProjectPhaseTest);

end.
