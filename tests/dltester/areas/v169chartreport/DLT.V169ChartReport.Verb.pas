unit DLT.V169ChartReport.Verb;

/// <summary>1.69 CHART-REPORT: `drag-lint report` on an indexed fixture project -- own code is what the .dpr names,
/// a unit found beside it but not named (lib\stublib) is a library stub: never a god node although twelve routines
/// call it, counted in the excluded block instead; the back call core -> ui is against the flow; text, JSON, DOT and
/// the usage errors.</summary>
/// <remarks>Fixture: src\app.dpr names core\hub.pas, ui\callers.pas and third_party\vend.pas (vendored: library).
/// callers.C1..C12 each call hub.Ping, stublib.Log and vend.V; hub.Back calls callers.C1. Indexed once (in-process engine, --library-db none).</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Verb-level report tests.</summary>
  [TestFixture]
  [Category('v169chartreport')]
  TDLV169ChartReportVerbTest = class
  strict private
    FWork: string;
    FDb: string;
    function Report(const pArgs: array of string): string;
    /// <summary>Writes noin\ (prog.dpr naming alpha bare and beta with an in-clause; gamma beside, not named) and
    /// indexes it.</summary>
    /// <returns>The index path.</returns>
    function WriteNoInFixture: string;
  public
    /// <summary>Writes and indexes the fixture.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>--json: hub.Ping is the god node (12 callers, widely-used); stublib.Log is not a node; excluded counts
    /// one library file and the 12 calls into it; scope = the project file's members.</summary>
    [Test] procedure JsonGodNodeStubExcluded;
    /// <summary>--json: hub.Back -> callers.C1 is the against-flow surprise (core -> ui once, ui -> core 12 times).</summary>
    [Test] procedure JsonAgainstFlow;
    /// <summary>Text: the four blocks in order, the stub line, no stublib row.</summary>
    [Test] procedure TextBlocks;
    /// <summary>--format dot: the shared writer's folder map, core -> ui highlighted.</summary>
    [Test] procedure DotMap;
    /// <summary>No --db, a missing file and a bad --format are exit 2 with an ERROR line.</summary>
    [Test] procedure UsageErrors;
    /// <summary>--render: a Graphviz bundle (BUNDLE line, index.html with the SVG). SKIP note without Graphviz.</summary>
    [Test] procedure RenderBundle;
    /// <summary>1.70 row (e): a .dpr that names its units WITHOUT `in '...'` (YADF's style) still makes them own code:
    /// membership comes from the index's resolution of the program uses, not from the in-clause. A unit beside the
    /// .dpr that it does not name stays library; an RTL-style name the index cannot resolve adds nothing.</summary>
    [Test] procedure UsesWithoutInClauseAreOwn;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  Winapi.Windows,
  DLT.Engine,
  DLT.DotExe,
  DLT.WorkDir;

const
  LIB_NONE = 'none';
  CALLERS = 12;
  /// <summary>UsesWithoutInClauseAreOwn: prog.dpr, alpha.pas (no in-clause), beta.pas (in-clause).</summary>
  NOIN_OWN_FILES = 3;
  /// <summary>UsesWithoutInClauseAreOwn: alpha.A, beta.B.</summary>
  NOIN_OWN_ROUTINES = 2;

function TDLV169ChartReportVerbTest.Report(const pArgs: array of string): string;
var
  R: TDLRunResult;
begin
  R:= TDLEngine.Run(pArgs, FWork);
  Result:= R.StdOut;
  Assert.AreEqual(0, R.ExitCode, 'exit code; stderr: ' + R.StdErr + ' stdout: ' + R.StdOut);
end;

procedure TDLV169ChartReportVerbTest.SetupFixture;
var
  Decl, Impl: string;
  I: Integer;
