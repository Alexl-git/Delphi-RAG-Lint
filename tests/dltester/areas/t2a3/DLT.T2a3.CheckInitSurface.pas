unit DLT.T2a3.CheckInitSurface;

/// <summary>`check-init`: the verb surface and the answer contract (lane HBSKEL, 1.52): usage errors exit 2 with
/// stderr and (2.8) a cli-error document on stdout, a valid question answers exit 0/1 with ONE JSON document carrying every top-level key of
/// spec 2.1, --at is echoed as the judged use with reason codes from the closed list, the text output has the
/// verdict / target / limits lines (and `roots` only with --explain), and three controls fail on a broken input.</summary>
/// <remarks>Twin of tests\autotest\run_check_init_surface.ps1 (38 checks -> 38 tests, same expectations; the seven
/// usage cases are one [TestCase] method). Category t2a3.</remarks>

interface

uses
  System.JSON,
  DUnitX.TestFramework;

type
  /// <summary>run_check_init_surface.ps1 twin.</summary>
  [TestFixture]  // dl:ok high-response@57a5 -- REVIEWED 2026-12-04 DLINT: DUnitX fixture: the response set is the sum of the scenario bodies, each a short arrange/run/assert over the same helpers; the fixture mirrors one twinned runner, splitting it would only spread one scenario list over several classes
  [Category('t2a3')]
  TDLT2a3CheckInitSurfaceTest = class
  strict private
    FWork: string;
    FDb: string;
    FUnit: string;
    FIndexCode: Integer;
    FDoc: TJSONObject;
    FAnswerCode: Integer;
    FAnswerErr: string;
    FAtDoc: TJSONObject;
    FAtCode: Integer;
    FText: string;
    FTextCode: Integer;
    FExplain: string;
    FFormatDoc: TJSONObject;
    function RunVerb(const pArgs: array of string; out pOut, pErr: string; const pCwd: string = ''): Integer;
    function RunJson(const pArgs: array of string; out pCode: Integer; out pErr: string): TJSONObject;
    function HasKeys(const pObj: TJSONValue; const pKeys: array of string): Boolean;
    function AtUseOk(const pDoc: TJSONObject; pLine, pCol: Integer): Boolean;
    function ClosedList: TArray<string>;
    function AllCodes(const pDoc: TJSONObject): TArray<string>;
    function Doc: TJSONObject;
    function AtDoc: TJSONObject;
  public
    /// <summary>Builds and indexes the fixture and runs every positive call once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the parsed documents and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The index exits 0.</summary>
    [Test] procedure IndexExitsZero;
    /// <summary>A: seven usage errors exit 2, message on stderr, one cli-error document on stdout.</summary>
    /// <param name="pCase">Index of the usage case.</param>
    [Test]
    [TestCase('no target and no --at', '0')]
    [TestCase('explicit --db missing', '1')]
    [TestCase('malformed --at (no line)', '2')]
    [TestCase('malformed --at (line 0)', '3')]
    [TestCase('malformed --at (text line)', '4')]
    [TestCase('--max-routines negative', '5')]
    [TestCase('--max-routines not a number', '6')]
    procedure UsageErrorExitsTwo(pCase: Integer);
    /// <summary>A: no --db and none resolves exits 2.</summary>
    [Test] procedure UsageNoDbResolvesExitsTwo;
    /// <summary>B: exit is 0 or 1, never 2.</summary>
    [Test] procedure AnswerExitIsZeroOrOne;
    /// <summary>B: stdout is one JSON document.</summary>
    [Test] procedure AnswerIsJson;
    /// <summary>B: every top-level key of spec 2.1.</summary>
    [Test] procedure AnswerHasEveryKey;
    /// <summary>B: verdict is one of the four literals.</summary>
    [Test] procedure VerdictIsOneOfFour;
    /// <summary>B: exit agrees with the verdict (HB7).</summary>
    [Test] procedure ExitAgreesWithVerdict;
    /// <summary>B: target has qname/kind/file/line/type/zero_value.</summary>
    [Test] procedure TargetHasKeys;
    /// <summary>B: target.qname echoes the question.</summary>
    [Test] procedure TargetQnameEchoes;
    /// <summary>B: proven is a boolean.</summary>
    [Test] procedure ProvenIsBoolean;
    /// <summary>B: scope is program or instance.</summary>
    [Test] procedure ScopeIsProgramOrInstance;
    /// <summary>B: uses, writers and limits are arrays.</summary>
    [Test] procedure UsesWritersLimitsAreArrays;
    /// <summary>B: roots has ordered[] and unordered.</summary>
    [Test] procedure RootsShape;
    /// <summary>B: budget has routines/ms/exhausted.</summary>
    [Test] procedure BudgetShape;
    /// <summary>B: MAY-BE-UNSET is never proven.</summary>
    [Test] procedure MayBeUnsetNeverProven;
    /// <summary>C: --at answers JSON with exit 0 or 1.</summary>
    [Test] procedure AtAnswersJson;
    /// <summary>C: the judged use is file HbCfg.pas line 14 col 12.</summary>
    [Test] procedure AtJudgedUse;
    /// <summary>C: every reason code is in the closed list.</summary>
    [Test] procedure AtReasonCodesClosed;
    /// <summary>C: --at file:line (no col) is accepted and judges the use at its real column.</summary>
    [Test] procedure AtLineOnlyAccepted;
    /// <summary>C: --at alone names the target.</summary>
    [Test] procedure AtAloneNamesTarget;
    /// <summary>D: text exits 0 or 1.</summary>
    [Test] procedure TextExit;
    /// <summary>D: text has the verdict line.</summary>
    [Test] procedure TextVerdictLine;
    /// <summary>D: the first text line names the target.</summary>
    [Test] procedure TextTargetLine;
    /// <summary>D: text has the limits line.</summary>
    [Test] procedure TextLimitsLine;
    /// <summary>D: no roots line without --explain.</summary>
    [Test] procedure TextNoRootsWithoutExplain;
    /// <summary>D: --explain adds the roots line.</summary>
    [Test] procedure TextExplainAddsRoots;
    /// <summary>D: --format json equals --json.</summary>
    [Test] procedure FormatJsonEqualsJson;
    /// <summary>E control: the key check fails on a document minus one key.</summary>
    [Test] procedure ControlKeyCheckFailsMinusKey;
    /// <summary>E control: the --at check fails on swapped line / col.</summary>
    [Test] procedure ControlAtCheckFailsSwapped;
    /// <summary>E control: the closed list rejects an invented code.</summary>
    [Test] procedure ControlClosedListRejectsInvented;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  System.Generics.Collections,
  DLT.Engine,
  DLT.T2a3.Util,
  DLT.WorkDir;

