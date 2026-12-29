unit DLT.Lintperf.TaintFanOut;

/// <summary>The taint walk evaluates a value site inside a routine once per round, not once per path
/// that reaches it: a chain of N calls Mix(S, S) (S a var parameter whose new value derives from both
/// arguments) made the 1.67 walker re-evaluate the previous call's out argument twice per call -- 2^N
/// evaluations (ORM3 SERVER / CLIENT lint-all: taint never finished).</summary>
/// <remarks>Perf guard with a fixed budget on a generated fixture: N = 24 took about 1000 s before the
/// site memo (measured 0.7 / 4 / 16 s at N = 12 / 16 / 18, x4 per two calls) and must finish in
/// FAN_BUDGET_MS. Control: the same chain at N = 4 reports the finding, so the source and sink are
/// recognised and the budget run cannot pass by finding nothing. Category lintperf.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Exponential re-evaluation guard for the taint walker (1.68 LINTPERF2).</summary>
  [TestFixture]
  [Category('lintperf')]
  TDLLintperfTaintFanOutTest = class
  strict private
    FWork: string;
    function LintFan(const pName, pUnit: string; out pTimedOut: Boolean; out pStdOut, pStdErr: string): Integer;
  public
    /// <summary>Creates the scratch folder.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Control: a 4-call chain reports taint-sql-injection in uFan.pas.</summary>
    [Test] procedure ShortChainReportsFinding;
    /// <summary>A 24-call chain finishes within the budget and still reports the finding.</summary>
    [Test] procedure LongChainWithinBudget;
    /// <summary>The same doubling below the walk-depth limit, where an answer is never complete: twenty nested functions,
    /// each with 28 statements S := Trim(S) + Trim(S), finish within the budget (2.12; DL Console's own index did not).</summary>
    [Test] procedure DeepChainWithinBudget;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir;

const
  FAN_BUDGET_MS = 60000;
  MS_PER_SECOND = 1000;
  INDEX_TIMEOUT_MS = 120000;
  SHORT_CHAIN = 4;
  LONG_CHAIN = 24;
  DEEP_LEVELS = 20; { above max_depth = 16 }
  DEEP_DOUBLES = 28;
  FINDING_RULE = 'taint-sql-injection';
  FAN_UNIT = 'uFan.pas';

