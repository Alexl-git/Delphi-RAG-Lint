unit DLT.T4e8.RefactLazyInit;

/// <summary>Twin of run_refact_lazy_init.ps1 (lane 144 refact1): `lazy-init` moves a heavy initialization section into a
/// routine only when the static proof holds, names every refusal, and writes through the compile gate -- plan facts on
/// tests\fixtures\refactor\lazyinit, the exit-2 surface, the real bytes of an apply (verbatim body, same program output, backup,
/// CRLF, fixed point), the failed-after-build rollback, the unusable scratch mirror, and phase 2 `--defer` on
/// tests\fixtures\refactor\lazydefer (the work moves from unit init to first use).</summary>
/// <remarks>Plan and surface halves are compile-free; the apply halves build the fixture programs with msbuild and run the
/// engine's compile gate, each under one TT4eDcc slot, in the scratch folder, and (like the runner) are skipped with a SKIP
/// text when rsvars.bat is missing. The runner's 61 checks -> 61 tests. Category t4e8.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_refact_lazy_init.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e8')]
  TDLT4e8RefactLazyInitTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole runner once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e8RefactLazyInitCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,
  DLT.T4e8.Common,
  DLT.T4e8.RefactLab;

const
  FIXTURE = 'tests\fixtures\refactor\lazyinit';
  FIXTURE_DEFER = 'tests\fixtures\refactor\lazydefer';
  EXIT_USAGE = 2;
  EXIT_REFUSED = 1;
  STATEMENTS = 5;
  GATE_ENV = 'DRAGLINT_GATE_TEST_BREAK';
  SKIP_TEXT = 'SKIP the apply half: no rsvars.bat';
  FIRST_APPLY_ID = 28;
  D8_UNITS: array[0..4] of string = ('LiNone', 'LiBeginForm', 'LiEmpty', 'LiIfdef', 'LiInc');
  D8_KINDS: array[0..4] of string = ('no-section', 'no-section', 'empty-section', 'ifdef-around-section', 'include-in-section');
  IDS_ALL: array[0..60] of string = ('D1 the plan exits 0', 'D2 the document is lazy-init/1', 'D3 five top-level statements',
    'C1 control: one statement heavy, four light', 'D4 the heavy statement is the file access',
    'D5 a private global read only in its unit is a candidate', 'D6 an interface global read elsewhere is not',
    'D7 a light section says so', 'D8 LiNone refuses no-section', 'D8 LiBeginForm refuses no-section',
    'D8 LiEmpty refuses empty-section', 'D8 LiIfdef refuses ifdef-around-section', 'D8 LiInc refuses include-in-section',
    'D9 --all lists only the sections the rule reports', 'D10 --name names the routine',
    'C3 control: without --defer LiHeavy and LiCrossReader plan with no refusal',
    'F1 --defer refuses a section writing a global another unit reads', 'F2 --defer refuses a section that writes no global',
    'F3 --defer with --all exits 2', 'D11 the plans wrote nothing', 'S1 no scope exits 2', 'S2 --unit and --all together exit 2',
    'S3 --all --apply exits 2', 'S4 --apply without --project exits 2', 'S5 --apply --no-compile exits 2',
    'S6 an unknown unit exits 2', 'S7 --apply on a refusal exits 1', 'S8 none of them wrote anything',
    'A0 the untouched program builds', 'C2 control: the program prints sections, main and finalization',
    'A1 --apply exits 0, applied', 'A2 the body moved verbatim', 'A3 the section only calls the routine',
    'A4 the code above the section is untouched', 'A5 finalization is untouched', 'A6 a backup and recovery.txt', 'A7 CRLF kept',
    'A8 the program prints the same lines in the same order', 'P1 control: the comparison sees a swap',
    'A9 fixed point: a second run after a re-index is name-taken', 'A10 a second unit in the same program applies',
    'A11 still the same output', 'R1 past the scratch, a failed after build rolls back',
    'R2 the tree is byte- and time-identical', 'G1 a program the mirror cannot build: exit 1, scratch-unusable',
    'G2 the tree is identical, never built', 'E0 the untouched program builds',
    'C4 control: untouched, the work runs at unit init, before main',
    'E1 the plan names the entry points: the routines touching what the section writes', 'E2 the plan wrote nothing',
    'E3 --apply --defer exits 0, applied', 'E4 forward declaration after the implementation uses clause',
    'E5 each entry point calls the routine first', 'E6 a routine touching nothing the section writes is left alone',
    'E7 the section no longer calls it; finalization runs only after the work ran', 'E8 CRLF kept, a backup written',
    'E9 the work no longer runs at unit init: main starts first', 'E10 it runs exactly once, on first use',
    'E11 the same lines as before, only moved', 'E12 never used: the work and its finalization never run, exit 0',
    'E13 fixed point: a second --defer after a re-index is empty-section');