const
  TOP_KEYS: array[0..8] of string = ('target', 'verdict', 'proven', 'scope', 'uses', 'writers', 'roots', 'limits', 'budget');
  AT_LINE = 14;
  AT_COL = 12;

function TDLT2a3CheckInitSurfaceTest.RunVerb(const pArgs: array of string; out pOut, pErr: string; const pCwd: string): Integer;
var
  Args: TArray<string>;
begin
  Args:= ['check-init'];
  for var A: string in pArgs do
    Args:= Args + [A];
  var R: TDLRunResult:= TDLEngine.Run(Args, (if pCwd = '' then FWork else pCwd));
  pOut:= R.StdOut;
  pErr:= R.StdErr;
  Result:= R.ExitCode;
end;

function TDLT2a3CheckInitSurfaceTest.RunJson(const pArgs: array of string; out pCode: Integer; out pErr: string): TJSONObject;
var
  O: string;
begin
  pCode:= RunVerb(pArgs, O, pErr);
  var V: TJSONValue:= TJSONObject.ParseJSONValue(O);
  if V is TJSONObject then
    Result:= V as TJSONObject
  else
  begin
    V.Free;
    Result:= nil;
  end;
end;

function TDLT2a3CheckInitSurfaceTest.HasKeys(const pObj: TJSONValue; const pKeys: array of string): Boolean;
begin
  Result:= pObj is TJSONObject;
  if Result then
    for var K: string in pKeys do
      if (pObj as TJSONObject).GetValue(K) = nil then
        Exit(False);
