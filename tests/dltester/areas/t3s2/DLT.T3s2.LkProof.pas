unit DLT.T3s2.LkProof;

/// <summary>Twin of the verb part of run_v163_LK_PROOF.ps1 (1.63 lane LK-PROOF, K5 server route proof): `repo lookup-source --server-unit` prints `server: route for &lt;T&gt; proved | not served | not known`, the K6 form read resolves PROVED end to end on a 1.63 index, `--tables` with --server-unit is refused, and the NO-INDEX output (text and normalised json) is byte-identical to the 1.62.0-alpha goldens expected-noindex.txt / .json (with a one-byte positive control).</summary>
/// <remarks>PARTIAL: 10 of the runner's 12 checks. The runner's two unit checks run tests\fieldrepo\LookupSourceTests.exe, built with dcc64 by build\_build_fieldrepo_lookupsrc_tests_local.bat (a compiled helper exe is outside the twin rules; they stay in the runner). The runner uses the checkout's src\cli engine; the twin uses the engine the tester is given (DLTESTER_ENGINE_EXE), SPAWNED. The fixture tests\fixtures\fieldrepo\lookupsrc\index-v163 is copied into a scratch folder (the golden json names the fixture folder, normalised to &lt;FIX&gt; as the runner does). Lane mode (an engine stamping v below 1.63.0) is kept: the K6 verb check then expects the closed fact gate (FILTERED) as the runner. Category t3s2.</remarks>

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
  DLT.Process,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T3s2.Common;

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
  TC4Registry.Add('T1LkProofCheck', ['K5 verb: --form + --server-unit (UNITS listed): server: route for UNITS proved', 'K5 verb: --table ITEMS (not listed): server: route for ITEMS not served',
    'K5 verb: no region: server: route for UNITS not known -- <reason>, exit 0', 'K5 verb: without --server-unit no server line (control)',
    'K6 verb: UNITS read through if X.Filtered resolves PROVED end to end', 'K5 verb: --json carries lookups[0].server.route = proved',
    'K5 verb: --server-unit with --tables is refused (exit 1)', 'NO-INDEX GOLDEN: text output byte-identical to 1.62.0-alpha',
    'NO-INDEX GOLDEN: --json output identical to 1.62.0-alpha (paths / date normalised)', 'NO-INDEX GOLDEN control: a one-byte change is detected']);
  TDUnitX.RegisterTestFixture(TDLT3s2LkProofTest);

end.
