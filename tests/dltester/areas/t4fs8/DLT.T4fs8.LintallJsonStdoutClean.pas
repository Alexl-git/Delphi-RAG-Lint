unit DLT.T4fs8.LintallJsonStdoutClean;

/// <summary>Twin of run_lintall_json_stdout_clean.ps1: `lint-all --json` / `--format json` / `lint-project --json` print ONE clean JSON array on stdout (non-empty, [ ... ], parses, no "lint-all:" progress text, with findings), the progress stays on stderr (and no JSON goes there), text mode still reports progress with a percentage and does not parse as JSON, and `lint <file> --json` parses.</summary>
/// <remarks>All 28 label occurrences of the runner (4 runs x their checks expanded, then 3 controls and the file check). A private two-unit project is indexed into a scratch DB with the engine's own `index --project`; every verb is a spawned process (library DB switched off as the runner does). No real database. Category t4fs8.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4fs8.Common;

type
  /// <summary>run_lintall_json_stdout_clean.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs8')]
  TDLT4fs8LintallJsonStdoutCleanTest = class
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
    procedure T1JsonStdoutCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Process,
  DLT.T2c4.Common,
  DLT.T3s1.Common,
  DLT.T4f.Common;

type
  TRunSpec = record
    N: string;
    A: string;
    Progress: Boolean;
  end;

const
  Sep = '|';
  AppDpr = 'program App;'#10#10'uses'#10'  U1 in ''U1.pas'';'#10#10'begin'#10'  Foo;'#10'end.'#10;
  U1Pas = 'unit U1;'#10#10'interface'#10#10'procedure Foo;'#10'procedure Bar(const S: string);'#10#10'implementation'#10#10'procedure Foo;'#10'var'#10'  Unused: Integer;'#10'begin'#10'end;'#10#10 +
    '{ a real data flow, so the index carries data_flows facts and no ''taint: ... no data_flows'' note is due }'#10'procedure Bar(const S: string);'#10'var'#10'  T: string;'#10'begin'#10 +
    '  T := S + ''x'';'#10'  Writeln(T);'#10'  Bar(T);'#10'end;'#10#10'end.'#10;
  // %D db, %P App.dpr
  Runs: array[0..3] of TRunSpec = (
    (N: 'lint-all --db --json'; A: 'lint-all|--db|%D|--json'; Progress: True),
    (N: 'lint-all --project --json'; A: 'lint-all|--project|%P|--db|%D|--json'; Progress: True),
    (N: 'lint-all --format json'; A: 'lint-all|--db|%D|--format|json'; Progress: True),
    (N: 'lint-project --json'; A: 'lint-project|--project|%P|--db|%D|--json'; Progress: False));

function Parses(const pText: string): Boolean;
begin
  var V: TJSONValue:= TJSONObject.ParseJSONValue(pText.Trim);
  try
    Result:= (V <> nil) and ((V is TJSONObject) or (V is TJSONArray));
  finally
    V.Free;
  end;
end;

function ArrCount(const pText: string): Integer;
begin
  Result:= 0;
  var V: TJSONValue:= TJSONObject.ParseJSONValue(pText.Trim);
  try
    if V is TJSONArray then Result:= TJSONArray(V).Count;
  finally
    V.Free;
  end;
end;

