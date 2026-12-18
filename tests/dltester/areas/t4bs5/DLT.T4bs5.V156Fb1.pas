unit DLT.T4bs5.V156Fb1;

/// <summary>Twin of run_v156_FB1.ps1 (1.56 FB1 field-lineage chart / answer checks: `ask value-origin` / `ask value-use` over tests\fixtures\v156\FB-1, arms A..G; the H arm needs an engine from before 1.56 (-BaseExe) and is the runner's SKIP).</summary>
/// <remarks>Native twin (1.70 TESTCONVBV, replaces the pwsh-child wrapper): 27 checks + the runner's closing PASS line = 28 tests, one per check id of the runner. The engine runs through TTwinKit.Eng (in-process, or a spawn in exe mode); the answer is read from the meta.json emitter object and the graph.dot of each ask --out-root. Needs Graphviz dot.exe like the runner: without it every check ends as a SKIP. Category t4bs5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v156_FB1.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs5')]
  TDLT4bs5V156Fb1Test = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole runner once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1V156Fb1Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.DotExe,
  DLT.Engine,
  DLT.TwinKit;

const
  CheckIds: array[0..27] of string = (
    'P0 the fixture index holds value rows AND pre-1.56 rows', 'A1 answered, exit 0', 'A2 step 1 = the two fields of the product',
    'A3 four rows, all four VALUE rows, no pre-1.56 row', 'A4 classes follow the declarations: 2 float (FPrice, pPrice), 2 int (FQty, pQty)',
    'A5 the index tracks values; every row clickable', 'A6 the two parameters are reported as not followed', 'A7 rows name the far end and its class',
    'A8 one edge per row, pointing at the selection', 'A9 no not-tracked note on a tracking index', 'B1 six rows',
    'B2 the caller''s argument is the result of Twice, then its parameter',
    'B3 all six are ValueRows: the pre-1.56 row of Twice has a classed twin and is drawn once',
    'B4 POSITIVE CONTROL of FlowRows: a string field has one row, without a class', 'C1 answered, exit 0',
    'C2 step 1 = FTotal, FLabel, the IntToStr argument', 'C3 six rows, all value rows (IntToStr argument and GLastTotal have classed twins)',
    'C4 step 2: three CURRENCY values (FTotal is Currency) reach a Boolean field, a unit variable and a result; the tag says VALUE, never the Boolean field''s type',
    'C5 a callee outside the index is drawn by name and not followed', 'C6 edges point away from the selection',
    'C7 a string compared: one BOOL value row beside the int result and two class-less rows', 'D1 answered with zero rows',
    'D2 the focus says why: a write site and no row', 'E1 the callee''s parameter, then the callee''s result',
    'F1 a procedure has no value: exit 1, and the answer says so', 'F2 no chart was answered', 'G1 step 1 still counts three, one is hidden and said',
    'run_v156_FB1');

type
  /// <summary>One `ask` answer: exit code, output, the emitter object of meta.json and the text of graph.dot.</summary>
  TFbAsk = class
  public
    /// <summary>Engine exit code.</summary>
    ExitCode: Integer;
    /// <summary>Stdout and stderr together.</summary>
    Both: string;
    /// <summary>Stdout only.</summary>
    StdOut: string;
    /// <summary>The emitter object of the first meta.json under the out-root; nil when none.</summary>
    Emitter: TJSONValue;
    /// <summary>Text of the graph.dot beside that meta.json; empty when none.</summary>
    DotText: string;
    /// <summary>Frees the parsed emitter.</summary>
    destructor Destroy; override;
    /// <summary>Integer member of the emitter; -1 when the emitter or the member is missing.</summary>
    /// <param name="pKey">Member name.</param>
    /// <returns>The value.</returns>
    function F(const pKey: string): Integer;
    /// <summary>Number of `a -> b [` edge lines in the dot text.</summary>
    /// <returns>The count.</returns>
    function Edges: Integer;
  end;

destructor TFbAsk.Destroy;
begin
  Emitter.Free;
  inherited;
end;

function TFbAsk.F(const pKey: string): Integer;
begin
  Result:= -1;
  if (Emitter <> nil) and (Emitter.FindValue(pKey) <> nil) then
    Result:= C4Int(Emitter, pKey);