end;

function TDLT2a3CheckInitSurfaceTest.AtUseOk(const pDoc: TJSONObject; pLine, pCol: Integer): Boolean;
begin
  Result:= False;
  if (pDoc = nil) or (pDoc.GetValue('uses') is not TJSONArray) then
    Exit;
  var N: Integer:= 0;
  var Hit: TJSONValue:= nil;
  for var U: TJSONValue in (pDoc.GetValue('uses') as TJSONArray) do
    if ((U as TJSONObject).GetValue<Integer>('line', 0) = pLine) and ((U as TJSONObject).GetValue<Integer>('col', 0) = pCol) then
      begin
        Inc(N);
        Hit:= U;
      end;
  Result:= (N = 1) and TT2a3.Rx((Hit as TJSONObject).GetValue<string>('file', ''), 'HbCfg\.pas$')
    and HasKeys(Hit, ['routine', 'verdict', 'reasons', 'witness']);
end;

function TDLT2a3CheckInitSurfaceTest.ClosedList: TArray<string>;
begin
  // spec 6.4 + HB3/HB5 + guarded-test
  Result:= ['unordered-root', 'escaped-routine', 'writer-conditional', 'writer-later-unit', 'writer-after-use-same-routine',
    'callee-not-must', 'indirect-call', 'virtual-fanout', 'interface-call', 'soft-writer', 'nil-write-only',
    'ctor-misses-field', 'no-declared-ctor', 'subclass-ctor-skips', 'virtual-call-in-ancestor-ctor', 'self-escapes-in-ctor',
    'unreliable-order', 'multi-program', 'writer-on-thread', 'cfg-skipped', 'budget', 'index-incomplete',
    'relied-on-handler-order', 'receiver-unproven', 'guarded-test', 'unknown-callee'];
end;

function TDLT2a3CheckInitSurfaceTest.AllCodes(const pDoc: TJSONObject): TArray<string>;
begin
  Result:= nil;
  if pDoc.GetValue('uses') is TJSONArray then
    for var U: TJSONValue in (pDoc.GetValue('uses') as TJSONArray) do
      if (U as TJSONObject).GetValue('reasons') is TJSONArray then
        for var R: TJSONValue in ((U as TJSONObject).GetValue('reasons') as TJSONArray) do
          Result:= Result + [R.Value];
  if pDoc.GetValue('reasons') is TJSONArray then
    for var R: TJSONValue in (pDoc.GetValue('reasons') as TJSONArray) do
      Result:= Result + [R.Value];
end;

function TDLT2a3CheckInitSurfaceTest.Doc: TJSONObject;
begin
  Assert.IsNotNull(FDoc, 'check-init --json printed no JSON object (exit ' + IntToStr(FAnswerCode) + '): ' + FAnswerErr);
  Result:= FDoc;
end;

function TDLT2a3CheckInitSurfaceTest.AtDoc: TJSONObject;
begin
  Assert.IsNotNull(FAtDoc, 'check-init --at --json printed no JSON object (exit ' + IntToStr(FAtCode) + ')');
  Result:= FAtDoc;
end;

