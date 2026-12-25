unit DLT.T4ds6.V152Explain;

/// <summary>Twin of run_v152_EXPLAIN.ps1: `drag-lint explain &lt;rule-id&gt;` prints every section (Rule, Meaning, Why it matters, Bad, Good, Default, Fixable, Suppress) for a known id, a sidecar rule and --json, names the nearest ids for an unknown id (exit 2), and exits 2 without an id.</summary>
/// <remarks>All 23 checks (1:1). The runner's `query --concept` block needs a project DB passed with -DbPath and the battery passes none: it is skipped there (SKIP line, no Check) and is not twinned. --rules-dir is this tree's rules folder. Spawned engine, stdout and stderr apart. Category t4ds6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_EXPLAIN.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds6')]
  TDLT4ds6V152ExplainTest = class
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
    procedure T1V152ExplainCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  System.JSON,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4ds6.Common;

procedure TDLT4ds6V152ExplainTest.SetupFixture;
const
  CTls = 'tls-verification-disabled';
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds6explain');
  try
    var Rules: string:= TDLPaths.Repo('rules');
    var R: TDLProcResult:= TT3.Go(Fx, ['explain', CTls, '--rules-dir', Rules]);
    FRec.Add('known id exits 0', R.ExitCode = 0, 'got ' + IntToStr(R.ExitCode));
    for var Sec: string in ['Rule:', 'Meaning:', 'Why it matters:', 'Bad:', 'Good:', 'Default:', 'Fixable:', 'Suppress:'] do
      FRec.Add('known id prints section ''' + Sec + '''', C4Rx(R.StdOut, '(?m)^' + TRegEx.Escape(Sec)), R.StdOut);
    { 2.8: a rule with an example page takes the reason from that page; the wiki row serves the rules without one. The label stays: the parity lists name it. }
    FRec.Add('Why is fed from the wiki row (certificate validation)', C4Rx(R.StdOut, '(?m)^Why it matters:\s+Without certificate verification'), R.StdOut);
    FRec.Add('Suppress shows the dl:ok marker', C4Rx(R.StdOut, '// dl:ok tls-verification-disabled --'), R.StdOut);
    FRec.Add('Default shows ON', C4Rx(R.StdOut, '(?m)^Default:\s+ON'), R.StdOut);
    var R2: TDLProcResult:= TT3.Go(Fx, ['explain', 'bare-except', '--rules-dir', Rules]);
    FRec.Add('sidecar rule exits 0', R2.ExitCode = 0, 'got ' + IntToStr(R2.ExitCode));
    FRec.Add('Meaning is the sidecar message', C4Rx(R2.StdOut, 'catches every exception'), R2.StdOut);
    FRec.Add('no wiki row: Why falls back to the category sentence', C4Rx(R2.StdOut, '(?m)^Why it matters:\s+\S'), R2.StdOut);
    var U: TDLProcResult:= TT3.Go(Fx, ['explain', 'bare-excpt', '--rules-dir', Rules]);
    FRec.Add('unknown id exits 2', U.ExitCode = 2, 'got ' + IntToStr(U.ExitCode));
    FRec.Add('unknown id names the nearest id bare-except on stderr', C4Rx(U.StdErr, '(?m)^\s+bare-except\s*$'), U.StdErr);
    FRec.Add('positive control: a known id prints no ''Nearest ids''', not C4Rx(R.StdErr, 'Nearest'), R.StdErr);
    var J: TDLProcResult:= TT3.Go(Fx, ['explain', CTls, '--json', '--rules-dir', Rules]);
    var Obj: TJSONValue:= TT46.Parse(J.StdOut);
    FRec.Add('--json is one valid JSON object', Obj <> nil, J.StdOut);
    FRec.Add('--json id', C4Str(Obj, 'id') = CTls, J.StdOut);
    var Fixable: TJSONValue:= (if Obj = nil then nil else Obj.FindValue('fixable'));
    var Texts: Boolean:= (C4Str(Obj, 'meaning') <> '') and (C4Str(Obj, 'why') <> '');
    var FixOk: Boolean:= (Fixable <> nil) and (Fixable is not TJSONNull);
    FRec.Add('--json carries every fact (meaning, why, default_enabled, fixable, suppress.line_marker)',
      Texts and FixOk and C4IsTrue(Obj, 'default_enabled') and C4Rx(C4Str(Obj, 'suppress.line_marker'), 'dl:ok'), J.StdOut);
    var JU: TDLProcResult:= TT3.Go(Fx, ['explain', 'bare-excpt', '--json', '--rules-dir', Rules]);
    var UObj: TJSONValue:= TT46.Parse(JU.StdOut);
    var Near: Boolean:= False;
    for var S: string in C4Strs(UObj, 'nearest') do
      if SameText(S, 'bare-except') then
        Near:= True;
    FRec.Add('unknown id --json exits 2 with valid JSON listing nearest', (JU.ExitCode = 2) and (UObj <> nil) and Near, JU.StdOut);
    var N: TDLProcResult:= TT3.Go(Fx, ['explain', '--rules-dir', Rules]);
    FRec.Add('no id exits 2', N.ExitCode = 2, 'got ' + IntToStr(N.ExitCode));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds6V152ExplainTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds6V152ExplainTest.T1V152ExplainCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1V152ExplainCheck', ['known id exits 0',
    'known id prints section ''Rule:''',
    'known id prints section ''Meaning:''',
    'known id prints section ''Why it matters:''',
    'known id prints section ''Bad:''',
    'known id prints section ''Good:''',
    'known id prints section ''Default:''',
    'known id prints section ''Fixable:''',
    'known id prints section ''Suppress:''',
    'Why is fed from the wiki row (certificate validation)',
    'Suppress shows the dl:ok marker',
    'Default shows ON',
    'sidecar rule exits 0',
    'Meaning is the sidecar message',
    'no wiki row: Why falls back to the category sentence',
    'unknown id exits 2',
    'unknown id names the nearest id bare-except on stderr',
    'positive control: a known id prints no ''Nearest ids''',
    '--json is one valid JSON object',
    '--json id',
    '--json carries every fact (meaning, why, default_enabled, fixable, suppress.line_marker)',
    'unknown id --json exits 2 with valid JSON listing nearest',
    'no id exits 2']);
  TDUnitX.RegisterTestFixture(TDLT4ds6V152ExplainTest);

end.
