unit DLT.T4fs8.JsonErrorStdout;

/// <summary>Twin of run_json_error_stdout.ps1: with a machine-readable flag (--json / --format json) every verb's usage / not-found / "nothing to do" diagnostic leaves stdout empty (or valid JSON) and is still SAID on stderr, while the same call without the flag still prints it on stdout; plus the find-unit [] answer, outline --json == --format json, the exit-1 of an unresolved reverse-calltree and a planted plain-text line the JSON test must reject.</summary>
/// <remarks>All 96 label occurrences of the runner (5 + 6 + 22 case loops expanded, then 8 single checks). The runner reads the repo's src\cli index; the twin runs the same verbs on the shared scratch index of the worktree's src\cli (TS8Cli), never the real DB. Every call is a spawned engine; stdout and stderr are captured separately like the runner's 2&gt;$null and ErrorRecord filter. Category t4fs8.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4fs8.Common;

type
  /// <summary>run_json_error_stdout.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs8')]
  TDLT4fs8JsonErrorStdoutTest = class
  strict private
    FRec: TS8Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1JsonErrorCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Process,
  DLT.T2c4.Common,
  DLT.T3s1.Common;

type
  TRemCase = record
    N: string;
    A: string;
    J: string;
    M: string;
  end;

const
  Sep = '|';
  Bogus = 'ZzNoSuchSymbolX26';
  NoFile = 'C:\ZzNoSuchDirX26\ZzNoSuchUnitX26.pas';  // dl:ok hardcoded-absolute-path@787e -- REVIEWED 2026-12-09 DTEST4F: the runner's own path that must not exist; never opened or written
  PlainRx = 'not found|no doc-comment|No symbol matched|No slice returned';
  StderrRx = 'not found|No symbol matched|No slice returned';
  // %B bogus, %D db, %N no-file, %R real unit, %C cli unit
  JsonCases: array[0..4] of string = (
    'doc-drift|doc-drift|--qname|%B|--db|%D', 'find-callees|find-callees|--qname|%B|--db|%D', 'call-path|call-path|--from|%B|--to|%B|--db|%D',
    'callgraph|callgraph|--qname|%B|--db|%D', 'proptree|proptree|--qname|%B|--db|%D');
  FmtCases: array[0..5] of string = (
    'butterfly --format json|butterfly|--qname|%B|--format|json|--db|%D', 'context --format json|context|--task|modify %B|--format|json|--db|%D',
    'surface --format json|surface|--qname|%B|--format|json|--db|%D', 'slice --format json|slice|--qname|%B|--format|json|--db|%D',
    'hover --format json|hover|--qname|%B|--format|json|--db|%D', 'proptree --format json|proptree|--qname|%B|--format|json|--db|%D');
  RemCases: array[0..21] of TRemCase = (
    (N: 'query unit-usage, unit in no index'; A: 'query|unit-usage|--unit|%B|--db|%D'; J: '--json'; M: 'no interface-section symbols'),
    (N: 'query unit-usage, --in missing'; A: 'query|unit-usage|--unit|%B|--in|%N|--db|%D'; J: '--json'; M: 'file not found'),
    (N: 'query unit-usage, no --unit'; A: 'query|unit-usage|--db|%D'; J: '--json'; M: 'requires --unit'),
    (N: 'impact, no --qname'; A: 'impact|--db|%D'; J: '--format|json'; M: 'Usage: drag-lint impact'),
    (N: 'wiring, no --qname'; A: 'wiring|--db|%D'; J: '--format|json'; M: 'Usage: drag-lint wiring'),
    (N: 'reverse-calltree, no --qname'; A: 'reverse-calltree|--db|%D'; J: '--json'; M: 'Usage: drag-lint reverse-calltree'),
    (N: 'reverse-calltree --json, not found'; A: 'reverse-calltree|--qname|%B|--db|%D'; J: '--json'; M: 'symbol not found'),
    (N: 'reverse-calltree --format json, not found'; A: 'reverse-calltree|--qname|%B|--db|%D'; J: '--format|json'; M: 'symbol not found'),
    (N: 'outline, file in no index'; A: 'outline|--in|%N|--db|%D'; J: '--format|json'; M: 'ERROR: file not found'), { 2.4 CLITAILS25: a missing path, exit 2 }
    (N: 'outline, no --in'; A: 'outline|--db|%D'; J: '--format|json'; M: 'Usage: drag-lint outline'),
    (N: 'outline --json, file in no index'; A: 'outline|--in|%N|--db|%D'; J: '--json'; M: 'ERROR: file not found'), { 2.4 CLITAILS25: a missing path, exit 2 }
    (N: 'query type-usage, no --in'; A: 'query|type-usage|--names|TFoo|--db|%D'; J: '--json'; M: 'requires --in'),
    (N: 'query type-usage, no --names'; A: 'query|type-usage|--in|%R|--db|%D'; J: '--json'; M: 'requires --names'),
    (N: 'query type-usage, --in missing'; A: 'query|type-usage|--in|%N|--names|TFoo|--db|%D'; J: '--json'; M: 'file not found'),
    (N: 'query type-usage, --names-file missing'; A: 'query|type-usage|--in|%R|--names-file|%N|--db|%D'; J: '--json'; M: '--names-file not found'),
    (N: 'find-unit, unresolvable name'; A: 'find-unit|--name|%B|--in|%R|--db|%D'; J: '--json'; M: 'Could not resolve a unit'),
    (N: 'find-unit, no --name'; A: 'find-unit|--in|%R|--db|%D'; J: '--json'; M: 'needs --name'),
    (N: 'find-unit, already in uses'; A: 'find-unit|--name|BuildHoverModel|--in|%C|--db|%D'; J: '--json'; M: 'already in the uses clause'),
    (N: 'lint, path missing'; A: 'lint|%N|--db|%D'; J: '--json'; M: 'path does not exist'),
    (N: 'lint, no path'; A: 'lint|--db|%D'; J: '--json'; M: 'lint requires'),
    (N: 'shared-unit, file missing'; A: 'shared-unit|--in|%N'; J: '--json'; M: 'file not found'),
    (N: 'shared-unit, no --in'; A: 'shared-unit'; J: '--json'; M: 'Usage: drag-lint shared-unit'));
  Premise = 'fixture premise: the already-in-uses unit uses DRagLint.Hover.Renderer';