end;

function TFbAsk.Edges: Integer;
begin
  Result:= TRegEx.Matches(DotText, '^\s+\S+ -> \S+ \[', [roMultiLine]).Count;
end;

type
  /// <summary>The recorder of the runner's checks and whether every one of them passed (the runner's closing PASS line).</summary>
  TFbRun = record
    /// <summary>The recorder the checks go to.</summary>
    Rec: TC4Rec;
    /// <summary>False once one check failed.</summary>
    AllOk: Boolean;
    /// <summary>Records one check.</summary>
    /// <param name="pId">Check id.</param>
    /// <param name="pOk">The verdict.</param>
    /// <param name="pDetail">Text shown when the check is red.</param>
    procedure Add(const pId: string; pOk: Boolean; const pDetail: string);
  end;

procedure TFbRun.Add(const pId: string; pOk: Boolean; const pDetail: string);
begin
  Rec.Add(pId, pOk, pDetail);
  AllOk:= AllOk and pOk;
end;
/// <summary>Asks one question over the fixture index; the answer is read back from the out-root.</summary>
function Ask(pFx: TC4Fx; var pNo: Integer; const pQuestion, pTarget: string; const pMore: array of string): TFbAsk;
begin
  Inc(pNo);
  var OutRoot: string:= pFx.P('ask' + IntToStr(pNo));
  var A: TArray<string>:= ['ask', pQuestion, '--target', pTarget, '--project', pFx.P('fx\Fb1.dproj'), '--db', pFx.P('fx\fb1.sqlite'), '--plain', '--out-root', OutRoot];
  for var S: string in pMore do
    A:= A + [S];
  var R: TDLRunResult:= TTwinKit.Eng(pFx, A);
  Result:= TFbAsk.Create;
  Result.ExitCode:= R.ExitCode;
  Result.Both:= R.Both;
  Result.StdOut:= R.StdOut;
  if not TDirectory.Exists(OutRoot) then
    Exit;
  var Metas: TArray<string>:= TDirectory.GetFiles(OutRoot, 'meta.json', TSearchOption.soAllDirectories);
  if Length(Metas) = 0 then
    Exit;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(TFile.ReadAllText(Metas[0]));
  try
    var E: TJSONValue:= (if J = nil then nil else J.FindValue('emitter'));
    if E <> nil then
      Result.Emitter:= TJSONObject.ParseJSONValue(E.ToJSON);
  finally
    J.Free;
  end;
  var G: string:= TPath.Combine(TPath.GetDirectoryName(Metas[0]), 'graph.dot');
  if TFile.Exists(G) then
    Result.DotText:= TFile.ReadAllText(G);
end;

/// <summary>First column of the first row of a SELECT over the fixture DB; -1 when the query failed or the value is not a number.</summary>
function Scalar(pFx: TC4Fx; const pQuery: string): Integer;
begin
  Result:= -1;
  var T: TTwinRows:= TTwinKit.Sql(pFx, pFx.P('fx\fb1.sqlite'), pQuery);
  if (T.Count > 0) and (Length(T.Cols) > 0) then
    Result:= StrToIntDef(T.Cell(0, T.Cols[0]), -1);
end;