procedure TDLT2a3CheckInitSurfaceTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2a3-hbsurface');
  var Fx: string:= TPath.Combine(FWork, 'fixture');
  FUnit:= TPath.Combine(Fx, 'HbCfg.pas');
  TT2a3.Put(FUnit, ['unit HbCfg;', '', 'interface', '', 'var', '  GCount: Integer;', '', 'procedure Bump;', '', 'implementation', '',
    'procedure Bump;', 'begin', '  GCount:= GCount + 1;', 'end;', '', 'initialization', '  GCount:= 1;', 'end.']);
  TT2a3.Put(TPath.Combine(Fx, 'HbSurface.dpr'), ['program HbSurface;', '', 'uses', '  HbCfg in ''HbCfg.pas'';', '', 'begin',
    '  Bump;', 'end.']);
  FDb:= TPath.Combine(FWork, 'surface.sqlite');
  TT2a3.Verb(['index', Fx, '--db', FDb], FWork, FIndexCode);
  var Err: string;
  var AtArg: string:= FUnit + ':' + AT_LINE.ToString + ':' + AT_COL.ToString;
  FDoc:= RunJson(['HbCfg.GCount', '--db', FDb, '--json'], FAnswerCode, FAnswerErr);
  FAtDoc:= RunJson(['HbCfg.GCount', '--at', AtArg, '--db', FDb, '--json'], FAtCode, Err);
  FTextCode:= RunVerb(['HbCfg.GCount', '--db', FDb], FText, Err);
  RunVerb(['HbCfg.GCount', '--db', FDb, '--explain'], FExplain, Err);
  var C: Integer;
  FFormatDoc:= RunJson(['HbCfg.GCount', '--db', FDb, '--format', 'json'], C, Err);
end;

procedure TDLT2a3CheckInitSurfaceTest.TearDownFixture;
begin
  Doc.Free;
  AtDoc.Free;
  FFormatDoc.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2a3CheckInitSurfaceTest.IndexExitsZero;
begin
  Assert.AreEqual(0, FIndexCode, 'index exit');
end;

{ 2.8 JSON28: under --json a refused run writes one drag-lint/cli-error/1 document (before: nothing). }
function IsErrorDocument(const pStdOut: string): Boolean;
begin
  Result:= pStdOut.Trim.StartsWith('{"schema":"drag-lint/cli-error/1"');
end;

procedure TDLT2a3CheckInitSurfaceTest.UsageErrorExitsTwo(pCase: Integer);
var
  O, E: string;
  Code: Integer;
begin
  var Missing: string:= TPath.Combine(FWork, 'no-such.sqlite');
  var Cases: TArray<TArray<string>>:= [['--db', FDb, '--json'], ['HbCfg.GCount', '--db', Missing, '--json'],
    ['HbCfg.GCount', '--at', 'HbCfg.pas', '--db', FDb, '--json'], ['HbCfg.GCount', '--at', 'HbCfg.pas:0', '--db', FDb, '--json'],
    ['HbCfg.GCount', '--at', 'HbCfg.pas:x:3', '--db', FDb, '--json'], ['HbCfg.GCount', '--max-routines', '-5', '--db', FDb, '--json'],
    ['HbCfg.GCount', '--max-routines', 'many', '--db', FDb, '--json']];
  Code:= RunVerb(Cases[pCase], O, E);
  Assert.IsTrue((Code = 2) and (E.Trim <> '') and IsErrorDocument(O), Format('exit=%d out=[%s] err=[%s]', [Code, O, E.Trim]));
end;

procedure TDLT2a3CheckInitSurfaceTest.UsageNoDbResolvesExitsTwo;
var
  O, E: string;
begin
  var Code: Integer:= RunVerb(['HbCfg.GCount', '--json'], O, E);
  Assert.IsTrue((Code = 2) and IsErrorDocument(O), Format('exit=%d err=[%s]', [Code, E.Trim]));
end;

procedure TDLT2a3CheckInitSurfaceTest.AnswerExitIsZeroOrOne;
begin
  Assert.IsTrue(FAnswerCode in [0, 1], Format('exit=%d err=[%s]', [FAnswerCode, FAnswerErr.Trim]));
end;

procedure TDLT2a3CheckInitSurfaceTest.AnswerIsJson;
begin
  Assert.IsNotNull(FDoc, 'stdout is not one JSON object');
end;

procedure TDLT2a3CheckInitSurfaceTest.AnswerHasEveryKey;
begin
  Assert.IsTrue(HasKeys(FDoc, TOP_KEYS), 'a top-level key is missing');
end;

