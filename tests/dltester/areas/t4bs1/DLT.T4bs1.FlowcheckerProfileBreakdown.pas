unit DLT.T4bs1.FlowcheckerProfileBreakdown;

/// <summary>Twin of run_flowchecker_profile_breakdown.ps1 (docs\INBOX-flowchecker-is-half-of-lint-all.md): under DRAGLINT_PROFILE `lint-all` prints a FlowChecker.Check breakdown with its eight phase lines, the breakdown SUMS to the slot it decomposes (ratio 0.75 .. 1.05 -- the load-bearing partition bound), the findings are identical with and without the profiler, and the plain run prints no breakdown.</summary>
/// <remarks>Same 15 checks as the runner (A1 header, 8 A1 phase lines, A2 parsed / precision / sum, A3 x2, VACUITY). The A2 sum check is always recorded here (the runner skips it when the slot is 0, but its precision check fails then anyway). Fixture fixtures\uFlow.pas.txt is the runner's here-string verbatim; --rules-dir is the repo rules folder. DRAGLINT_PROFILE is set for the profiled spawn only and cleared for the plain one. The engine is SPAWNED (DLT.T3s1.Common). Category t4bs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_flowchecker_profile_breakdown.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs1')]
  TDLT4bs1FlowcheckerProfileBreakdownTest = class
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
    procedure T1FlowcheckerProfileBreakdownCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.RegularExpressions,
  System.Math,
  Winapi.Windows,
  DLT.Paths,
  DLT.T3s1.Common,
  DLT.T4bs1.Common;

const
  Phases: array[0..7] of string = ('CFG build', 'var table', 'definite-assignment solve', 'definite-assignment replay', 'interface derefs', 'liveness',
    'escape solve', 'escape rest');

/// <summary>The finding lines (`:line:col [severity]`) of a lint-all text, sorted and joined.</summary>
/// <param name="pText">The lint-all output.</param>
/// <param name="pCount">Receives the number of finding lines.</param>
/// <returns>The sorted lines joined with LF.</returns>
function FindingsOnly(const pText: string; out pCount: Integer): string;
begin
  var L: TList<string>:= TList<string>.Create;
  try
    for var S: string in TRegEx.Split(pText, '\r?\n') do
      if TT4.Rx(S, ':\d+:\d+\s+\[(error|warning|info|hint)\]') then
        L.Add(S);
    L.Sort;
    pCount:= L.Count;
    Result:= string.Join(#10, L.ToArray);
  finally
    L.Free;
  end;
end;

/// <summary>A float as text, locale independent.</summary>
/// <param name="pValue">The value.</param>
/// <returns>The text.</returns>
function Fl(pValue: Double): string;
begin
  Result:= FloatToStr(pValue, TFormatSettings.Invariant);
end;

/// <summary>First number captured by a pattern, -1 when absent.</summary>
/// <param name="pText">The text.</param>
/// <param name="pPattern">A pattern with one number group.</param>
/// <returns>The value.</returns>
function NumberOf(const pText, pPattern: string): Double;
begin
  var M: TMatch:= TRegEx.Match(pText, pPattern, [roIgnoreCase]);
  Result:= (if M.Success then StrToFloat(M.Groups[1].Value, TFormatSettings.Invariant) else -1);
end;

procedure TDLT4bs1FlowcheckerProfileBreakdownTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs1flowprof');
  try
    TT4.PutFix(Fx, 'uFlow.pas.txt', 'src\uFlow.pas');
    var Db: string:= Fx.P('flow.sqlite');
    TT3.Go(Fx, ['index', Fx.P('src'), '--db', Db]);
    var Rules: string:= TDLPaths.Repo('rules');
    SetEnvironmentVariable('DRAGLINT_PROFILE', nil);
    var WithP: string:= TT3.Profiled(Fx, ['lint-all', '--db', Db, '--rules-dir', Rules]);
    var NoP: string:= TT3.Go(Fx, ['lint-all', '--db', Db, '--rules-dir', Rules]).Both;
    FRec.Add('A1 the breakdown header is printed under DRAGLINT_PROFILE', TT4.Rx(WithP, 'FlowChecker\.Check breakdown'), 'no breakdown line');
    for var Ph: string in Phases do
      FRec.Add('A1 phase line present: ' + Ph, TT4.Rx(WithP, TRegEx.Escape(Ph)), 'phase missing from the profile');
    var Slot: Double:= NumberOf(WithP, 'FlowChecker\.Check\s+([0-9.]+) s');
    var Sum: Double:= NumberOf(WithP, 'FlowChecker\.Check breakdown\s+([0-9.]+) s');
    FRec.Add('A2 both the slot and the breakdown total were parsed', (Slot >= 0) and (Sum >= 0), 'slot=' + Fl(Slot) + ' sum=' + Fl(Sum));
    FRec.Add('A2 the slot printed enough precision to be divisible (vacuity guard)', Slot > 0,
      'slot=' + Fl(Slot) + ' -- 0 means the engine quantised the timing away and the partition bound below did NOT run');
    var Ratio: Double:= (if Slot > 0 then Sum / Slot else -1);
    FRec.Add('A2 the breakdown SUMS to the slot it decomposes (0.75..1.05)', InRange(Ratio, 0.75, 1.05),  // dl:ok magic-literal@d645 -- REVIEWED 2026-12-06 DTEST4B: expected fixture line number or literal copied from the runner check
      'slot=' + Fl(Slot) + ' s, breakdown sum=' + Fl(Sum) + ' s, ratio=' + Fl(Ratio));
    var Cp, Cn: Integer;
    var Fp: string:= FindingsOnly(WithP, Cp);
    var Fn: string:= FindingsOnly(NoP, Cn);
    FRec.Add('A3 CONTROL findings are IDENTICAL with and without the profiler', Fp = Fn, 'profiled=' + IntToStr(Cp) + ' plain=' + IntToStr(Cn));
    FRec.Add('A3 CONTROL the plain run prints NO breakdown', not TT4.Rx(NoP, 'FlowChecker\.Check breakdown'), 'profile output leaked into a non-profiled run');
    FRec.Add('VACUITY the fixture produced findings at all', Cn > 0, 'no findings -- the fixture exercises nothing and A3 would be trivially true');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs1FlowcheckerProfileBreakdownTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs1FlowcheckerProfileBreakdownTest.T1FlowcheckerProfileBreakdownCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1FlowcheckerProfileBreakdownCheck', ['A1 the breakdown header is printed under DRAGLINT_PROFILE', 'A1 phase line present: CFG build',
    'A1 phase line present: var table', 'A1 phase line present: definite-assignment solve', 'A1 phase line present: definite-assignment replay',
    'A1 phase line present: interface derefs', 'A1 phase line present: liveness', 'A1 phase line present: escape solve', 'A1 phase line present: escape rest',
    'A2 both the slot and the breakdown total were parsed', 'A2 the slot printed enough precision to be divisible (vacuity guard)',
    'A2 the breakdown SUMS to the slot it decomposes (0.75..1.05)', 'A3 CONTROL findings are IDENTICAL with and without the profiler',
    'A3 CONTROL the plain run prints NO breakdown', 'VACUITY the fixture produced findings at all']);
  TDUnitX.RegisterTestFixture(TDLT4bs1FlowcheckerProfileBreakdownTest);

end.
