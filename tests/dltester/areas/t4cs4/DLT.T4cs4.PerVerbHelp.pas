unit DLT.T4cs4.PerVerbHelp;

/// <summary>Twin of run_per_verb_help.ps1 (INBOX per-verb-help-fatals): `drag-lint &lt;verb&gt; --help` exits 0 and prints that verb's usage line for every verb measured; the short forms -h / -? are not swallowed as a positional path; --help wins mid-line; and near-miss tokens / unknown flags / unknown verbs keep their own answers (positive controls).</summary>
/// <remarks>45 runner checks (2 preconditions, 18 per-verb, 12 short forms, 2 mid-line, 4 unknown-flag controls, 5 near-miss controls, 2 unknown-verb controls) -> 45 tests, 1:1; the per-verb ids are built from the verb list exactly as the runner's loops name them. Every call is a spawned engine (exit code and banner are fresh-process state). Category t4cs4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_per_verb_help.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs4')]
  TDLT4cs4PerVerbHelpTest = class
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
    procedure T1PerVerbHelpCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common;

const
  VERBS: array[0..8] of string = ('query', 'lint', 'index', 'rules', 'outline', 'resolve-dbs', 'lint-all', 'usages', 'document');
  SHORT_VERBS: array[0..2] of string = ('lint', 'query', 'index');
  SHORT_FLAGS: array[0..1] of string = ('-h', '-?');
  CONTROL_VERBS: array[0..1] of string = ('query', 'lint');
  NEAR_MISS: array[0..4] of string = ('--helpme', '--h', '-help', '--help-me', '-hh');
  BANNER = 'Delphi-RAG-Lint: symbol-aware index';
  ID_A0 = 'A0  `drag-lint --help` (no verb) exits 0';
  ID_A0B = 'A0b the no-verb banner carries the version header';
  ID_C_JSON = 'C   `lint --json --help` exits 0 (help wins mid-line)';
  ID_C_SUB = 'C   `query find-callers --help` exits 0 (after a subcommand)';
  ID_C3_EXIT = 'C3  an unknown VERB still exits 2';
  ID_C3_SAYS = 'C3  an unknown VERB still says so';

function IdHelpExit(const pVerb: string): string;
begin
  Result:= 'A   `' + pVerb + ' --help` exits 0';
end;

function IdHelpLine(const pVerb: string): string;
begin
  Result:= 'A   `' + pVerb + ' --help` prints a ''drag-lint ' + pVerb + ''' usage line';
end;

function IdShortExit(const pVerb, pFlag: string): string;
begin
  Result:= 'B   `' + pVerb + ' ' + pFlag + '` exits 0';
end;

function IdShortPath(const pVerb, pFlag: string): string;
begin
  Result:= 'B   `' + pVerb + ' ' + pFlag + '` is NOT taken as a positional path';
end;

function IdUnkFails(const pVerb: string): string;
begin
  Result:= 'C1  `' + pVerb + ' --zzz-not-a-flag` STILL fails (exit <> 0)';
end;

function IdUnkNames(const pVerb: string): string;
begin
  Result:= 'C1  `' + pVerb + ' --zzz-not-a-flag` STILL names the unknown argument';
end;

function IdNear(const pTok: string): string;
begin
  Result:= 'C2  `rules ' + pTok + '` does NOT print the help banner';
end;

/// <summary>All check ids in the runner's order.</summary>
function AllIds: TArray<string>;
begin
  var L: TList<string>:= TList<string>.Create;
  try
    L.Add(ID_A0);
    L.Add(ID_A0B);
    for var V: string in VERBS do
    begin
      L.Add(IdHelpExit(V));
      L.Add(IdHelpLine(V));
    end;
    for var V: string in SHORT_VERBS do
      for var F: string in SHORT_FLAGS do
      begin
        L.Add(IdShortExit(V, F));
        L.Add(IdShortPath(V, F));
      end;
    L.Add(ID_C_JSON);
    L.Add(ID_C_SUB);
    for var V: string in CONTROL_VERBS do
    begin
      L.Add(IdUnkFails(V));
      L.Add(IdUnkNames(V));
    end;
    for var T: string in NEAR_MISS do
      L.Add(IdNear(T));
    L.Add(ID_C3_EXIT);
    L.Add(ID_C3_SAYS);
    Result:= L.ToArray;
  finally
    L.Free;
  end;
end;

/// <summary>Whether one line of the output is `  drag-lint &lt;verb&gt;` followed by blank or end.</summary>
function HasUsageLine(const pOut, pVerb: string): Boolean;
begin
  Result:= C4Rx(pOut, '(?m)^\s+drag-lint ' + TRegEx.Escape(pVerb) + '(\s|$)');
end;

procedure TDLT4cs4PerVerbHelpTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs4help');
  try
    var R: TDLProcResult:= TT3.Go(Fx, ['--help']);
    FRec.Add(ID_A0, R.ExitCode = 0, 'exit ' + IntToStr(R.ExitCode));
    FRec.Add(ID_A0B, C4Rx(R.Both, BANNER), 'header line missing');
    for var V: string in VERBS do
    begin
      R:= TT3.Go(Fx, [V, '--help']);
      FRec.Add(IdHelpExit(V), R.ExitCode = 0, 'exit ' + IntToStr(R.ExitCode));
      FRec.Add(IdHelpLine(V), HasUsageLine(R.Both, V), 'no usage line for this verb in the output');
    end;
    for var V: string in SHORT_VERBS do
      for var F: string in SHORT_FLAGS do
      begin
        R:= TT3.Go(Fx, [V, F]);
        FRec.Add(IdShortExit(V, F), R.ExitCode = 0, 'exit ' + IntToStr(R.ExitCode));
        FRec.Add(IdShortPath(V, F), not C4Rx(R.Both, 'path does not exist'), 'swallowed by the Path branch');
      end;
    R:= TT3.Go(Fx, ['lint', '--json', '--help']);
    FRec.Add(ID_C_JSON, R.ExitCode = 0, 'exit ' + IntToStr(R.ExitCode));
    R:= TT3.Go(Fx, ['query', 'find-callers', '--help']);
    FRec.Add(ID_C_SUB, R.ExitCode = 0, 'exit ' + IntToStr(R.ExitCode));
    for var V: string in CONTROL_VERBS do
    begin
      R:= TT3.Go(Fx, [V, '--zzz-not-a-flag']);
      FRec.Add(IdUnkFails(V), R.ExitCode <> 0, 'exit ' + IntToStr(R.ExitCode));
      FRec.Add(IdUnkNames(V), C4Rx(R.Both, 'Unknown argument'), R.Both);
    end;
    for var T: string in NEAR_MISS do
    begin
      R:= TT3.Go(Fx, ['rules', T]);
      FRec.Add(IdNear(T), not C4Rx(R.Both, BANNER), 'near-miss token routed to help');
    end;
    R:= TT3.Go(Fx, ['zzz-not-a-verb']);
    FRec.Add(ID_C3_EXIT, R.ExitCode = 2, 'exit ' + IntToStr(R.ExitCode));
    FRec.Add(ID_C3_SAYS, C4Rx(R.Both, 'unknown command'), R.Both);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs4PerVerbHelpTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs4PerVerbHelpTest.T1PerVerbHelpCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1PerVerbHelpCheck', AllIds);
  TDUnitX.RegisterTestFixture(TDLT4cs4PerVerbHelpTest);

end.
