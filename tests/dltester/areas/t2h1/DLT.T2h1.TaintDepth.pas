unit DLT.T2h1.TaintDepth;

/// <summary>The taint walk FINISHES on any input (loop-carried self-referencing site, mutual recursion, a cycle through an inherited field, a 300-deep parameter chain), each lint-all under a wall-clock limit: the three cyclic fixtures still report their finding, the chain is UNKNOWN at max_depth 16 (a partial key, not a finding), max_depth 100000 reaches the walk-depth guard and says so, and with every taint rule disabled the taint stage does not run.</summary>
/// <remarks>Twin of tests\autotest\run_taint_depth.ps1 (16 tests, same expectations). lint-all runs in a CHILD process (TDLProcess, 120 s limit, DRAGLINT_DEBUG=1) because the statistics go to stderr. Fixtures tests\lint-project\taint-deep and taint-lib\lib. The runs happen once, in the fixture set-up; category t2h1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_taint_depth.ps1 twin.</summary>
  [TestFixture]
  [Category('t2h1')]
  TDLT2h1TaintDepthTest = class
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
    procedure H1TaintDepthCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Paths,
  DLT.Process,
  DLT.T2h1.Common;

const
  TIMEOUT_MS = 120000;

function LintAllChild(pFx: TC4Fx; const pDb, pLib, pConfig: string; const pExtra: array of string): TDLProcResult;
begin
  var Args: TArray<string>:= ['lint-all', '--db', pDb, '--db', pLib, '--json', '--quiet', '--config', pConfig];
  for var E: string in pExtra do
    Args:= Args + [E];
  TT2h.SetEnv('DRAGLINT_DEBUG', '1');
  try
    Result:= TDLProcess.Run(TDLPaths.EngineExe, Args, pFx.Work, TIMEOUT_MS);
  finally
    TT2h.SetEnv('DRAGLINT_DEBUG', '');
  end;
end;

function TaintOnly(const pAll: TArray<TFinding>): TArray<TFinding>;
begin
  Result:= nil;
  for var F: TFinding in pAll do
    if F.Rule.StartsWith('taint-') then
      Result:= Result + [F];
end;

function ExitOk(const pR: TDLProcResult): Boolean;
begin
  Result:= (not pR.TimedOut) and (pR.ExitCode in [0, 1]) and not C4Rx(pR.StdErr, 'FATAL|EStackOverflow');
end;

