unit DLT.T3s2.LkProof;

/// <summary>Twin of run_v163_LK_PROOF.ps1 (1.63 lane LK-PROOF, K5 server route proof; 36 checks): the K6 / K5 unit checks of tests\fieldrepo\LookupSourceTests.exe (24 PASS lines,
/// one test each, plus its SUMMARY and the count), `repo lookup-source --server-unit` prints `server: route for &lt;T&gt; proved | not served | not known`,
/// the K6 form read resolves PROVED end to end on a 1.63 index, `--tables` with --server-unit is refused,
/// and the NO-INDEX output (text and normalised json) is byte-identical to the 1.62.0-alpha goldens expected-noindex.txt / .json (with a one-byte positive control).</summary>
/// <remarks>36 checks -> 36 tests (24 unit-exe PASS lines, the exe's SUMMARY and count, 10 verb checks).
/// The unit exe is built with dcc64 by build\_build_fieldrepo_lookupsrc_tests_local.bat through the dcc gate (DLT.T4e.Dcc; reused when fresh),
/// run with the engine's folder first on PATH and the arguments of the runner (basic index, fixture, v163 index, fixture, extractor minimum, pre-1.63 index).
/// The pre-1.63 index needs an engine older than 1.63.0: DRAGLINT_OLD_EXE when it is older,
/// else the newest sibling rel-<ver> release engine below 1.63.0 (the runner's lib\OldEngineBelow.ps1 search, ported);
/// none = the runner's closed-gate-only path (the unit exe then prints FAIL for its pre-1.63 lines, as for the runner). The runner uses the checkout's src\cli engine;
/// the twin uses the engine the tester is given (DLTESTER_ENGINE_EXE), SPAWNED.
/// The fixture tests\fixtures\fieldrepo\lookupsrc\index-v163 is copied into a scratch folder (the golden json names the fixture folder, normalised to &lt;FIX&gt; as the runner does).
/// Lane mode (an engine stamping v below 1.63.0) is kept: the K6 verb check then expects the closed fact gate (FILTERED) as the runner. Category t3s2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v163_LK_PROOF.ps1 twin (verb part).</summary>
  [TestFixture]
  [Category('t3s2')]
  TDLT3s2LkProofTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the verb part once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner (verb part).</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1LkProofCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.T4e.Dcc,
  DLT.Paths,
  DLT.Process,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T3s2.Common;

const
  /// <summary>Releases are ordered as major * 1000000 + minor * 1000 + patch.</summary>
  CVerMajor = 1_000_000;
  CVerMinor = 1_000;
  /// <summary>1.63.0: the first release that has the 1.63 facts.</summary>
  CBelowVer = 1 * CVerMajor + 63 * CVerMinor;
  CExeTimeoutMs = 300_000;
  CLogTail = 2000;

/// <summary>The release number of a drag-lint.exe (its --version), 0 when it prints none.</summary>
function ExeVersion(const pExe: string): Integer;
begin
  var Mt: TMatch:= TRegEx.Match(TDLProcess.Run(pExe, ['--version'], '', 60000).Both, '(\d+)\.(\d+)\.(\d+)');
  Result:= 0;
  if Mt.Success then
    Result:= StrToInt(Mt.Groups[1].Value) * CVerMajor + StrToInt(Mt.Groups[2].Value) * CVerMinor + StrToInt(Mt.Groups[3].Value);
end;