function JsonOrEmpty(const pText: string): Boolean;
begin
  if pText.Trim = '' then Exit(True);
  var T: string:= pText.Trim;
  var V: TJSONValue:= TJSONObject.ParseJSONValue(T);
  try
    if V = nil then Exit(False);
    if V is TJSONObject then Exit(T.EndsWith('}'));
    if V is TJSONArray then Exit(T.EndsWith(']'));
    Result:= TRegEx.IsMatch(T, '^(true|false|null|-?\d+(\.\d+)?|".*")$');
  finally
    V.Free;
  end;
end;

function Expand(const pSpec, pDb, pReal, pCli: string): TArray<string>;
begin
  Result:= nil;
  for var P: string in pSpec.Split([Sep]) do
    Result:= Result + [P.Replace('%B', Bogus).Replace('%D', pDb).Replace('%N', NoFile).Replace('%R', pReal).Replace('%C', pCli)];
end;

function JoinJ(const pJ: string): string;
begin
  Result:= pJ.Replace(Sep, ' ');
end;

procedure TDLT4fs8JsonErrorStdoutTest.SetupFixture;
begin
  FRec:= TS8Rec.Create('T1JsonErrorCheck');
  var Fx: TC4Fx:= TC4Fx.Create('t4fs8-jsonerr');
  try
    var Db: string:= TS8Cli.Db;
    var Real: string:= TPath.Combine(TS8Cli.SrcDir, 'DRagLint.Hover.Renderer.pas');
    var CliUnit: string:= TPath.Combine(TS8Cli.SrcDir, 'DRagLint.CLI.Hover.pas');
    var Go: TFunc<TArray<string>, TDLProcResult>:= function(pArgs: TArray<string>): TDLProcResult
      begin
        Result:= TT3.Go(Fx, pArgs);
      end;

    for var Spec: string in JsonCases do
    begin
      var K: string:= Spec.Split([Sep])[0];
      var A: TArray<string>:= Expand(Spec.Substring(Length(K) + 1), Db, Real, CliUnit);
      var R: TDLProcResult:= Go(A + ['--json']);
      FRec.Add(K + ' --json: stdout empty or JSON', JsonOrEmpty(R.StdOut), 'stdout=[' + R.StdOut + ']');
      var Plain: TDLProcResult:= Go(A);
      FRec.Add('control: ' + K + ' without --json still prints the diagnostic on stdout', S8Match(Plain.StdOut, PlainRx), 'stdout=[' + Plain.StdOut + ']');
    end;

    for var Spec: string in FmtCases do
    begin
      var K: string:= Spec.Split([Sep])[0];
      var A: TArray<string>:= Expand(Spec.Substring(Length(K) + 1), Db, Real, CliUnit);
      var R: TDLProcResult:= Go(A);
      FRec.Add(K + ': stdout empty or JSON', JsonOrEmpty(R.StdOut), 'stdout=[' + R.StdOut + ']');
      FRec.Add('control: ' + K + ' still SAYS it on stderr', S8Match(R.StdErr, StderrRx), 'stderr=[' + R.StdErr + ']');
    end;

    FRec.Add(Premise, TFile.Exists(CliUnit) and TRegEx.IsMatch(TFile.ReadAllText(CliUnit), '\buses\b.*\bDRagLint\.Hover\.Renderer\b', [roSingleLine]), 'unit=' + CliUnit);

    for var C: TRemCase in RemCases do
    begin
      var A: TArray<string>:= Expand(C.A, Db, Real, CliUnit);
      var All: TArray<string>:= A + Expand(C.J, Db, Real, CliUnit);
      var R: TDLProcResult:= Go(All);
      FRec.Add(C.N + ' ' + JoinJ(C.J) + ': stdout empty or JSON', JsonOrEmpty(R.StdOut), 'stdout=[' + R.StdOut + ']');
      FRec.Add(C.N + ': the diagnostic is still SAID, on stderr', R.StdErr.Contains(C.M), 'stderr=[' + R.StdErr + ']');
      var Plain: TDLProcResult:= Go(A);
      FRec.Add('control: ' + C.N + ' without the JSON flag still prints it on stdout', Plain.StdOut.Contains(C.M), 'stdout=[' + Plain.StdOut + ']');
    end;

    // reverse-calltree: an unresolved qname over a READABLE index is "not found" (exit 1), not "no readable index" (exit 2)
    var Rc: TDLProcResult:= Go(['reverse-calltree', '--qname', Bogus, '--db', Db, '--json']);
    FRec.Add('reverse-calltree: unresolved qname exits 1 (not found), not 2', Rc.ExitCode = 1, 'exit=' + IntToStr(Rc.ExitCode));
    // find-unit --json when the unit is already used: a valid JSON answer on stdout (the edits array, empty), exit 0
    var Fu: TDLProcResult:= Go(['find-unit', '--name', 'BuildHoverModel', '--in', CliUnit, '--db', Db, '--json']);
    FRec.Add('find-unit --json, already in uses: stdout is exactly [] and exit 0', (Fu.StdOut.Trim = '[]') and (Fu.ExitCode = 0),
      'stdout=[' + Fu.StdOut + '] exit=' + IntToStr(Fu.ExitCode));
    // outline --json is the same request as --format json
    var Oj: TDLProcResult:= Go(['outline', '--in', Real, '--db', Db, '--json']);
    var Of_: TDLProcResult:= Go(['outline', '--in', Real, '--db', Db, '--format', 'json']);
    FRec.Add('outline --json prints what --format json prints (non-empty JSON)', (Oj.StdOut.Trim <> '') and (Oj.StdOut = Of_.StdOut) and JsonOrEmpty(Oj.StdOut));
    // positive controls: success paths of the same verbs were already JSON and stay JSON
    var Ok1: TDLProcResult:= Go(['outline', '--in', Real, '--db', Db, '--format', 'json']);
    FRec.Add('control: outline --format json on an indexed unit is non-empty JSON', (Ok1.StdOut.Trim <> '') and JsonOrEmpty(Ok1.StdOut));
    var Ok2: TDLProcResult:= Go(['query', 'unit-usage', '--unit', 'DRagLint.Hover.Renderer', '--db', Db, '--json']);
    FRec.Add('control: query unit-usage --json on an indexed unit is non-empty JSON', (Ok2.StdOut.Trim <> '') and JsonOrEmpty(Ok2.StdOut));
    FRec.Add('control: the JSON test rejects a planted plain-text line', not JsonOrEmpty('symbol not found: Foo'));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs8JsonErrorStdoutTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs8JsonErrorStdoutTest.T1JsonErrorCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