function FanUnit(pCalls: Integer): string;
begin
  Result:=
    'unit uFan;'#13#10#13#10 +
    'interface'#13#10#13#10 +
    'procedure FanSql;'#13#10 +
    'procedure Mix(var S: string; const A: string);'#13#10#13#10 +
    'implementation'#13#10#13#10 +
    'uses'#13#10 +
    '  System.SysUtils, uDeepConn;'#13#10#13#10 +
    'procedure Mix(var S: string; const A: string);'#13#10 +
    'begin'#13#10 +
    '  S := S + A;'#13#10 +
    'end;'#13#10#13#10 +
    'procedure FanSql;'#13#10 +
    'var'#13#10 +
    '  S: string;'#13#10 +
    'begin'#13#10 +
    '  S := ParamStr(1);'#13#10;
  Result:= Result + DupeString('  Mix(S, S);'#13#10, pCalls) +
    '  GConn.ExecSQL(S);'#13#10 +
    'end;'#13#10#13#10 +
    'end.'#13#10;
end;

{ W1 .. Wn, each the value of the next one, doubled pDoubles times; W1 is the text of a statement. The source stands in W1 too. }
function DeepUnit(pDepth, pDoubles: Integer): string;
begin
  Result:=
    'unit uFan;'#13#10#13#10 +
    'interface'#13#10#13#10 +
    'procedure FanSql;'#13#10#13#10 +
    'implementation'#13#10#13#10 +
    'uses'#13#10 +
    '  System.SysUtils, uDeepConn;'#13#10#13#10 +
    'function W' + IntToStr(pDepth + 1) + ': string;'#13#10 +
    'begin'#13#10 +
    '  Result := ParamStr(2);'#13#10 +
    'end;'#13#10#13#10;
  for var Level: Integer:= pDepth downto 1 do
    Result:= Result +
      'function W' + IntToStr(Level) + ': string;'#13#10 +
      'var'#13#10 +
      '  S: string;'#13#10 +
      'begin'#13#10 +
      '  S := W' + IntToStr(Level + 1) + ' + ParamStr(1);'#13#10 +
      DupeString('  S := Trim(S) + Trim(S);'#13#10, pDoubles) +
      '  Result := S;'#13#10 +
      'end;'#13#10#13#10;
  Result:= Result +
    'procedure FanSql;'#13#10 +
    'begin'#13#10 +
    '  GConn.ExecSQL(W1);'#13#10 +
    'end;'#13#10#13#10 +
    'end.'#13#10;
end;

procedure TDLLintperfTaintFanOutTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('lintperf-fan');
end;

procedure TDLLintperfTaintFanOutTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

function TDLLintperfTaintFanOutTest.LintFan(const pName, pUnit: string; out pTimedOut: Boolean; out pStdOut, pStdErr: string): Integer;
begin
  var Dir: string:= TPath.Combine(FWork, pName);
  var Src: string:= TPath.Combine(Dir, 'src');
  var Lib: string:= TPath.Combine(Dir, 'lib');
  TDirectory.CreateDirectory(Src);
  TDirectory.Copy(TDLPaths.Repo('tests\lint-project\taint-lib\lib'), Lib);
  TFile.Copy(TDLPaths.Repo('tests\lint-project\taint-deep\uDeepConn.pas'), TPath.Combine(Src, 'uDeepConn.pas'));
  TFile.WriteAllText(TPath.Combine(Src, FAN_UNIT), pUnit, TEncoding.ANSI);
  var Cfg: string:= TPath.Combine(Dir, 'empty.json');
  TFile.WriteAllText(Cfg, '{}');
  var Db: string:= TPath.Combine(Dir, 'fx.sqlite');
  var LibDb: string:= TPath.Combine(Dir, 'lib.sqlite');
  TDLProcess.Run(TDLPaths.EngineExe, ['index', Src, '--db', Db], Dir, INDEX_TIMEOUT_MS);
  TDLProcess.Run(TDLPaths.EngineExe, ['index', Lib, '--db', LibDb], Dir, INDEX_TIMEOUT_MS);
  var R: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe,
    ['lint-all', '--db', Db, '--db', LibDb, '--json', '--quiet', '--config', Cfg, '--rule', FINDING_RULE], Dir, FAN_BUDGET_MS);
  pTimedOut:= R.TimedOut;
  pStdOut:= R.StdOut;
  pStdErr:= R.StdErr;
  Result:= R.ExitCode;
end;

procedure TDLLintperfTaintFanOutTest.ShortChainReportsFinding;
var
  TimedOut: Boolean;
  StdOut, StdErr: string;
begin
  LintFan('short', FanUnit(SHORT_CHAIN), TimedOut, StdOut, StdErr);
  Assert.IsFalse(TimedOut, 'the 4-call chain timed out');
  Assert.IsTrue(StdOut.Contains(FINDING_RULE) and StdOut.Contains(FAN_UNIT),
    'no ' + FINDING_RULE + ' in ' + FAN_UNIT + ' -- the guard would be vacuous. stderr: ' + StdErr);
end;

procedure TDLLintperfTaintFanOutTest.LongChainWithinBudget;
var
  TimedOut: Boolean;
  StdOut, StdErr: string;
begin
  LintFan('long', FanUnit(LONG_CHAIN), TimedOut, StdOut, StdErr);
  Assert.IsFalse(TimedOut, Format('the %d-call chain did not finish within %d s (exponential re-evaluation)',
    [LONG_CHAIN, FAN_BUDGET_MS div MS_PER_SECOND]));
  Assert.IsTrue(StdOut.Contains(FINDING_RULE) and StdOut.Contains(FAN_UNIT), 'finding lost. stderr: ' + StdErr);
end;

procedure TDLLintperfTaintFanOutTest.DeepChainWithinBudget;
var
  TimedOut: Boolean;
  StdOut, StdErr: string;
begin
  LintFan('deep', DeepUnit(DEEP_LEVELS, DEEP_DOUBLES), TimedOut, StdOut, StdErr);
  Assert.IsFalse(TimedOut, Format('%d nested functions of %d doublings did not finish within %d s',
    [DEEP_LEVELS, DEEP_DOUBLES, FAN_BUDGET_MS div MS_PER_SECOND]));
  Assert.IsTrue(StdOut.Contains(FINDING_RULE) and StdOut.Contains(FAN_UNIT), 'finding lost. stderr: ' + StdErr);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLLintperfTaintFanOutTest);

end.