procedure TDLT2h1TaintDepthTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2htdepth');
  try
    Fx.CopyFixture('tests\lint-project\taint-deep', 'deep');
    Fx.CopyFixture('tests\lint-project\taint-lib\lib', 'lib');
    var Db: string:= Fx.P('fx.sqlite');
    var Lib: string:= Fx.P('lib.sqlite');
    var Empty: string:= Fx.P('empty.json');
    var Deep: string:= Fx.P('deep.json');
    TFile.WriteAllText(Empty, '{}');
    TFile.WriteAllText(Deep, '{"taint": {"max_depth": 100000}}');
    Fx.Index(Fx.P('deep'), Db);
    Fx.Index(Fx.P('lib'), Lib);
    var R: TDLProcResult:= LintAllChild(Fx, Db, Lib, Empty, []);
    var T: TArray<TFinding>:= TaintOnly(TT2h.Findings(R.StdOut));
    var F: TFinding;
    FRec.Add('default_done', not R.TimedOut, 'lint-all did not finish within ' + IntToStr(TIMEOUT_MS div 1000) + ' s');  // dl:ok magic-literal@cf54 -- REVIEWED 2026-12-03 DTEST2h: expected value of the twinned runner check (a version, line number or count the runner asserts)
    FRec.Add('default_exit', ExitOk(R), 'exit=' + IntToStr(R.ExitCode) + ' stderr: ' + R.StdErr);
    FRec.Add('hit_uLoop', TT2h.At(T, 'taint-sql-injection', 'uLoop.pas', 21, F) = 1, 'no single finding at uLoop.pas:21 (loop-carried self-referencing site)');  // dl:ok large-magic-number@420f -- REVIEWED 2026-12-03 DTEST2h: expected value of the twinned runner check (a version, line number or count the runner asserts)
    FRec.Add('hit_uMutual', TT2h.At(T, 'taint-sql-injection', 'uMutual.pas', 21, F) = 1, 'no single finding at uMutual.pas:21 (mutual recursion)');  // dl:ok large-magic-number@3b47 -- REVIEWED 2026-12-03 DTEST2h: expected value of the twinned runner check (a version, line number or count the runner asserts)
    FRec.Add('hit_uFieldCyc', TT2h.At(T, 'taint-sql-injection', 'uFieldCyc.pas', 33, F) = 1, 'no single finding at uFieldCyc.pas:33 (cycle through an inherited field)');  // dl:ok large-magic-number@d34b -- REVIEWED 2026-12-03 DTEST2h: expected value of the twinned runner check (a version, line number or count the runner asserts)
    FRec.Add('no_uChain', TT2h.At(T, 'taint-sql-injection', 'uChain.pas', 1814, F) = 0, 'uChain.pas:1814 is a finding at max_depth 16 (must be unknown)');  // dl:ok large-magic-number@c9c3 -- REVIEWED 2026-12-03 DTEST2h: expected value of the twinned runner check (a version, line number or count the runner asserts)
    FRec.Add('default_partial', C4Rx(R.StdErr, 'partial keys [1-9]'), 'the stats line reports no partial key: ' + R.StdErr);
    var D: TDLProcResult:= LintAllChild(Fx, Db, Lib, Deep, []);
    FRec.Add('deep_done', not D.TimedOut, 'max_depth 100000: lint-all did not finish within ' + IntToStr(TIMEOUT_MS div 1000) + ' s');  // dl:ok magic-literal@edc1 -- REVIEWED 2026-12-03 DTEST2h: expected value of the twinned runner check (a version, line number or count the runner asserts)
    FRec.Add('deep_exit', ExitOk(D), 'max_depth 100000: exit=' + IntToStr(D.ExitCode));
    FRec.Add('deep_guard', C4Rx(D.StdErr, 'taint: walk depth cap \d+ reached') and C4Rx(D.StdErr, 'depth caps [1-9]'), 'the walk-depth guard did not fire / did not say so: ' + D.StdErr);
    FRec.Add('deep_control', C4Rx(R.StdErr, 'depth caps 0'), 'the default run reports a depth cap: ' + R.StdErr);
    Fx.OutOnly:= True;
    var Cat: TC4Res:= Fx.Run(['rules', '--json']);
    var Ids: string:= '';
    var Arr: TJSONValue:= (if Cat.J is TJSONObject then TJSONObject(Cat.J).GetValue('rules') else Cat.J);
    if Arr is TJSONArray then
      for var V: TJSONValue in TJSONArray(Arr) do
        // credential-exposure walks the same taint stage under its own name (2.0)
        if C4Str(V, 'id').StartsWith('taint-') or (C4Str(V, 'id') = 'credential-exposure') then
          Ids:= Ids + (if Ids = '' then '' else ',') + C4Str(V, 'id');
    FRec.Add('cat_control', Ids.Contains('taint-sql-injection') and Ids.Contains('taint-command-injection') and Ids.Contains('taint-path-traversal'),
      'the catalogue lists only: ' + Ids);
    var X: TDLProcResult:= LintAllChild(Fx, Db, Lib, Deep, ['--disable', Ids]);
    FRec.Add('off_done', (not X.TimedOut) and (X.ExitCode in [0, 1]), 'all taint rules disabled: exit=' + IntToStr(X.ExitCode));
    FRec.Add('off_nostage', not C4Rx(X.StdErr, '(?m)^taint: sinks'), 'the taint stage ran with every taint rule disabled: ' + X.StdErr);
    FRec.Add('off_none', Length(TaintOnly(TT2h.Findings(X.StdOut))) = 0, 'a taint finding remains with every taint rule disabled');
    FRec.Add('off_control', C4Rx(R.StdErr, '(?m)^taint: sinks'), 'the default run printed no stats line: ' + R.StdErr);
  finally
    Fx.Free;
  end;
end;

procedure TDLT2h1TaintDepthTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2h1TaintDepthTest.H1TaintDepthCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('H1TaintDepthCheck', ['default_done', 'default_exit', 'hit_uLoop', 'hit_uMutual', 'hit_uFieldCyc', 'no_uChain', 'default_partial', 'deep_done', 'deep_exit', 'deep_guard', 'deep_control', 'cat_control', 'off_done', 'off_nostage', 'off_none', 'off_control']);
  TDUnitX.RegisterTestFixture(TDLT2h1TaintDepthTest);

end.