/// <summary>The pre-1.63 engine of the runner's lib\OldEngineBelow.ps1 -Below 1.63.0: DRAGLINT_OLD_EXE when older, else the newest release engine below, beside it or in TDLPaths.FrozenReleases, else ''.</summary>
function OldEngineBelow163: string;
begin
  Result:= '';
  var Env: string:= GetEnvironmentVariable('DRAGLINT_OLD_EXE');
  if (Env = '') or not TFile.Exists(Env) then
    Exit;
  var V0: Integer:= ExeVersion(Env);
  if (V0 > 0) and (V0 < CBelowVer) then
    Exit(TPath.GetFullPath(Env));
  var Root: string:= TPath.GetDirectoryName(TPath.GetDirectoryName(TPath.GetDirectoryName(TPath.GetFullPath(Env))));
  var BestV: Integer:= 0;
  var Dirs: TArray<string>:= TDirectory.GetDirectories(Root, 'rel-*');
  if TDirectory.Exists(TDLPaths.FrozenReleases) then Dirs:= Dirs + TDirectory.GetDirectories(TDLPaths.FrozenReleases, 'rel-*');
  for var D: string in Dirs do
  begin
    var Mt: TMatch:= TRegEx.Match(TPath.GetFileName(D), '^rel-(\d+)\.(\d+)\.(\d+)');
    if not Mt.Success then
      Continue;
    var V: Integer:= StrToInt(Mt.Groups[1].Value) * CVerMajor + StrToInt(Mt.Groups[2].Value) * CVerMinor + StrToInt(Mt.Groups[3].Value);
    var Cand: string:= TPath.Combine(D, 'drag-lint-v' + TPath.GetFileName(D).Substring(Length('rel-')) + '-win64\drag-lint.exe');
    if (V < CBelowVer) and (V > BestV) and TFile.Exists(Cand) then
    begin
      Result:= Cand;
      BestV:= V;
    end;
  end;
end;