begin
  FWork:= TDLWorkDir.New('v169-chartreport');
  var Src: string:= TPath.Combine(FWork, 'src');
  TDirectory.CreateDirectory(TPath.Combine(Src, 'core'));
  TDirectory.CreateDirectory(TPath.Combine(Src, 'ui'));
  TDirectory.CreateDirectory(TPath.Combine(Src, 'lib'));
  TDirectory.CreateDirectory(TPath.Combine(Src, 'third_party'));
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Src, 'third_party\vend.pas'), '''
      unit vend;

      interface

      procedure V;

      implementation

      procedure V;
      begin
      end;

      end.
      ''');
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Src, 'app.dpr'), '''
      program app;

      uses
        hub in 'core\hub.pas',
        callers in 'ui\callers.pas',
        vend in 'third_party\vend.pas';

      begin
      end.
      ''');
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Src, 'core\hub.pas'), '''
      unit hub;

      interface

      procedure Ping;
      procedure Back;

      implementation

      uses
        callers;

      procedure Ping;
      begin
      end;

      procedure Back;
      begin
        C1;
      end;

      end.
      ''');
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Src, 'lib\stublib.pas'), '''
      unit stublib;

      interface

      procedure Log;

      implementation

      procedure Log;
      begin
      end;

      end.
      ''');
  Decl:= '';
  Impl:= '';
  for I:= 1 to CALLERS do
  begin
    Decl:= Decl + Format('procedure C%d;', [I]) + sLineBreak;
    Impl:= Impl + Format('procedure C%d;', [I]) + sLineBreak + 'begin' + sLineBreak + '  Ping;' + sLineBreak +
      '  Log;' + sLineBreak + '  V;' + sLineBreak + 'end;' + sLineBreak + sLineBreak;
  end;
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Src, 'ui\callers.pas'), 'unit callers;' + sLineBreak + sLineBreak +
    'interface' + sLineBreak + sLineBreak + Decl + sLineBreak + 'implementation' + sLineBreak + sLineBreak +
    'uses' + sLineBreak + '  hub, stublib, vend;' + sLineBreak + sLineBreak + Impl + 'end.' + sLineBreak);
  FDb:= TPath.Combine(FWork, 'r.sqlite');
  TDLEngine.Run(['index', Src, '--db', FDb, '--library-db', LIB_NONE, '--quiet'], FWork);
end;

procedure TDLV169ChartReportVerbTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLV169ChartReportVerbTest.JsonGodNodeStubExcluded;
begin
  var S:= Report(['report', '--db', FDb, '--json']);
  var V:= TJSONObject.ParseJSONValue(S);
  try
    Assert.IsNotNull(V, 'parses: ' + S);
    var O:= V as TJSONObject;
    Assert.AreEqual(1, O.GetValue<Integer>('god_nodes.total'), S);
    Assert.AreEqual('hub.Ping', O.GetValue<string>('god_nodes.rows[0].name'), S);
    Assert.AreEqual(CALLERS, O.GetValue<Integer>('god_nodes.rows[0].fan_in'), S);
    Assert.AreEqual('widely-used', O.GetValue<string>('god_nodes.rows[0].role'), S);
    Assert.IsFalse(S.Contains('stublib.Log'), 'the library stub is never a node: ' + S);
    Assert.IsFalse(S.Contains('vend.V'), 'vendored third_party code named by the .dpr is library too: ' + S);
    Assert.AreEqual(2, O.GetValue<Integer>('excluded.library_files'), S);
    Assert.AreEqual(2, O.GetValue<Integer>('excluded.library_routines'), S);
    Assert.AreEqual(2 * CALLERS, O.GetValue<Integer>('excluded.calls_into_library'), S);
    Assert.AreEqual(3, O.GetValue<Integer>('scope.own_files'), S);  // dl:ok magic-literal@7341 -- REVIEWED 2026-12-15 v169 INT-ROLL6: fixture size or expected value of this test
    Assert.IsTrue(O.GetValue<string>('scope.rule').Contains('project file'), S);
  finally
    V.Free;
  end;
end;

procedure TDLV169ChartReportVerbTest.JsonAgainstFlow;
begin
  var S:= Report(['report', '--db', FDb, '--json']);
  var V:= TJSONObject.ParseJSONValue(S);
  try
    var O:= V as TJSONObject;
    Assert.AreEqual(1, O.GetValue<Integer>('surprising.total'), S);
    Assert.AreEqual('against-flow', O.GetValue<string>('surprising.rows[0].reason'), S);
    Assert.AreEqual('hub.Back', O.GetValue<string>('surprising.rows[0].caller'), S);
    Assert.AreEqual('callers.C1', O.GetValue<string>('surprising.rows[0].callee'), S);
    Assert.AreEqual('core', O.GetValue<string>('surprising.rows[0].from_cluster'), S);
    Assert.AreEqual('ui', O.GetValue<string>('surprising.rows[0].to_cluster'), S);
    Assert.AreEqual(CALLERS, O.GetValue<Integer>('surprising.rows[0].reverse_calls'), S);
  finally
    V.Free;
  end;
end;

procedure TDLV169ChartReportVerbTest.TextBlocks;
begin
  var S:= Report(['report', '--db', FDb]);
  var PScope:= S.IndexOf('scope:');
  var PExcl:= S.IndexOf('excluded');
  var PGod:= S.IndexOf('god nodes');
  var PUnits:= S.IndexOf('god units');
  var PSurp:= S.IndexOf('surprising connections');
  Assert.IsTrue((PScope >= 0) and (PScope < PExcl) and (PExcl < PGod) and (PGod < PUnits) and (PUnits < PSurp),
    'blocks in order: ' + S);
  Assert.IsTrue(S.Contains('2 library files'), S);
  Assert.IsTrue(S.Contains('hub.Ping'), S);
  Assert.IsFalse(S.Contains('stublib.Log'), S);