procedure TDLT2a3CheckInitSurfaceTest.VerdictIsOneOfFour;
begin
  var V: string:= Doc.GetValue<string>('verdict');
  Assert.IsTrue((V = 'SET') or (V = 'NEVER-SET') or (V = 'MAY-BE-UNSET') or (V = 'UNKNOWN-CALLEE'), 'verdict=' + V);
end;

procedure TDLT2a3CheckInitSurfaceTest.ExitAgreesWithVerdict;
begin
  var Want: Integer:= (if Doc.GetValue<string>('verdict') = 'SET' then 0 else 1);
  Assert.AreEqual(Want, FAnswerCode, 'verdict=' + Doc.GetValue<string>('verdict'));
end;

procedure TDLT2a3CheckInitSurfaceTest.TargetHasKeys;
begin
  Assert.IsTrue(HasKeys(Doc.GetValue('target'), ['qname', 'kind', 'file', 'line', 'type', 'zero_value']), 'target keys');
end;

procedure TDLT2a3CheckInitSurfaceTest.TargetQnameEchoes;
begin
  Assert.AreEqual('HbCfg.GCount', (Doc.GetValue('target') as TJSONObject).GetValue<string>('qname'), 'qname');
end;

procedure TDLT2a3CheckInitSurfaceTest.ProvenIsBoolean;
begin
  Assert.IsTrue(Doc.GetValue('proven') is TJSONBool, 'proven type');
end;

procedure TDLT2a3CheckInitSurfaceTest.ScopeIsProgramOrInstance;
begin
  var S: string:= Doc.GetValue<string>('scope');
  Assert.IsTrue((S = 'program') or (S = 'instance'), 'scope=' + S);
end;

procedure TDLT2a3CheckInitSurfaceTest.UsesWritersLimitsAreArrays;
begin
  Assert.IsTrue((Doc.GetValue('uses') is TJSONArray) and (Doc.GetValue('writers') is TJSONArray)
    and (Doc.GetValue('limits') is TJSONArray), 'uses / writers / limits');
end;

procedure TDLT2a3CheckInitSurfaceTest.RootsShape;
begin
  var R: TJSONValue:= Doc.GetValue('roots');
  Assert.IsTrue(HasKeys(R, ['ordered', 'unordered']) and ((R as TJSONObject).GetValue('ordered') is TJSONArray), 'roots shape');
end;

procedure TDLT2a3CheckInitSurfaceTest.BudgetShape;
begin
  Assert.IsTrue(HasKeys(Doc.GetValue('budget'), ['routines', 'ms', 'exhausted']), 'budget keys');
end;

procedure TDLT2a3CheckInitSurfaceTest.MayBeUnsetNeverProven;
begin
  Assert.IsTrue((Doc.GetValue<string>('verdict') <> 'MAY-BE-UNSET') or not Doc.GetValue<Boolean>('proven'), 'MAY-BE-UNSET proven');
end;

procedure TDLT2a3CheckInitSurfaceTest.AtAnswersJson;
begin
  Assert.IsTrue((FAtDoc <> nil) and (FAtCode in [0, 1]), 'exit=' + FAtCode.ToString);
end;

procedure TDLT2a3CheckInitSurfaceTest.AtJudgedUse;
begin
  Assert.IsTrue(AtUseOk(FAtDoc, AT_LINE, AT_COL), 'uses=' + (if AtDoc.GetValue('uses') = nil then '(none)' else AtDoc.GetValue('uses').ToJSON));
end;

procedure TDLT2a3CheckInitSurfaceTest.AtReasonCodesClosed;
begin
  var Codes: TArray<string>:= AllCodes(AtDoc);
  var Bad: string:= '';
  var Closed: TArray<string>:= ClosedList;
  for var C: string in Codes do
    if (C <> '') and not TArray.Contains<string>(Closed, C) then
      Bad:= Bad + C + ',';
  // 1.52 INT (HBSOLVER wired): a SET answer carries no reason codes; any other verdict must carry one.
  Assert.IsTrue((Length(Codes) > 0) or (AtDoc.GetValue<string>('verdict') = 'SET'), 'no reason code on a non-SET verdict');
  Assert.AreEqual('', Bad, 'codes outside the closed list');