function Ids: TArray<string>;
begin
  SetLength(Result, Length(IDS_ALL));
  for var I: Integer:= 0 to High(IDS_ALL) do
    Result[I]:= IDS_ALL[I];
end;

/// <summary>Records the next check of the runner's fixed order.</summary>
procedure Chk(pRec: TC4Rec; pOk: Boolean; const pDetail: string);
begin
  pRec.Add(IDS_ALL[pRec.Count], pOk, pDetail);
end;

/// <summary>sections[0] of a plan, nil when absent.</summary>
function Sec(pJ: TJSONValue): TJSONValue;
begin
  Result:= nil;
  var A: TJSONArray:= TT4e8Refact.Arr(pJ, 'sections');
  if (A <> nil) and (A.Count > 0) then
    Result:= A.Items[0];
end;

function IsNull(pJ: TJSONValue; const pPath: string): Boolean;
begin
  var V: TJSONValue:= (if pJ = nil then nil else pJ.FindValue(pPath));
  Result:= (V = nil) or (V is TJSONNull);
end;

function IsFalse(pJ: TJSONValue; const pPath: string): Boolean;
begin
  Result:= (pJ <> nil) and (pJ.FindValue(pPath) is TJSONFalse);
end;

function JoinLines(const pText: string): string;  // dl:ok unused-global@24e9 -- REVIEWED 2026-12-08 DTEST4E-LINT: kept for 1:1 parity with the runner helper set; the runner names it, this twin may drop out of use
begin
  Result:= string.Join(#10, TT4e8.Lines(pText));
end;

function IndexOfLine(const pLines: TArray<string>; const pLine: string): Integer;
begin
  Result:= -1;
  for var I: Integer:= 0 to High(pLines) do
    if pLines[I] = pLine then
      Exit(I);
end;

function ProgLines(const pExe: string; const pArgs: array of string; out pExit: Integer): TArray<string>;
begin
  var R: TDLProcResult:= TDLProcess.Run(pExe, pArgs, TPath.GetDirectoryName(pExe));
  pExit:= R.ExitCode;
  Result:= TT4e8.Lines(R.StdOut);
end;

function Rx(const pText, pRx: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pRx, [roIgnoreCase]);
end;

procedure PlanHalf(pRec: TC4Rec; R: TT4e8Refact; Fx: TT4e8Fx; const A: TT4e8Proj);  // dl:ok param-name-prefix@cc20 -- REVIEWED 2026-12-08 DTEST4E-LINT: test callback signature fixed by the DUnitX / RTL declaration
begin
  var Before: string:= TT4e8Refact.TreeHash(A.Dir);
  var Base: TArray<string>:= ['lazy-init', '--db', A.Db, '--project', A.Proj, '--library-db', 'none', '--format', 'json'];
  var Plan: TC4Res:= R.RunJson(Base + ['--unit', 'LiHeavy', '--plan']);
  Chk(pRec, Plan.Code = 0, 'exit ' + Plan.Code.ToString);
  Chk(pRec, SameText(TT4e8Refact.Str(Plan.J, 'schema'), 'lazy-init/1'), TT4e8Refact.Str(Plan.J, 'schema'));
  var S: TJSONValue:= Sec(Plan.J);
  var Stmts: TJSONArray:= TT4e8Refact.Arr(S, 'statements');
  Chk(pRec, (Stmts <> nil) and (Stmts.Count = STATEMENTS), 'statements: ' + TT4e8Refact.ArrLen(S, 'statements').ToString);
  var HeavyN: Integer:= 0;
  var HeavyText: string:= '';
  if Stmts <> nil then
    for var E: TJSONValue in Stmts do
      if E.FindValue('heavy') is TJSONTrue then
      begin
        Inc(HeavyN);
        HeavyText:= E.GetValue<string>('text', '');
      end;
  Chk(pRec, (HeavyN = 1) and TT4e8Refact.IsTrue(S, 'heavy'), 'heavy statements: ' + HeavyN.ToString);
  Chk(pRec, Rx(HeavyText, 'TFile\.Exists'), HeavyText);
  var Gp, Gs: TJSONValue;
  Gp:= nil;
  Gs:= nil;
  var Gl: TJSONArray:= TT4e8Refact.Arr(S, 'globals');
  if Gl <> nil then
    for var E: TJSONValue in Gl do
    begin
      if (Gp = nil) and SameText(E.GetValue<string>('name', ''), 'GPrivate') then
        Gp:= E;
      if (Gs = nil) and SameText(E.GetValue<string>('name', ''), 'GShared') then
        Gs:= E;
    end;
  Chk(pRec, (Gp <> nil) and TT4e8Refact.IsTrue(Gp, 'lazy_candidate') and (TT4e8Refact.Int(Gp, 'readers_elsewhere') = 0), 'GPrivate');
  Chk(pRec, (Gs <> nil) and IsFalse(Gs, 'lazy_candidate') and (TT4e8Refact.Int(Gs, 'readers_elsewhere') >= 1), 'GShared');
  var Light: TC4Res:= R.RunJson(Base + ['--unit', 'LiLight', '--plan']);
  Chk(pRec, IsFalse(Sec(Light.J), 'heavy'), 'LiLight heavy');
  for var I: Integer:= 0 to High(D8_UNITS) do
  begin
    var Rf: TC4Res:= R.RunJson(Base + ['--unit', D8_UNITS[I], '--plan']);
    var Sc: TJSONValue:= Sec(Rf.J);
    Chk(pRec, (TT4e8Refact.Str(Sc, 'refusal.kind') = D8_KINDS[I]) and (TT4e8Refact.Str(Sc, 'refusal.reason') <> '') and (Rf.Code = 0),
      TT4e8Refact.Str(Sc, 'refusal.kind') + '; exit ' + Rf.Code.ToString);
  end;
  var All: TC4Res:= R.RunJson(Base + ['--all', '--plan']);
  Chk(pRec, (TT4e8Refact.ArrLen(All.J, 'sections') = 1) and (TT4e8Refact.Str(Sec(All.J), 'unit') = 'LiHeavy'), 'sections: ' + TT4e8Refact.ArrLen(All.J, 'sections').ToString);
  var Named: TC4Res:= R.RunJson(Base + ['--unit', 'LiHeavy', '--plan', '--name', 'BootHeavy']);
  Chk(pRec, Rx(TT4e8Refact.Str(Sec(Named.J), 'text'), 'procedure BootHeavy;'), 'text');
  var Cross: TC4Res:= R.RunJson(Base + ['--unit', 'LiCrossReader', '--plan']);
  Chk(pRec, IsNull(S, 'refusal') and IsNull(Sec(Cross.J), 'refusal'), 'refusals without --defer');
  var F1: TC4Res:= R.RunJson(Base + ['--unit', 'LiHeavy', '--plan', '--defer']);
  Chk(pRec, (F1.Code = 0) and (TT4e8Refact.Str(Sec(F1.J), 'refusal.kind') = 'global-read-elsewhere') and
    Rx(TT4e8Refact.Str(Sec(F1.J), 'refusal.reason'), 'GShared'), TT4e8Refact.Str(Sec(F1.J), 'refusal.kind') + ': ' + TT4e8Refact.Str(Sec(F1.J), 'refusal.reason'));
  var F2: TC4Res:= R.RunJson(Base + ['--unit', 'LiCrossReader', '--plan', '--defer']);
  Chk(pRec, TT4e8Refact.Str(Sec(F2.J), 'refusal.kind') = 'no-lazy-global', TT4e8Refact.Str(Sec(F2.J), 'refusal.kind'));
  var F3: TC4Res:= R.RunJson(Base + ['--all', '--plan', '--defer']);
  Chk(pRec, F3.Code = EXIT_USAGE, 'exit ' + F3.Code.ToString);
  Chk(pRec, TT4e8Refact.TreeHash(A.Dir) = Before, 'the plans changed the tree');
  // ---- surface
  var S1: TC4Res:= Fx.Run(['lazy-init', '--db', A.Db, '--library-db', 'none']);
  Chk(pRec, S1.Code = EXIT_USAGE, 'exit ' + S1.Code.ToString);
  var S2: TC4Res:= R.RunJson(Base + ['--unit', 'LiHeavy', '--all', '--plan']);
  Chk(pRec, S2.Code = EXIT_USAGE, 'exit ' + S2.Code.ToString);
  var S3: TC4Res:= R.RunJson(Base + ['--all', '--apply']);
  Chk(pRec, S3.Code = EXIT_USAGE, 'exit ' + S3.Code.ToString);
  var S4: TC4Res:= Fx.Run(['lazy-init', '--db', A.Db, '--library-db', 'none', '--unit', 'LiHeavy', '--apply']);
  Chk(pRec, S4.Code = EXIT_USAGE, 'exit ' + S4.Code.ToString);
  var S5: TC4Res:= R.RunJson(Base + ['--unit', 'LiHeavy', '--apply', '--no-compile']);
  Chk(pRec, S5.Code = EXIT_USAGE, 'exit ' + S5.Code.ToString);
  var S6: TC4Res:= R.RunJson(Base + ['--unit', 'LiNoSuchUnit', '--plan']);
  Chk(pRec, S6.Code = EXIT_USAGE, 'exit ' + S6.Code.ToString);
  var S7: TC4Res:= R.RunJson(Base + ['--unit', 'LiNone', '--apply']);
  Chk(pRec, S7.Code = EXIT_REFUSED, 'exit ' + S7.Code.ToString);
  Chk(pRec, TT4e8Refact.TreeHash(A.Dir) = Before, 'a refused command changed the tree');
end;

procedure ApplyHalf(pRec: TC4Rec; R: TT4e8Refact);
begin
  var B: TT4e8Proj:= R.NewProject('apply');
  var Heavy: string:= TPath.Combine(B.Dir, 'LiHeavy.pas');
  var Prog: string:= TPath.Combine(B.Dir, 'Win64\Debug\LiProj.exe');
  var Base: TArray<string>:= ['lazy-init', '--db', B.Db, '--project', B.Proj, '--library-db', 'none', '--format', 'json'];
  var Orig: string:= TFile.ReadAllText(Heavy, TEncoding.ASCII);
  var Built: Boolean:= R.Build(B.Proj, 'apply');
  Chk(pRec, Built, 'msbuild of the untouched program');
  var X: Integer;
  var Out1: TArray<string>:= (if Built then ProgLines(Prog, [], X) else Default(TArray<string>));
  var Joined1: string:= string.Join(#10, Out1);
  var MainN: Integer:= 0;
  for var L: string in Out1 do
    if L.StartsWith('main', True) then
      Inc(MainN);
  Chk(pRec, (IndexOfLine(Out1, 'LiHeavy init 1') >= 0) and (IndexOfLine(Out1, 'LiHeavy final') >= 0) and (MainN = 1), Joined1.Replace(#10, ' | '));  // dl:ok duplicate-code@ac80 -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
  var Ap: TC4Res:= R.RunJson(Base + ['--unit', 'LiHeavy', '--build-in-project', '--apply'], True);
  Chk(pRec, (Ap.Code = 0) and TT4e8Refact.IsTrue(Ap.J, 'applied'), 'exit ' + Ap.Code.ToString + '; ' + TT4e8Refact.Str(Ap.J, 'gate.refusal') + ' ' +
    TT4e8Refact.Str(Ap.J, 'gate.detail'));
  var T: string:= TFile.ReadAllText(Heavy, TEncoding.ASCII);
  var BodyStart: Integer:= Orig.IndexOf('  // the order of these lines');
  var FinM: TMatch:= TRegEx.Match(Orig, '^finalization', [roMultiLine, roIgnoreCase]);
  var BodyEnd: Integer:= FinM.Index - 1; // TMatch.Index is 1-based
  var Body: string:= TrimRight(Orig.Substring(BodyStart, BodyEnd - BodyStart));
  Chk(pRec, T.Contains(Body + #13#10'end;'), 'body');
  Chk(pRec, Rx(T, '(?s)initialization\r\n  EnsureLiHeavyInitialized;\r\n\r\nfinalization'), 'initialization section');
  var InitM: TMatch:= TRegEx.Match(Orig, '^initialization', [roMultiLine, roIgnoreCase]);
  Chk(pRec, T.StartsWith(Orig.Substring(0, InitM.Index - 1)), 'code above the section');
  Chk(pRec, T.EndsWith(Orig.Substring(BodyEnd)), 'finalization');
  Chk(pRec, TFile.Exists(Heavy + '.BCK1') and TFile.Exists(TPath.Combine(B.Dir, 'recovery.txt')), 'backup / recovery.txt');
  Chk(pRec, TT4e8Refact.BareLf(Heavy) = 0, TT4e8Refact.BareLf(Heavy).ToString + ' bare LF');
  var Out2: TArray<string>:= (if Built then ProgLines(Prog, [], X) else Default(TArray<string>));
  Chk(pRec, string.Join(#10, Out2) = Joined1, string.Join(' | ', Out2));
  var Swapped: TArray<string>:= Copy(Out2);
  if Length(Swapped) > 1 then
  begin
    var Tmp: string:= Swapped[0];
    Swapped[0]:= Swapped[1];
    Swapped[1]:= Tmp;
  end;
  Chk(pRec, Joined1 <> string.Join(#10, Swapped), 'a swap went unnoticed');
  R.Reindex(B);
  var Fp: TC4Res:= R.RunJson(Base + ['--unit', 'LiHeavy', '--plan']);
  Chk(pRec, TT4e8Refact.Str(Sec(Fp.J), 'refusal.kind') = 'name-taken', TT4e8Refact.Str(Sec(Fp.J), 'refusal.kind'));
  var Ap2: TC4Res:= R.RunJson(Base + ['--unit', 'LiLight', '--build-in-project', '--apply'], True);
  Chk(pRec, (Ap2.Code = 0) and TT4e8Refact.IsTrue(Ap2.J, 'applied'), TT4e8Refact.Str(Ap2.J, 'gate.refusal') + ' ' + TT4e8Refact.Str(Ap2.J, 'gate.detail'));
  Chk(pRec, string.Join(#10, ProgLines(Prog, [], X)) = Joined1, 'program output after the second apply');  // dl:ok duplicate-code@1981 -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
  // ---- the second gate
  var G: TT4e8Proj:= R.NewProject('rollback');
  var GBefore: string:= TT4e8Refact.TreeHash(G.Dir);
  SetEnvironmentVariable(GATE_ENV, '1');
  var Rb: TC4Res;
  try
    Rb:= R.RunJson(['lazy-init', '--db', G.Db, '--project', G.Proj, '--library-db', 'none', '--format', 'json', '--unit', 'LiHeavy', '--apply'], True);
  finally
    SetEnvironmentVariable(GATE_ENV, nil);
  end;
  Chk(pRec, (Rb.Code = EXIT_REFUSED) and (TT4e8Refact.Str(Rb.J, 'gate.refusal') = 'compile-error') and TT4e8Refact.IsTrue(Rb.J, 'gate.rolled_back'),
    'exit ' + Rb.Code.ToString + '; ' + TT4e8Refact.Str(Rb.J, 'gate.refusal'));
  Chk(pRec, TT4e8Refact.TreeHash(G.Dir) = GBefore, 'the rollback left a change');
  // ---- the scratch gate
  var H: TT4e8Proj:= R.NewProject('unusable');
  var Cross: string:= TPath.Combine(H.Dir, 'LiCrossReader.pas');
  TFile.WriteAllText(Cross, TFile.ReadAllText(Cross, TEncoding.ASCII).Replace('function CrossValue: Integer;'#13#10#13#10'implementation',
    'nonsense here;'#13#10#13#10'implementation'), TEncoding.ASCII);  // dl:ok duplicate-code@785a -- REVIEWED 2026-12-08 DTEST4E-LINT: DUnitX test twin: near-identical Setup/assert blocks mirror the runner scenario by scenario; a shared helper would hide which scenario a failure belongs to
  var HBefore: string:= TT4e8Refact.TreeHash(H.Dir);
  var Hr: TC4Res:= R.RunJson(['lazy-init', '--db', H.Db, '--project', H.Proj, '--library-db', 'none', '--format', 'json', '--unit', 'LiHeavy', '--apply'], True);
  Chk(pRec, (Hr.Code = EXIT_REFUSED) and (TT4e8Refact.Str(Hr.J, 'gate.refusal') = 'scratch-unusable'),
    'exit ' + Hr.Code.ToString + '; ' + TT4e8Refact.Str(Hr.J, 'gate.refusal'));
  Chk(pRec, (TT4e8Refact.TreeHash(H.Dir) = HBefore) and not TDirectory.Exists(TPath.Combine(H.Dir, 'Win64')), 'tree changed or built');
end;

procedure DeferHalf(pRec: TC4Rec; R: TT4e8Refact; Fx: TT4e8Fx);  // dl:ok param-name-prefix@d13a -- REVIEWED 2026-12-08 DTEST4E-LINT: test callback signature fixed by the DUnitX / RTL declaration
begin
  var L: string:= Fx.P('defer');
  TDirectory.Copy(TDLPaths.Repo(FIXTURE_DEFER), L);
  var D: TT4e8Proj;
  D.Dir:= L;
  D.Db:= TPath.Combine(L, 'p.sqlite');
  D.Proj:= TPath.Combine(L, 'LdProj.dproj');
  var Prog: string:= TPath.Combine(L, 'Win64\Debug\LdProj.exe');
  Fx.IndexProj(D.Proj, D.Db, ['--library-db', 'none']);
  var Base: TArray<string>:= ['lazy-init', '--db', D.Db, '--project', D.Proj, '--library-db', 'none', '--format', 'json'];
  var Src: string:= TPath.Combine(L, 'LdHeavy.pas');
  var DOrig: string:= TFile.ReadAllText(Src, TEncoding.ASCII);
  var Built: Boolean:= R.Build(D.Proj, 'defer');
  Chk(pRec, Built, 'msbuild of the untouched program');
  var X: Integer;
  var O0: TArray<string>:= (if Built then ProgLines(Prog, [], X) else Default(TArray<string>));
  var IMain0: Integer:= IndexOfLine(O0, 'main start 7');
  var IInit0: Integer:= IndexOfLine(O0, 'LdHeavy init 1');
  Chk(pRec, (IInit0 >= 0) and (IMain0 > IInit0), string.Join(' | ', O0));
  var Pd: TC4Res:= R.RunJson(Base + ['--unit', 'LdHeavy', '--plan', '--defer']);
  var Names: TArray<string>:= [];
  var Eps: TJSONArray:= TT4e8Refact.Arr(Sec(Pd.J), 'entry_points');
  if Eps <> nil then
    for var E: TJSONValue in Eps do
      Names:= Names + [E.GetValue<string>('name', '')];
  TArray.Sort<string>(Names);
  Chk(pRec, string.Join(',', Names) = 'DeferAdd,DeferCount', string.Join(',', Names) + ' ' + TT4e8Refact.Str(Sec(Pd.J), 'refusal.kind'));
  Chk(pRec, TFile.ReadAllText(Src, TEncoding.ASCII) = DOrig, 'the plan changed the unit');
  var Ap: TC4Res:= R.RunJson(Base + ['--unit', 'LdHeavy', '--build-in-project', '--apply', '--defer'], True);
  Chk(pRec, (Ap.Code = 0) and TT4e8Refact.IsTrue(Ap.J, 'applied'), 'exit ' + Ap.Code.ToString + '; ' + TT4e8Refact.Str(Ap.J, 'gate.refusal') + ' ' +
    TT4e8Refact.Str(Ap.J, 'gate.detail') + ' ' + TT4e8Refact.Str(Sec(Ap.J), 'refusal.kind'));
  var Dt: string:= TFile.ReadAllText(Src, TEncoding.ASCII);
  Chk(pRec, Rx(Dt, '(?s)implementation\r\n\r\nuses\r\n  System\.Classes, System\.SysUtils, System\.IOUtils;\r\n\r\nprocedure EnsureLdHeavyInitialized; forward;\r\n'), 'forward declaration');
  Chk(pRec, Rx(Dt, '(?s)function DeferCount: Integer;\r\nbegin\r\n  EnsureLdHeavyInitialized;\r\n  Result:=') and
    Rx(Dt, '(?s)procedure DeferAdd\(const pText: string\);\r\nbegin\r\n  EnsureLdHeavyInitialized;\r\n  GItems\.Add'), 'entry points');
  Chk(pRec, Rx(Dt, '(?s)function DeferPlain: Integer;\r\nbegin\r\n  Result:= 7;'), 'DeferPlain');
  Chk(pRec, not Rx(Dt, '(?s)initialization\r\n  EnsureLdHeavyInitialized;') and
    Rx(Dt, '(?s)finalization\r\n  if GEnsureLdHeavyInitializedDone then\r\n  begin\r\n  Writeln\(''LdHeavy final '', GItems\.Count\);\r\n  GItems\.Free;\r\n  end;\r\nend\.'),
    'initialization / finalization');
  Chk(pRec, (TT4e8Refact.BareLf(Src) = 0) and TFile.Exists(Src + '.BCK1'), 'CRLF / backup');
  var O1: TArray<string>:= (if Built then ProgLines(Prog, [], X) else Default(TArray<string>));
  var IMain1: Integer:= IndexOfLine(O1, 'main start 7');
  var IInit1: Integer:= IndexOfLine(O1, 'LdHeavy init 1');
  Chk(pRec, (IMain1 = 0) and (IInit1 > IMain1), string.Join(' | ', O1));
  var InitN: Integer:= 0;
  for var Ln: string in O1 do
    if Ln.StartsWith('LdHeavy init', True) then
      Inc(InitN);
  Chk(pRec, (InitN = 1) and (IndexOfLine(O1, 'first 101') >= 0) and (IndexOfLine(O1, 'second 101') >= 0), string.Join(' | ', O1));
  var S0: TArray<string>:= Copy(O0);
  var S1: TArray<string>:= Copy(O1);
  TArray.Sort<string>(S0);
  TArray.Sort<string>(S1);
  Chk(pRec, string.Join(#10, S0) = string.Join(#10, S1), string.Join(' | ', O1));
  var X2: Integer;
  var O2: TArray<string>:= ProgLines(Prog, ['none'], X2);
  Chk(pRec, (string.Join('|', O2) = 'main start 7|main end') and (X2 = 0), 'exit ' + X2.ToString + '; ' + string.Join(' | ', O2));
  R.Reindex(D);
  var Fpd: TC4Res:= R.RunJson(Base + ['--unit', 'LdHeavy', '--plan', '--defer']);
  Chk(pRec, TT4e8Refact.Str(Sec(Fpd.J), 'refusal.kind') = 'empty-section', TT4e8Refact.Str(Sec(Fpd.J), 'refusal.kind'));
end;

procedure RunAll(pRec: TC4Rec);
begin
  var Fx: TT4e8Fx:= TT4e8Fx.Create('t4e8lazy');
  try
    var R: TT4e8Refact:= TT4e8Refact.Create(Fx, FIXTURE, 'LiProj.dproj');
    try
      PlanHalf(pRec, R, Fx, R.NewProject('plan'));
      if not TT4eDcc.Available then
      begin
        for var I: Integer:= FIRST_APPLY_ID to High(IDS_ALL) do
          pRec.Add(IDS_ALL[I], True, SKIP_TEXT);
        Exit;
      end;
      ApplyHalf(pRec, R);
      DeferHalf(pRec, R, Fx);
    finally
      R.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e8RefactLazyInitTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  try
    RunAll(FRec);
  except
    on E: Exception do
      TT4e8.NotReached(FRec, Ids, FRec.Count, E.ClassName + ': ' + E.Message);
  end;
end;

procedure TDLT4e8RefactLazyInitTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e8RefactLazyInitTest.TT4e8RefactLazyInitCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e8RefactLazyInitCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e8RefactLazyInitTest);

end.