/// <summary>Arm A  value-origin of a Currency field of the runner.</summary>
procedure ArmA(var pRun: TFbRun; pFx: TC4Fx; var pNo: Integer);
begin
  var R: TFbAsk:= Ask(pFx, pNo, 'value-origin', 'uFb1.TOrder.FTotal', []);
  try
    pRun.Add(CheckIds[1], (R.ExitCode = 0) and TRegEx.IsMatch(R.StdOut, '^COMMAND value-origin ', [roMultiLine]), 'exit=' + IntToStr(R.ExitCode) + ' err=' + R.Both);
    pRun.Add(CheckIds[2], R.F('Step1') = 2, 'Step1=' + IntToStr(R.F('Step1')));
    pRun.Add(CheckIds[3], (R.F('Rows') = 4) and (R.F('ValueRows') = 4) and (R.F('FlowRows') = 0), 'Rows=' + IntToStr(R.F('Rows')) + ' Value=' + IntToStr(R.F('ValueRows')) + ' Flow=' + IntToStr(R.F('FlowRows')));  // dl:ok magic-literal@2223 -- REVIEWED 2026-12-18 TESTCONVBV: the literal is the runner's expected count (run_v156_FB1.ps1), kept as written for the 1:1 comparison
    pRun.Add(CheckIds[4], (R.F('FloatRows') = 2) and (R.F('IntRows') = 2), 'float=' + IntToStr(R.F('FloatRows')) + ' int=' + IntToStr(R.F('IntRows')));
    pRun.Add(CheckIds[5], C4IsTrue(R.Emitter, 'ValueTracking') and C4IsTrue(R.Emitter, 'AllClickable'), 'tracking/clickable not both true');
    pRun.Add(CheckIds[6], (R.F('Unfollowed') = 2) and C4Rx(R.DotText, 'stopped after 2 steps: 2 ends not followed'), 'Unfollowed=' + IntToStr(R.F('Unfollowed')));
    pRun.Add(CheckIds[7], C4Rx(R.DotText, 'TOrder\.FQty  \[int\]') and C4Rx(R.DotText, 'TOrder\.SetQty\(pQty\)  \[int\]'), '');
    pRun.Add(CheckIds[8], (R.Edges = 4) and TRegEx.IsMatch(R.DotText, '^\s+t1:p1 -> focus ', [roMultiLine, roIgnoreCase]), 'edges=' + IntToStr(R.Edges));  // dl:ok magic-literal@fcec -- REVIEWED 2026-12-18 TESTCONVBV: the literal is the runner's expected count (run_v156_FB1.ps1), kept as written for the 1:1 comparison
    pRun.Add(CheckIds[9], not C4Rx(R.DotText, 'NOT tracked'), '');
  finally
    R.Free;
  end;
end;

/// <summary>Arm B  --depth 4 crosses the call of the runner.</summary>
procedure ArmB(var pRun: TFbRun; pFx: TC4Fx; var pNo: Integer);
begin
  var R: TFbAsk:= Ask(pFx, pNo, 'value-origin', 'uFb1.TOrder.FTotal', ['--depth', '4']);
  try
    pRun.Add(CheckIds[10], R.F('Rows') = 6, 'Rows=' + IntToStr(R.F('Rows')));  // dl:ok magic-literal@2663 -- REVIEWED 2026-12-18 TESTCONVBV: the literal is the runner's expected count (run_v156_FB1.ps1), kept as written for the 1:1 comparison
    pRun.Add(CheckIds[11], C4Rx(R.DotText, 'result of Twice') and C4Rx(R.DotText, 'Twice\(pN\)  \[int\]'), '');
    pRun.Add(CheckIds[12], (R.F('FlowRows') = 0) and (R.F('ValueRows') = 6), 'Flow=' + IntToStr(R.F('FlowRows')) + ' Value=' + IntToStr(R.F('ValueRows')));  // dl:ok magic-literal@904d -- REVIEWED 2026-12-18 TESTCONVBV: the literal is the runner's expected count (run_v156_FB1.ps1), kept as written for the 1:1 comparison
  finally
    R.Free;
  end;
  R:= Ask(pFx, pNo, 'value-origin', 'uFb1.TOrder.FName', []);
  try
    pRun.Add(CheckIds[13], (R.F('Rows') = 1) and (R.F('FlowRows') = 1) and (R.F('ValueRows') = 0) and not C4Rx(R.DotText, 'pName\)  \['), 'Rows=' + IntToStr(R.F('Rows')) + ' Flow=' + IntToStr(R.F('FlowRows')) + ' Value=' + IntToStr(R.F('ValueRows')));
  finally
    R.Free;
  end;
end;

