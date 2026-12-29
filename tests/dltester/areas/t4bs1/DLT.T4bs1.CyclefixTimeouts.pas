unit DLT.T4bs1.CyclefixTimeouts;

/// <summary>Twin of run_cyclefix_timeouts.ps1 (owner ruling 2026-10-26, lane X-BT): the time limits of `cycles --fix` read from the SOURCE -- no default build timeout in the engine and none for IDE runs, ProcRun reads a limit &lt;= 0 as no deadline, the plugin's cancel grace is above the engine's child stand-down, every IDE cycle-fix job takes a graceful Cancel, the whole-apply child limit derives from --build-timeout.</summary>
/// <remarks>Same 8 checks as the runner (T1, T2, T3, T4, T5, T5b, T6, T7). Source only, no engine: the integer constants of the engine / plugin units are evaluated in source order exactly as the runner's Get-IntConsts does (names of earlier constants substituted, a right-hand side that is not integer arithmetic skipped). Category t4bs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cyclefix_timeouts.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs1')]
  TDLT4bs1CyclefixTimeoutsTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Evaluates the source constants once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1CyclefixTimeoutsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.RegularExpressions,
  DLT.Paths,
  DLT.T4bs1.Common;

type
  /// <summary>Integer constants of a unit, by name (case-insensitive, as a PowerShell hashtable).</summary>
  TConsts = TDictionary<string, Int64>;

  /// <summary>Recursive-descent evaluation of + - * ( ) over integers.</summary>
  TArith = record
  strict private
    FText: string;
    FPos: Integer;
    function Peek: Char;
    function Factor: Int64;
    function Term: Int64;
    function Expr: Int64;
  public
    /// <summary>Evaluates an expression of digits, + - * and parentheses.</summary>
    /// <param name="pText">The expression.</param>
    /// <returns>The value.</returns>
    class function Eval(const pText: string): Int64; static;
  end;