end;

procedure TDLV169ChartReportVerbTest.DotMap;
begin
  var S:= Report(['report', '--db', FDb, '--format', 'dot']);
  Assert.IsTrue(S.Contains('shared report DOT writer'), S);
  Assert.IsTrue(S.Contains('"core" -> "ui" [label="surprising", color="#d62728"'), S);
  Assert.IsTrue(S.Contains('"ui" -> "core" [label="x12", weight=12];'), S);
end;

procedure TDLV169ChartReportVerbTest.UsageErrors;
begin
  var R:= TDLEngine.Run(['report'], FWork);
  Assert.AreEqual(2, R.ExitCode, R.Both);
  Assert.IsTrue(R.Both.Contains('ERROR: report requires --db'), R.Both);
  R:= TDLEngine.Run(['report', '--db', TPath.Combine(FWork, 'none.sqlite')], FWork);
  Assert.AreEqual(2, R.ExitCode, R.Both);
  Assert.IsTrue(R.Both.Contains('database not found'), R.Both);
  R:= TDLEngine.Run(['report', '--db', FDb, '--format', 'mermaid'], FWork);
  Assert.AreEqual(2, R.ExitCode, R.Both);
  Assert.IsTrue(R.Both.Contains('--format text|json|dot'), R.Both);
end;

procedure TDLV169ChartReportVerbTest.RenderBundle;
begin
  var Dot:= DotExe;
  if Dot = '' then
  begin
    Assert.Pass('SKIP: ' + DotSkipReason);
    Exit;
  end;
  var Old:= GetEnvironmentVariable('DRAGLINT_DOT');
  SetEnvironmentVariable('DRAGLINT_DOT', PChar(Dot));
  try
    var Dir:= TPath.Combine(FWork, 'bundle');
    var R:= TDLEngine.Run(['report', '--db', FDb, '--render', Dir], FWork);
    Assert.AreEqual(0, R.ExitCode, R.Both);
    Assert.IsTrue(R.StdOut.Contains('BUNDLE ' + Dir), R.StdOut);
    var Html:= TFile.ReadAllText(TPath.Combine(Dir, 'index.html'));
    Assert.IsTrue(Html.Contains('<svg'), 'SVG inline: ' + Html);
    Assert.IsTrue(Html.Contains('Codebase Health'), 'title: ' + Html);
  finally
    if Old = '' then SetEnvironmentVariable('DRAGLINT_DOT', nil)
    else SetEnvironmentVariable('DRAGLINT_DOT', PChar(Old));
  end;
end;

function TDLV169ChartReportVerbTest.WriteNoInFixture: string;
begin
  var Dir:= TPath.Combine(FWork, 'noin');
  TDirectory.CreateDirectory(Dir);
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Dir, 'prog.dpr'), '''
      program prog;

      uses
        System.SysUtils,
        alpha,
        beta in 'beta.pas';

      begin
      end.
      ''');
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Dir, 'alpha.pas'), '''
      unit alpha;

      interface

      procedure A;

      implementation

      uses
        beta, gamma;

      procedure A;
      begin
        B;
        G;
      end;

      end.
      ''');
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Dir, 'beta.pas'), '''
      unit beta;

      interface

      procedure B;

      implementation

      procedure B;
      begin
      end;

      end.
      ''');
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Dir, 'gamma.pas'), '''
      unit gamma;

      interface

      procedure G;

      implementation

      procedure G;
      begin
      end;

      end.
      ''');
  Result:= TPath.Combine(FWork, 'noin.sqlite');
  TDLEngine.Run(['index', Dir, '--db', Result, '--library-db', LIB_NONE, '--quiet'], FWork);
end;

procedure TDLV169ChartReportVerbTest.UsesWithoutInClauseAreOwn;
begin
  var Db:= WriteNoInFixture;
  var S:= Report(['report', '--db', Db, '--json']);
  var V:= TJSONObject.ParseJSONValue(S);
  try
    Assert.IsNotNull(V, 'parses: ' + S);
    var O:= V as TJSONObject;
    Assert.AreEqual(NOIN_OWN_FILES, O.GetValue<Integer>('scope.own_files'), 'alpha has no in-clause: ' + S);
    Assert.AreEqual(NOIN_OWN_ROUTINES, O.GetValue<Integer>('scope.routines'), S);
    Assert.AreEqual(1, O.GetValue<Integer>('scope.edges'), 'alpha.A -> beta.B: ' + S);
    Assert.AreEqual(1, O.GetValue<Integer>('excluded.library_files'), 'gamma is not named: ' + S);
    Assert.IsTrue(O.GetValue<string>('scope.rule').Contains('project file'), S);
  finally
    V.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV169ChartReportVerbTest);

end.