/// <summary>Arm C  value-use of an Integer field of the runner.</summary>
procedure ArmC(var pRun: TFbRun; pFx: TC4Fx; var pNo: Integer);
begin
  var R: TFbAsk:= Ask(pFx, pNo, 'value-use', 'uFb1.TOrder.FQty', []);
  try
    pRun.Add(CheckIds[14], (R.ExitCode = 0) and TRegEx.IsMatch(R.StdOut, '^COMMAND value-use ', [roMultiLine]), 'exit=' + IntToStr(R.ExitCode) + ' err=' + R.Both);
    pRun.Add(CheckIds[15], R.F('Step1') = 3, 'Step1=' + IntToStr(R.F('Step1')));  // dl:ok magic-literal@2f83 -- REVIEWED 2026-12-18 TESTCONVBV: the literal is the runner's expected count (run_v156_FB1.ps1), kept as written for the 1:1 comparison
    pRun.Add(CheckIds[16], (R.F('Rows') = 6) and (R.F('ValueRows') = 6) and (R.F('FlowRows') = 0), 'Rows=' + IntToStr(R.F('Rows')) + ' Value=' + IntToStr(R.F('ValueRows')) + ' Flow=' + IntToStr(R.F('FlowRows')));  // dl:ok magic-literal@bb23 -- REVIEWED 2026-12-18 TESTCONVBV: the literal is the runner's expected count (run_v156_FB1.ps1), kept as written for the 1:1 comparison
    pRun.Add(CheckIds[17], (R.F('BoolRows') = 0) and (R.F('CurrencyRows') = 3) and C4Rx(R.DotText, 'TOrder\.FPaid  \[currency value\]')  // dl:ok magic-literal@fb85 -- REVIEWED 2026-12-18 TESTCONVBV: the literal is the runner's expected count (run_v156_FB1.ps1), kept as written for the 1:1 comparison
      and not C4Rx(R.DotText, 'TOrder\.FPaid  \[(currency|bool)\]') and C4Rx(R.DotText, 'result of TOrder\.Total  \[currency value\]'),
      'bool=' + IntToStr(R.F('BoolRows')) + ' currency=' + IntToStr(R.F('CurrencyRows')));
    pRun.Add(CheckIds[18], C4Rx(R.DotText, 'argument 1 of IntToStr \(not in this index\)') and C4Rx(R.DotText, 'not followed'), '');
    pRun.Add(CheckIds[19], TRegEx.IsMatch(R.DotText, '^\s+focus -> t1:p1 ', [roMultiLine, roIgnoreCase]), '');
  finally
    R.Free;
  end;
  R:= Ask(pFx, pNo, 'value-use', 'uFb1.TOrder.FName', []);
  try
    pRun.Add(CheckIds[20], (R.F('Rows') = 4) and (R.F('BoolRows') = 1) and (R.F('IntRows') = 1) and (R.F('FlowRows') = 2) and C4Rx(R.DotText, 'TOrder\.FPaid  \[bool value\]'),  // dl:ok magic-literal@c307 -- REVIEWED 2026-12-18 TESTCONVBV: the literal is the runner's expected count (run_v156_FB1.ps1), kept as written for the 1:1 comparison
      'Rows=' + IntToStr(R.F('Rows')) + ' bool=' + IntToStr(R.F('BoolRows')) + ' int=' + IntToStr(R.F('IntRows')) + ' Flow=' + IntToStr(R.F('FlowRows')));
  finally
    R.Free;
  end;
end;

/// <summary>Arm D  a field assigned only from a literal of the runner.</summary>
procedure ArmD(var pRun: TFbRun; pFx: TC4Fx; var pNo: Integer);
begin
  var R: TFbAsk:= Ask(pFx, pNo, 'value-origin', 'uFb1.TOrder.FRate', []);
  try
    pRun.Add(CheckIds[21], (R.ExitCode = 0) and (R.F('Step1') = 0) and (R.F('Rows') = 0), 'exit=' + IntToStr(R.ExitCode) + ' Step1=' + IntToStr(R.F('Step1')));
    pRun.Add(CheckIds[22], C4Rx(R.DotText, 'no source row: 1 write site in the index'), '');
  finally
    R.Free;
  end;
end;

/// <summary>Arm E  value-use of a parameter of the runner.</summary>
procedure ArmE(var pRun: TFbRun; pFx: TC4Fx; var pNo: Integer);
begin
  var R: TFbAsk:= Ask(pFx, pNo, 'value-use', 'uFb1.Feed.pCount', []);
  try
    pRun.Add(CheckIds[23], (R.F('Step1') = 1) and (R.F('Rows') = 2) and C4Rx(R.DotText, 'Twice\(pN\)  \[int value\]') and C4Rx(R.DotText, 'result of Twice  \[int value\]'),
      'Step1=' + IntToStr(R.F('Step1')) + ' Rows=' + IntToStr(R.F('Rows')));
  finally
    R.Free;
  end;