/// <summary>The engine's stdout as lines joined by LF (the runners' `$o -join "n"`).</summary>
function Lf(const pText: string): string;
begin
  Result:= pText.Replace(#13#10, #10);
end;

/// <summary>Whether the extractor version stamp is below 1.63.0 (the runner's lane mode).</summary>
function BelowRelease163(const pVer: string): Boolean;
begin
  var Parts: TArray<string>:= pVer.Split(['-'])[0].Split(['.']);
  var Major: Integer:= StrToIntDef(Parts[0], 0);
  var Minor: Integer:= (if Length(Parts) > 1 then StrToIntDef(Parts[1], 0) else 0);
  Result:= (Major < 1) or ((Major = 1) and (Minor < 63));  // dl:ok large-magic-number@3792, magic-literal@3792 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
end;

/// <summary>Whether the unit exe printed the line PASS <pId>.</summary>
function PassLine(const pLines: TArray<string>; const pId: string): Boolean;
begin
  Result:= False;
  for var L: string in pLines do
    if L.TrimRight = 'PASS ' + pId then
      Exit(True);
end;

/// <summary>The 24 PASS lines (after `PASS `) LookupSourceTests.exe prints for V163 / K5 when every check holds and a pre-1.63 index is given.</summary>
function UnitLabels: TArray<string>;
begin
  Result:= ['V163 X6-1 Mentions qryUnits: Filtered with access read', 'V163 X6-1 UNITS (if qryUnits.Filtered): PROVED',
    'V163 X6-1 twin UNITW (qryUnitW.Filtered := True): FILTERED', 'V163 X6-1 pre-1.63 index: UNITS stays FILTERED (doubt kept)',
    'V163 X6-1 version gate closed: UNITS stays FILTERED', 'V163 X6-3 CUSTOMER (SQL.Text := the same unfiltered SELECT): PROVED',
    'V163 X6-3 twin CUSTF (SQL.Text := GetSql, not foldable): RANKED', 'V163 X6-3 twin CUSTW (SQL.Text := a SELECT with WHERE): FILTERED',
    'V163 X6-3 pre-1.63 index: CUSTOMER stays RANKED', 'V163 X6-3 version gate closed: CUSTOMER stays RANKED',
    'V163 X6-5 OPENS (Open( over two lines): RANKED', 'V163 X6-5 twin OPENZ (Open;): PROVED',
    'V163 X6-5 pre-1.63 index: OPENS RANKED (the line read sees the open parenthesis)',
    'V163 K5 ITEMS: dmA (before the form) beats dmB (after it): PROVED dmA.qryItems, checked',
    'V163 K5 twin TWINS: dmA and dmC both before the form: RANKED 2 equal candidates',
    'V163 X6-2 CODES: FMTCodes (LoadOne, roles proved, empty where) PROVED',
    'V163 X6-2 twin CODEG: FMTCodeG (LoadTwo, payload built by Build) RANKED, roles guessed',
    'V163 X6-2 pre-1.63 index: CODES RANKED (roles guessed)', 'K5 route: UNITS in DL-LOOKUP-TABLES -> proved',
    'K5 route: the region lists CODES, UNITS', 'K5 route: ITEMS not in the region -> not served',
    'K5 route: no region -> unknown, never proved (the table text alone is not a proof)', 'K5 route: unterminated region -> unknown',
    'K5 route: missing unit -> unknown'];
end;

procedure TDLT3s2LkProofTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s2lkproof');
  try
    Fx.CopyFixture('tests\fixtures\fieldrepo\lookupsrc\index-v163', 'fix');
    var Fix: string:= Fx.P('fix');
    var DbNew: string:= Fx.P('index-v163.sqlite');
    TT3.Go(Fx, ['index', '--project', Fix + '\LookupV163.dpr', '--db', DbNew]);
    if not TFile.Exists(DbNew) then
      raise EFileNotFoundException.Create('LK-PROOF: no index built: ' + DbNew);
    // the extractor stamp of THIS engine (lane mode until EXT-PIN)
    var Fp: TTwinRows:= TT3.Sql(Fx, DbNew, 'SELECT value FROM schema_meta WHERE key = ''indexer_fingerprint''');
    var Ver: string:= '';
    for var Part: string in Fp.Cell(0, 'value').Split([';']) do
      if Part.StartsWith('v=') and (Ver = '') then
        Ver:= Part.Substring(2);
    if Ver = '' then
      raise EArgumentException.Create('LK-PROOF: the extractor version of the fixture index is not readable');
    var LaneMode: Boolean:= BelowRelease163(Ver);

    // K6 + K5 unit checks: LookupSourceTests.exe built with dcc64, run on the basic and the v163 fixture index
    var Bat: string:= TDLPaths.Repo('build\_build_fieldrepo_lookupsrc_tests_local.bat');
    var UnitExe: string:= TDLPaths.Repo('tests\fieldrepo\LookupSourceTests.exe');
    if not TT4eDcc.Fresh(UnitExe, Bat, [TDLPaths.Repo('src'), TPath.GetDirectoryName(UnitExe)]) then
    begin
      var B: TDLProcResult:= TT4eDcc.RunRepoBat(Bat, []);
      if not TT4eDcc.BuildOk(B.Both, ['BUILD_EXITCODE=0'], '\[dcc\w*\] Error|: error ') then
        raise EInvalidOpException.Create('LK-PROOF: the test runner did not build: ' + Copy(B.Both, Length(B.Both) - CLogTail, CLogTail));
    end;
    Fx.CopyFixture('tests\fixtures\fieldrepo\lookupsrc\index-basic', 'fixb');
    var DbBasic: string:= Fx.P('index-basic.sqlite');
    TT3.Go(Fx, ['index', '--project', Fx.P('fixb') + '\LookupFix.dpr', '--db', DbBasic]);
    var DbOld: string:= '-';
    var OldExe: string:= OldEngineBelow163;
    if OldExe <> '' then
    begin
      DbOld:= Fx.P('index-v163-old.sqlite');
      TDLProcess.Run(OldExe, ['index', '--project', Fix + '\LookupV163.dpr', '--db', DbOld], Fx.Work, CExeTimeoutMs);
      if not TFile.Exists(DbOld) then
        raise EFileNotFoundException.Create('LK-PROOF: no index built: ' + DbOld);
    end;
    var Min: string:= (if LaneMode then Ver else '-');
    var OldPath: string:= GetEnvironmentVariable('PATH');
    SetEnvironmentVariable('PATH', PChar(TPath.GetDirectoryName(TT3.Exe) + ';' + OldPath));
    var UR: TDLProcResult;
    try
      UR:= TDLProcess.Run(UnitExe, [DbBasic, Fx.P('fixb'), DbNew, Fix, Min, DbOld], Fx.Work, CExeTimeoutMs);
    finally
      SetEnvironmentVariable('PATH', PChar(OldPath));
    end;
    var Lines: TArray<string>:= Lf(UR.Both).Split([#10]);
    var Ran: Integer:= 0;
    var Summary: string:= '';
    for var L: string in Lines do
    begin
      if TRegEx.IsMatch(L, '^PASS (V163|K5)') then
        Inc(Ran);
      if L.StartsWith('SUMMARY ') then
        Summary:= L.TrimRight;
    end;
    for var Id: string in UnitLabels do
      FRec.Add(Id, PassLine(Lines, Id), 'unit exe output:'#10 + Lf(UR.Both));
    FRec.Add('unit checks: SUMMARY fail=0 and exit 0', (UR.ExitCode = 0) and (Summary <> '') and TRegEx.IsMatch(Summary, 'fail=0\b'), 'exit=' + UR.ExitCode.ToString + ' ' + Summary);
    FRec.Add('unit checks: the 1.63 / K5 checks ran (24 PASS)', Ran = Length(UnitLabels), 'got ' + Ran.ToString);

    var RepoFile: string:= Fx.P('fix.dlrepo');
    var Form: string:= Fix + '\forms\uOrders.dfm';
    var Served: string:= Fix + '\server\served\uDLLookupCache_SERVER.PAS';
    var NoRegion: string:= Fix + '\server\noregion\uDLLookupCache_SERVER.PAS';
    TT3.Go(Fx, ['repo', 'init', '--repo', RepoFile]);
    TT3.Go(Fx, ['repo', 'read-dfm', '--repo', RepoFile, '--dfm', Form, '--direction', 'dfm-to-repo', '--apply']);

    var R: TDLProcResult:= TT3.Go(Fx, ['repo', 'lookup-source', '--repo', RepoFile, '--form', Form, '--db', DbNew, '--server-unit', Served]);
    var Out1: string:= Lf(R.StdOut);
    FRec.Add('K5 verb: --form + --server-unit (UNITS listed): server: route for UNITS proved', (R.ExitCode = 0) and
      TRegEx.IsMatch(Out1, '(?m)^  server: route for UNITS proved \(uDLLookupCache_SERVER\.PAS\)$', [roIgnoreCase]), Out1);
    R:= TT3.Go(Fx, ['repo', 'lookup-source', '--repo', RepoFile, '--table', 'ITEMS', '--db', DbNew, '--server-unit', Served]);
    Out1:= Lf(R.StdOut);
    FRec.Add('K5 verb: --table ITEMS (not listed): server: route for ITEMS not served', (R.ExitCode = 0) and
      TRegEx.IsMatch(Out1, '(?m)^server: route for ITEMS not served \(uDLLookupCache_SERVER\.PAS\)$', [roIgnoreCase]), Out1);
    R:= TT3.Go(Fx, ['repo', 'lookup-source', '--repo', RepoFile, '--table', 'UNITS', '--db', DbNew, '--server-unit', NoRegion]);
    Out1:= Lf(R.StdOut);
    FRec.Add('K5 verb: no region: server: route for UNITS not known -- <reason>, exit 0', (R.ExitCode = 0) and
      TRegEx.IsMatch(Out1, '(?m)^server: route for UNITS not known -- .*DL-LOOKUP-TABLES', [roIgnoreCase]), Out1);
    R:= TT3.Go(Fx, ['repo', 'lookup-source', '--repo', RepoFile, '--form', Form, '--db', DbNew]);
    Out1:= Lf(R.StdOut);
    FRec.Add('K5 verb: without --server-unit no server line (control)', (R.ExitCode = 0) and not Out1.Contains('server: route'), Out1);
    // the verb opens the index with the default fact gate: end to end only after EXT-PIN
    if not LaneMode then
      FRec.Add('K6 verb: UNITS read through if X.Filtered resolves PROVED end to end', TRegEx.IsMatch(Out1, 'status: PROVED  dmA\.qryUnits', [roIgnoreCase]), Out1)
    else
      FRec.Add('K6 verb: UNITS read through if X.Filtered resolves PROVED end to end', TRegEx.IsMatch(Out1, '-  filtered  dmA\.qryUnits', [roIgnoreCase]),
        'LANE MODE (stamp v=' + Ver + '): the default fact gate stays closed -- UNITS FILTERED, as 1.62; ' + Out1);

    R:= TT3.Go(Fx, ['repo', 'lookup-source', '--repo', RepoFile, '--form', Form, '--db', DbNew, '--server-unit', Served, '--json']);
    var Route, RTable: string;
    var J: TJSONValue:= TT3s2.Json(R.StdOut);
    try
      var Lk: TArray<TJSONObject>:= C4Objs(J, 'lookups');
      if Length(Lk) > 0 then
      begin
        Route:= C4Str(Lk[0].FindValue('server'), 'route');
        RTable:= C4Str(Lk[0].FindValue('server'), 'table');
      end;
    finally
      J.Free;
    end;
    FRec.Add('K5 verb: --json carries lookups[0].server.route = proved', (Route = 'proved') and (RTable = 'UNITS'), R.StdOut);
    R:= TT3.Go(Fx, ['repo', 'lookup-source', '--repo', RepoFile, '--tables', '--server-unit', Served]);
    FRec.Add('K5 verb: --server-unit with --tables is refused (exit 1)', R.ExitCode = 1, R.StdOut);

    // the no-index path is byte-identical to 1.62.0-alpha
    var Txt: TDLProcResult:= TT3.Go(Fx, ['repo', 'lookup-source', '--repo', RepoFile, '--form', Form, '--explain']);
    var Jsn: TDLProcResult:= TT3.Go(Fx, ['repo', 'lookup-source', '--repo', RepoFile, '--form', Form, '--explain', '--json']);
    var Want: TBytes:= TFile.ReadAllBytes(Fix + '\expected-noindex.txt');
    var Got: TBytes:= TEncoding.UTF8.GetBytes(Txt.StdOut);
    FRec.Add('NO-INDEX GOLDEN: text output byte-identical to 1.62.0-alpha', C4SameBytes(Want, Got), 'got:'#10 + Txt.StdOut);
    var GotJson: string:= Jsn.StdOut.Replace(Fix.Replace('\', '\\'), '<FIX>');
    GotJson:= TRegEx.Replace(GotJson, 'REVIEWED \d{4}-\d\d-\d\d', 'REVIEWED <date>');
    var WantJson: string:= TFile.ReadAllText(Fix + '\expected-noindex.json');
    FRec.Add('NO-INDEX GOLDEN: --json output identical to 1.62.0-alpha (paths / date normalised)', GotJson = WantJson, GotJson);
    // positive control of the golden: an output that differs by one byte must fail the comparison
    var Mut: TBytes:= Copy(Got);
    if Length(Mut) > 0 then
      Mut[0]:= (Mut[0] + 1) mod 128;  // dl:ok magic-literal@a056 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('NO-INDEX GOLDEN control: a one-byte change is detected', (Length(Mut) > 0) and not C4SameBytes(Want, Mut), '');
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s2LkProofTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s2LkProofTest.T1LkProofCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1LkProofCheck', UnitLabels + ['unit checks: SUMMARY fail=0 and exit 0', 'unit checks: the 1.63 / K5 checks ran (24 PASS)', 'K5 verb: --form + --server-unit (UNITS listed): server: route for UNITS proved', 'K5 verb: --table ITEMS (not listed): server: route for ITEMS not served',
    'K5 verb: no region: server: route for UNITS not known -- <reason>, exit 0', 'K5 verb: without --server-unit no server line (control)',
    'K6 verb: UNITS read through if X.Filtered resolves PROVED end to end', 'K5 verb: --json carries lookups[0].server.route = proved',
    'K5 verb: --server-unit with --tables is refused (exit 1)', 'NO-INDEX GOLDEN: text output byte-identical to 1.62.0-alpha',
    'NO-INDEX GOLDEN: --json output identical to 1.62.0-alpha (paths / date normalised)', 'NO-INDEX GOLDEN control: a one-byte change is detected']);
  TDUnitX.RegisterTestFixture(TDLT3s2LkProofTest);

end.