function TArith.Peek: Char;
begin
  while (FPos <= FText.Length) and (FText[FPos] = ' ') do
    Inc(FPos);
  Result:= (if FPos <= FText.Length then FText[FPos] else #0);
end;

function TArith.Factor: Int64;
begin
  var C: Char:= Peek;
  if C = '-' then
  begin
    Inc(FPos);
    Exit(-Factor);
  end;
  if C = '(' then
  begin
    Inc(FPos);
    Result:= Expr;
    if Peek = ')' then
      Inc(FPos);
    Exit;
  end;
  var Start: Integer:= FPos;
  while (FPos <= FText.Length) and CharInSet(FText[FPos], ['0'..'9']) do
    Inc(FPos);
  Result:= StrToInt64(FText.Substring(Start - 1, FPos - Start));
end;

function TArith.Term: Int64;
begin
  Result:= Factor;
  while Peek = '*' do
  begin
    Inc(FPos);
    Result:= Result * Factor;
  end;
end;

function TArith.Expr: Int64;
begin
  Result:= Term;
  while CharInSet(Peek, ['+', '-']) do
  begin
    var Op: Char:= Peek;
    Inc(FPos);
    var R: Int64:= Term;
    Result:= (if Op = '+' then Result + R else Result - R);
  end;
end;

class function TArith.Eval(const pText: string): Int64;
begin
  var A: TArith:= Default(TArith);
  A.FText:= pText;
  A.FPos:= 1;
  Result:= A.Expr;
end;

/// <summary>The runner's Get-IntConsts: every `Name = &lt;integer expression&gt;;` line of a unit, in source order.</summary>
/// <param name="pPath">The unit.</param>
/// <param name="pVals">Receives the constants (earlier ones are substituted into later ones).</param>
procedure GetIntConsts(const pPath: string; pVals: TConsts);
begin
  for var L: string in TFile.ReadAllLines(pPath) do
  begin
    var M: TMatch:= TRegEx.Match(L, '^\s*([A-Za-z_]\w*)\s*=\s*([^;''{]+);');
    if not M.Success then
      Continue;
    var Rhs: string:= M.Groups[2].Value;
    var Keys: TArray<string>:= pVals.Keys.ToArray;
    TArray.Sort<string>(Keys, TComparer<string>.Construct(
      function(const pA, pB: string): Integer
      begin
        Result:= pB.Length - pA.Length;
      end));
    for var K: string in Keys do
      Rhs:= TRegEx.Replace(Rhs, '\b' + K + '\b', IntToStr(pVals[K]), [roIgnoreCase]);
    if not TRegEx.IsMatch(Rhs, '^[\d\s\+\*\(\)\-]+$') then
      Continue;
    pVals.AddOrSetValue(M.Groups[1].Value, TArith.Eval(Rhs));
  end;
end;

/// <summary>Source text of a repo-relative file, '' when absent (the runner's Src).</summary>
function Src(const pRel: string): string;
begin
  var P: string:= TDLPaths.Repo(pRel);
  Result:= (if TFile.Exists(P) then TFile.ReadAllText(P) else '');
end;

/// <summary>Constant value or -1 when absent.</summary>
function ValOf(pVals: TConsts; const pName: string): Int64;
begin
  if not pVals.TryGetValue(pName, Result) then
    Result:= -1;
end;

procedure TDLT4bs1CyclefixTimeoutsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var E: TConsts:= TConsts.Create(TIStringComparer.Ordinal);
  var G: TConsts:= TConsts.Create(TIStringComparer.Ordinal);
  var P: TConsts:= TConsts.Create(TIStringComparer.Ordinal);
  try
    GetIntConsts(TDLPaths.Repo('src\cli\DRagLint.CLI.CycleFix.pas'), E);
    GetIntConsts(TDLPaths.Repo('src\refactor\DRagLint.Refactor.CompileGate.pas'), G);
    for var Pair: TPair<string, Int64> in G do
      if not E.ContainsKey(Pair.Key) then
        E.Add(Pair.Key, Pair.Value);
    GetIntConsts(TDLPaths.Repo('src\delphi-plugin\DragLint.Plugin.CycleFix.pas'), P);
    var Missing: string:= '';
    for var N: string in ['CDefaultBuildTimeoutS', 'CSecondBuild', 'CReindexTimeoutMs', 'CReindexSteps', 'CKillMarginMs', 'CChildStandDownMs'] do
      if not E.ContainsKey(N) then
        Missing:= Missing + (if Missing = '' then '' else ', ') + N;
    for var N: string in ['CYCLE_FIX_TIMEOUT_MS', 'CYCLE_FIX_CANCEL_GRACE_MS'] do
      if not P.ContainsKey(N) then
        Missing:= Missing + (if Missing = '' then '' else ', ') + N;
    FRec.Add('T1 the engine and plugin constants parse', Missing = '', 'missing: ' + Missing);
    FRec.Add('T2 the engine''s default build limit is 0 (none)', E.ContainsKey('CDefaultBuildTimeoutS') and (E['CDefaultBuildTimeoutS'] = 0),
      'got: ' + IntToStr(ValOf(E, 'CDefaultBuildTimeoutS')));
    FRec.Add('T3 the plugin CYCLE_FIX_TIMEOUT_MS is 0 (none)', P.ContainsKey('CYCLE_FIX_TIMEOUT_MS') and (P['CYCLE_FIX_TIMEOUT_MS'] = 0),
      'got: ' + IntToStr(ValOf(P, 'CYCLE_FIX_TIMEOUT_MS')));
    var ProcRun: string:= Src('src\delphi-plugin\DragLint.Plugin.ProcRun.pas');
    FRec.Add('T4 ProcRun reads a limit <= 0 as no deadline',
      TT4.Rx(ProcRun, 'Deadline:=\s*if ATimeoutMs > 0 then (?:GetTickCount64|Stalled) \+ UInt64\(ATimeoutMs\) else High\(UInt64\);'));
    var GraceOk: Boolean:= E.ContainsKey('CChildStandDownMs') and P.ContainsKey('CYCLE_FIX_CANCEL_GRACE_MS') and
      (P['CYCLE_FIX_CANCEL_GRACE_MS'] > E['CChildStandDownMs']);
    FRec.Add('T5 the plugin cancel grace is above the engine''s CChildStandDownMs', GraceOk,
      IntToStr(ValOf(P, 'CYCLE_FIX_CANCEL_GRACE_MS')) + ' ms vs ' + IntToStr(ValOf(E, 'CChildStandDownMs')) + ' ms');
    FRec.Add('T5b positive control: an equal grace is NOT above', not (Int64(60000) > Int64(60000)));  // dl:ok large-magic-number@93da, magic-literal@93da -- REVIEWED 2026-12-06 DTEST4B: expected fixture line number or literal copied from the runner check
    var Jobs: string:= Src('src\delphi-plugin\DragLint.Plugin.UsesDepsFrame.pas') + Src('src\delphi-plugin\DragLint.Plugin.StructureForm.pas');
    var GraceSites: Integer:= TRegEx.Matches(Jobs, 'Job\.CancelGraceMs\s*:=\s*CYCLE_FIX_CANCEL_GRACE_MS\s*;').Count;
    var LimitSites: Integer:= TRegEx.Matches(Jobs, 'Job\.TimeoutMs\s*:=\s*CYCLE_FIX_TIMEOUT_MS\s*;').Count;
    FRec.Add('T6 every IDE cycle-fix job takes a graceful Cancel (3 of 3)', (GraceSites = 3) and (LimitSites = 3),  // dl:ok magic-literal@9ce2 -- REVIEWED 2026-12-06 DTEST4B: expected fixture line number or literal copied from the runner check
      'CancelGraceMs sites=' + IntToStr(GraceSites) + ', TimeoutMs sites=' + IntToStr(LimitSites));
    var M: TMatch:= TRegEx.Match(Src('src\cli\DRagLint.CLI.CycleFix.pas'), 'function ChildApplyLimitMs: Cardinal;\s*begin(.*?)\bend;', [roSingleLine]);
    var Body: string:= (if M.Success then M.Groups[1].Value else '');
    FRec.Add('T7 ChildApplyLimitMs: INFINITE when unbounded, else 3 builds + CReindexSteps + CKillMarginMs',
      TT4.Rx(Body, 'GBuildTimeoutMs = INFINITE then Exit\(INFINITE\)') and TT4.Rx(Body, '\(1 \+ CSecondBuild\) \* GBuildTimeoutMs') and
      TT4.Rx(Body, 'CReindexSteps\) \* CReindexTimeoutMs') and TT4.Rx(Body, 'CKillMarginMs'), Body);
  finally
    P.Free;
    G.Free;
    E.Free;
  end;
end;

procedure TDLT4bs1CyclefixTimeoutsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs1CyclefixTimeoutsTest.T1CyclefixTimeoutsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1CyclefixTimeoutsCheck', ['T1 the engine and plugin constants parse', 'T2 the engine''s default build limit is 0 (none)',
    'T3 the plugin CYCLE_FIX_TIMEOUT_MS is 0 (none)', 'T4 ProcRun reads a limit <= 0 as no deadline',
    'T5 the plugin cancel grace is above the engine''s CChildStandDownMs', 'T5b positive control: an equal grace is NOT above',
    'T6 every IDE cycle-fix job takes a graceful Cancel (3 of 3)',
    'T7 ChildApplyLimitMs: INFINITE when unbounded, else 3 builds + CReindexSteps + CKillMarginMs']);
  TDUnitX.RegisterTestFixture(TDLT4bs1CyclefixTimeoutsTest);

end.