end;

/// <summary>Arm F  refusal of the runner.</summary>
procedure ArmF(var pRun: TFbRun; pFx: TC4Fx; var pNo: Integer);
begin
  var R: TFbAsk:= Ask(pFx, pNo, 'value-origin', 'uFb1.Feed', []);
  try
    pRun.Add(CheckIds[24], (R.ExitCode = 1) and C4Rx(R.Both, 'is a procedure: it returns no value'), 'exit=' + IntToStr(R.ExitCode));
    pRun.Add(CheckIds[25], R.Emitter = nil, '');
  finally
    R.Free;
  end;
end;

/// <summary>Arm G  --cap of the runner.</summary>
procedure ArmG(var pRun: TFbRun; pFx: TC4Fx; var pNo: Integer);
begin
  var R: TFbAsk:= Ask(pFx, pNo, 'value-use', 'uFb1.TOrder.FQty', ['--cap', '2']);
  try
    pRun.Add(CheckIds[26], (R.F('Step1') = 3) and (R.F('Hidden') >= 1) and C4Rx(R.DotText, '\+1 more row not drawn'), 'Step1=' + IntToStr(R.F('Step1')) + ' Hidden=' + IntToStr(R.F('Hidden')));  // dl:ok magic-literal@efbf -- REVIEWED 2026-12-18 TESTCONVBV: the literal is the runner's expected count (run_v156_FB1.ps1), kept as written for the 1:1 comparison
  finally
    R.Free;
  end;
end;

/// <summary>Records the checks of the A..G arms of the runner.</summary>
procedure RunArms(var pRun: TFbRun; pFx: TC4Fx);
begin
  var No: Integer:= 0;
  var ValueRows: Integer:= Scalar(pFx, 'SELECT COUNT(*) FROM data_flows WHERE val_class <> ''''');
  var FlowRows: Integer:= Scalar(pFx, 'SELECT COUNT(*) FROM data_flows WHERE val_class = ''''');
  pRun.Add(CheckIds[0], (ValueRows > 0) and (FlowRows > 0), 'value=' + IntToStr(ValueRows) + ' flow=' + IntToStr(FlowRows));
  ArmA(pRun, pFx, No);
  ArmB(pRun, pFx, No);
  ArmC(pRun, pFx, No);
  ArmD(pRun, pFx, No);
  ArmE(pRun, pFx, No);
  ArmF(pRun, pFx, No);
  ArmG(pRun, pFx, No);
end;

procedure TDLT4bs5V156Fb1Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Dot: string:= DotExe;
  if Dot = '' then
  begin
    for var Id: string in CheckIds do
      FRec.Add(Id, True, 'SKIP: ' + DotSkipReason);
    Exit;
  end;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs5v156fb1');
  var OldDot: string:= GetEnvironmentVariable('DRAGLINT_DOT');
  var OldReport: string:= GetEnvironmentVariable('DRAGLINT_ASK_REPORT');
  SetEnvironmentVariable('DRAGLINT_DOT', PChar(Dot));
  SetEnvironmentVariable('DRAGLINT_ASK_REPORT', PChar(Fx.P('no-such-Ask-Report.ps1')));
  try
    Fx.CopyFixture('tests\fixtures\v156\FB-1', 'fx');
    TTwinKit.Eng(Fx, ['index', '--project', Fx.P('fx\Fb1.dproj'), '--db', Fx.P('fx\fb1.sqlite')]);
    var Run: TFbRun;
    Run.Rec:= FRec;
    Run.AllOk:= True;
    RunArms(Run, Fx);
    FRec.Add(CheckIds[27], Run.AllOk, 'a check of the runner failed');
  finally
    SetEnvironmentVariable('DRAGLINT_DOT', PChar(OldDot));
    SetEnvironmentVariable('DRAGLINT_ASK_REPORT', PChar(OldReport));
    Fx.Free;
  end;
end;

procedure TDLT4bs5V156Fb1Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs5V156Fb1Test.T1V156Fb1Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1V156Fb1Check', CheckIds);
  TDUnitX.RegisterTestFixture(TDLT4bs5V156Fb1Test);

end.