function Ids: TArray<string>;
begin
  Result:= nil;
  for var Spec: string in JsonCases do
  begin
    var K: string:= Spec.Split([Sep])[0];
    Result:= Result + [K + ' --json: stdout empty or JSON', 'control: ' + K + ' without --json still prints the diagnostic on stdout'];
  end;
  for var Spec: string in FmtCases do
  begin
    var K: string:= Spec.Split([Sep])[0];
    Result:= Result + [K + ': stdout empty or JSON', 'control: ' + K + ' still SAYS it on stderr'];
  end;
  Result:= Result + [Premise];
  for var C: TRemCase in RemCases do
    Result:= Result + [C.N + ' ' + JoinJ(C.J) + ': stdout empty or JSON', C.N + ': the diagnostic is still SAID, on stderr',
      'control: ' + C.N + ' without the JSON flag still prints it on stdout'];
  Result:= Result + ['reverse-calltree: unresolved qname exits 1 (not found), not 2', 'find-unit --json, already in uses: stdout is exactly [] and exit 0',
    'outline --json prints what --format json prints (non-empty JSON)', 'control: outline --format json on an indexed unit is non-empty JSON',
    'control: query unit-usage --json on an indexed unit is non-empty JSON', 'control: the JSON test rejects a planted plain-text line'];
end;

initialization
  TC4Registry.Add('T1JsonErrorCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4fs8JsonErrorStdoutTest);

end.