procedure TDLT4fs8LintallJsonStdoutCleanTest.SetupFixture;
begin
  FRec:= TS8Rec.Create('T1JsonStdoutCheck');
  var Fx: TC4Fx:= TC4Fx.Create('t4fs8-lajson');
  try
    var Fd: string:= Fx.P('fx');
    S8WriteAscii(TPath.Combine(Fd, 'App.dpr'), AppDpr);
    S8WriteAscii(TPath.Combine(Fd, 'U1.pas'), U1Pas);
    TDirectory.CreateDirectory(TPath.Combine(Fd, '_D-RAG'));
    var Db: string:= TT4fDb.Guard(TPath.Combine(Fd, '_D-RAG\App.sqlite'));
    var Proj: string:= TPath.Combine(Fd, 'App.dpr');
    TT3.Go(Fx, ['index', '--project', Proj, '--db', Db]);
    if not TFile.Exists(Db) then raise EArgumentException.Create('FATAL: index did not produce ' + Db);

    var Run: TFunc<TArray<string>, TDLProcResult>:= function(pArgs: TArray<string>): TDLProcResult
      begin
        var A: TArray<string>:= pArgs;
        if S8Match(pArgs[Low(pArgs)], '^lint-(all|project)$') then A:= A + ['--library-db', 'none'];
        Result:= TT3.Go(Fx, A);
      end;

    for var Rs: TRunSpec in Runs do
    begin
      var Args: TArray<string>:= nil;
      for var P: string in Rs.A.Split([Sep]) do
        Args:= Args + [P.Replace('%D', Db).Replace('%P', Proj)];
      var X: TDLProcResult:= Run(Args);
      var T: string:= X.StdOut.Trim;
      FRec.Add(Rs.N + ': stdout non-empty', T.Length > 0);
      FRec.Add(Rs.N + ': stdout starts with [ and ends with ]', T.StartsWith('[') and T.EndsWith(']'));
      FRec.Add(Rs.N + ': stdout parses as JSON', Parses(T));
      if Rs.Progress then FRec.Add(Rs.N + ': stdout has findings (control)', ArrCount(T) > 0);
      FRec.Add(Rs.N + ': no ''lint-all:'' text on stdout', not X.StdOut.Contains('lint-all:'));
      if Rs.Progress then
      begin
        { 2.8: the progress lines of the text form go to stderr under --json too }
        FRec.Add(Rs.N + ': stderr reports the progress', S8Match(X.StdErr, 'lint-(all|project): '), 'stderr=[' + X.StdErr.Trim + ']');
        FRec.Add(Rs.N + ': no JSON on stderr', not S8Match(X.StdErr, '(^|\n)\s*(\{|\[\s*[\{\]\r\n])'), 'stderr=[' + X.StdErr.Trim + ']');
      end;
    end;

    var Tx: TDLProcResult:= Run(['lint-all', '--db', Db]);
    FRec.Add('control: text mode still reports progress on stderr', (S8Match(Tx.StdErr, 'lint-all: scanning|lint-all: \[')) and S8Match(Tx.StdErr, '\d+%'));
    FRec.Add('control: text mode does not parse as JSON (the parse check can fail)', not Parses(Tx.StdErr + Tx.StdOut));
    var Lf: TDLProcResult:= Run(['lint', TPath.Combine(Fd, 'U1.pas'), '--json']);
    FRec.Add('lint <file> --json: stdout parses', Parses(Lf.StdOut) and Lf.StdOut.Trim.StartsWith('['));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs8LintallJsonStdoutCleanTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs8LintallJsonStdoutCleanTest.T1JsonStdoutCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

function Ids: TArray<string>;
begin
  Result:= nil;
  for var Rs: TRunSpec in Runs do
  begin
    Result:= Result + [Rs.N + ': stdout non-empty', Rs.N + ': stdout starts with [ and ends with ]', Rs.N + ': stdout parses as JSON'];
    if Rs.Progress then Result:= Result + [Rs.N + ': stdout has findings (control)'];
    Result:= Result + [Rs.N + ': no ''lint-all:'' text on stdout'];
    if Rs.Progress then Result:= Result + [Rs.N + ': stderr reports the progress', Rs.N + ': no JSON on stderr'];
  end;
  Result:= Result + ['control: text mode still reports progress on stderr', 'control: text mode does not parse as JSON (the parse check can fail)',
    'lint <file> --json: stdout parses'];
end;

initialization
  TC4Registry.Add('T1JsonStdoutCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4fs8LintallJsonStdoutCleanTest);

end.