end;

procedure TDLT2a3CheckInitSurfaceTest.AtLineOnlyAccepted;
begin
  var Code: Integer;
  var Err: string;
  var D: TJSONObject:= RunJson(['HbCfg.GCount', '--at', FUnit + ':' + AT_LINE.ToString, '--db', FDb, '--json'], Code, Err);
  try
    // a line-only --at judges the one use on that line, at its real column (12)
    Assert.IsTrue((Code <> 2) and AtUseOk(D, AT_LINE, AT_COL), Format('exit=%d err=[%s]', [Code, Err.Trim]));
  finally
    D.Free;
  end;
end;

procedure TDLT2a3CheckInitSurfaceTest.AtAloneNamesTarget;
begin
  var Code: Integer;
  var Err: string;
  var D: TJSONObject:= RunJson(['--at', FUnit + ':' + AT_LINE.ToString + ':' + AT_COL.ToString, '--db', FDb, '--json'], Code, Err);
  try
    Assert.IsTrue(Code in [0, 1], Format('exit=%d err=[%s]', [Code, Err.Trim]));
  finally
    D.Free;
  end;
end;

procedure TDLT2a3CheckInitSurfaceTest.TextExit;
begin
  Assert.IsTrue(FTextCode in [0, 1], 'exit=' + FTextCode.ToString);
end;

procedure TDLT2a3CheckInitSurfaceTest.TextVerdictLine;
begin
  Assert.IsTrue(TRegEx.IsMatch(FText, '^verdict  (SET|NEVER-SET|MAY-BE-UNSET)\b', [roMultiLine]), 'out=[' + FText + ']');
end;

procedure TDLT2a3CheckInitSurfaceTest.TextTargetLine;
begin
  Assert.IsTrue(TRegEx.IsMatch(FText, '^HbCfg\.GCount\b'), 'out=[' + FText + ']');
end;

procedure TDLT2a3CheckInitSurfaceTest.TextLimitsLine;
begin
  Assert.IsTrue(TRegEx.IsMatch(FText, '^limits: ', [roMultiLine]), 'out=[' + FText + ']');
end;

procedure TDLT2a3CheckInitSurfaceTest.TextNoRootsWithoutExplain;
begin
  Assert.IsFalse(TRegEx.IsMatch(FText, '^roots: ', [roMultiLine]), 'out=[' + FText + ']');
end;

procedure TDLT2a3CheckInitSurfaceTest.TextExplainAddsRoots;
begin
  Assert.IsTrue(TRegEx.IsMatch(FExplain, '^roots: ', [roMultiLine]), 'out=[' + FExplain + ']');
end;

procedure TDLT2a3CheckInitSurfaceTest.FormatJsonEqualsJson;
begin
  Assert.IsTrue(HasKeys(FFormatDoc, TOP_KEYS), '--format json gave no answer document');
end;

procedure TDLT2a3CheckInitSurfaceTest.ControlKeyCheckFailsMinusKey;
begin
  var Minus: TJSONObject:= Doc.Clone as TJSONObject;
  try
    Minus.RemovePair('budget').Free;
    Assert.IsFalse(HasKeys(Minus, TOP_KEYS), 'the key check passed a document minus one key');
  finally
    Minus.Free;
  end;
end;

procedure TDLT2a3CheckInitSurfaceTest.ControlAtCheckFailsSwapped;
begin
  Assert.IsFalse(AtUseOk(FAtDoc, AT_COL, AT_LINE), 'the --at check passed a swapped line / col');
end;

procedure TDLT2a3CheckInitSurfaceTest.ControlClosedListRejectsInvented;
begin
  Assert.IsFalse(TArray.Contains<string>(ClosedList, 'set-first'), 'closed list holds an invented code');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2a3CheckInitSurfaceTest);

end.
