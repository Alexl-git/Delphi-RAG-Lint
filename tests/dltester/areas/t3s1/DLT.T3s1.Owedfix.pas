unit DLT.T3s1.Owedfix;

/// <summary>Twin (PARTIAL) of run_v162_OWEDFIX.ps1 (OWED-FIX 1.62, PLAN-162 row 7): R unwith refuses a `with` inside a generated region ({$REGION 'DB-RAD n'} / 'DLFR n', also a DB-RAD region inside the with's body; positive controls: a region of another name and a plain with stay candidates; the `lint --fix --fix-rule with-statement` route refuses it too); N find-unit / safe-delete --apply write through the compile gate BY DEFAULT: no project anywhere -> REFUSED (no-project), exit 2, file unchanged; --no-compile-gate writes unbuilt (control).</summary>
/// <remarks>13 of the runner's checks (R1-R6, N1 x3, N2, N3 x2, N4 -> 13 tests): exactly what the runner does with -NoCompiler. NOT twinned: G (compile-gated writes, needs dcc via rsvars.bat), P (stand-down: `shutdown --db` reaches a parked after-build through an rsvars stub), M (MCP rename_symbol through `serve` and the platform library DB): compiler, serve and library-db skip rules. Fixtures: the runner's here-strings kept verbatim as tests\dltester\areas\t3s1\fixtures\owedfix_1.txt (OwLib.pas) and owedfix_2.txt (OwNeed.pas). The engine is SPAWNED; stdout and stderr merged with CRLF folded to LF as the runner's 2&gt;&amp;1 join. Category t3s1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v162_OWEDFIX.ps1 twin (R and N parts).</summary>
  [TestFixture]
  [Category('t3s1')]
  TDLT3s1OwedfixTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per twinned Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1OwedfixCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.JSON,
  DLT.Process,
  DLT.T3s1.Common;

/// <summary>One scratch fixture of the runner's New-Fx -NoProject: OwLib.pas + OwNeed.pas indexed with --library-db none; returns the DB.</summary>
function NewFx(pFx: TC4Fx; const pTag: string): string;
begin
  TT3.PutFix(pFx, 'owedfix_1.txt', pTag + '\OwLib.pas');
  TT3.PutFix(pFx, 'owedfix_2.txt', pTag + '\OwNeed.pas');
  Result:= pFx.P(pTag + '\p.sqlite');
  var R: TDLProcResult:= TT3.Go(pFx, ['index', pFx.P(pTag), '--db', Result, '--library-db', 'none']);
  if R.ExitCode <> 0 then
    raise EInvalidOpException.Create('index ' + pTag + ' exit ' + IntToStr(R.ExitCode));
end;

/// <summary>The runner's LineOf: the line AFTER the one holding the tag (the with sits under its tag comment).</summary>
function LineAfterTag(const pPath, pTag: string): Integer;
begin
  var Ls: TArray<string>:= TFile.ReadAllLines(pPath);
  Result:= -1;
  for var I: Integer:= 0 to High(Ls) do
    if Ls[I].Contains(pTag) then
      Exit(I + 2);
end;

/// <summary>The site of an unwith plan on a line (nil when none).</summary>
function SiteAt(pJ: TJSONValue; pLine: Integer): TJSONValue;
begin
  Result:= nil;
  var A: TJSONValue:= (if pJ = nil then nil else pJ.FindValue('sites'));
  if A is TJSONArray then
    for var S: TJSONValue in TJSONArray(A) do
      if C4Int(S, 'line') = pLine then
        Exit(S);
end;

/// <summary>Merged stdout + stderr with CRLF folded to LF.</summary>
function Merged(const pRes: TDLProcResult): string;
begin
  Result:= pRes.Both.Replace(#13#10, #10);
end;

procedure TDLT3s1OwedfixTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s1owedfix');
  var J: TJSONValue:= nil;
  try
    // ---- R: generated regions
    var RDb: string:= NewFx(Fx, 'r');
    var RLib: string:= Fx.P('r\OwLib.pas');
    var Plan: TDLProcResult:= TT3.Go(Fx, ['unwith', '--db', RDb, '--plan', '--json', '--in', RLib, '--library-db', 'none']);
    var Last: string:= '';
    for var L: string in Merged(Plan).Split([#10]) do
      if L.StartsWith('{') then
        Last:= L;
    J:= TJSONObject.ParseJSONValue(Last);
    var S: TJSONValue:= SiteAt(J, LineAfterTag(RLib, 'OW-GEN'));
    FRec.Add('R1 with inside DB-RAD: refused generated-region', (S <> nil) and (C4Str(S, 'refusal') = 'generated-region'), 'refusal=' + C4Str(S, 'refusal') + ' ' + C4Str(S, 'detail'));
    S:= SiteAt(J, LineAfterTag(RLib, 'OW-DLFR'));
    FRec.Add('R2 with inside DLFR: refused generated-region', (S <> nil) and (C4Str(S, 'refusal') = 'generated-region'), 'refusal=' + C4Str(S, 'refusal'));
    S:= SiteAt(J, LineAfterTag(RLib, 'OW-BODY'));
    FRec.Add('R3 DB-RAD region inside the with body: refused generated-region', (S <> nil) and (C4Str(S, 'refusal') = 'generated-region'), 'refusal=' + C4Str(S, 'refusal'));
    S:= SiteAt(J, LineAfterTag(RLib, 'OW-NOTES'));
    FRec.Add('R4 control: with in a region of another name stays a candidate', (S <> nil) and (S.FindValue('refusal') <> nil) and (C4Str(S, 'refusal') = ''), 'refusal=' + C4Str(S, 'refusal') + ' ' + C4Str(S, 'detail'));
    S:= SiteAt(J, LineAfterTag(RLib, 'OW-LIVE'));
    FRec.Add('R5 control: a plain with stays a candidate', (S <> nil) and (S.FindValue('refusal') <> nil) and (C4Str(S, 'refusal') = ''), 'refusal=' + C4Str(S, 'refusal') + ' ' + C4Str(S, 'detail'));
    var Lf: string:= Merged(TT3.Go(Fx, ['lint', '--file', RLib, '--db', RDb, '--library-db', 'none', '--fix', '--fix-rule', 'with-statement', '--fix-line', IntToStr(LineAfterTag(RLib, 'OW-GEN'))]));
    FRec.Add('R6 lint --fix --fix-rule with-statement (the unwith route) refuses it too', C4Rx(Lf, 'refused generated-region'), Lf);

    // ---- N: no project -> refused; --no-compile-gate writes
    var NDb: string:= NewFx(Fx, 'n');
    var Need: string:= Fx.P('n\OwNeed.pas');
    var Lib: string:= Fx.P('n\OwLib.pas');
    var Before: string:= TFile.ReadAllText(Need);
    var R: TDLProcResult:= TT3.Go(Fx, ['find-unit', '--name', 'TWidget', '--in', Need, '--db', NDb, '--apply']);
    FRec.Add('N1 find-unit --apply, no project: exit 2', R.ExitCode = 2, 'exit ' + IntToStr(R.ExitCode) + ': ' + Merged(R));
    FRec.Add('N1 ... says REFUSED (no-project)', C4Rx(Merged(R), 'REFUSED \(no-project\)'));
    FRec.Add('N1 ... file unchanged', TFile.ReadAllText(Need) = Before);
    R:= TT3.Go(Fx, ['find-unit', '--name', 'TWidget', '--in', Need, '--db', NDb, '--apply', '--no-compile-gate', '--no-backup']);
    FRec.Add('N2 control: --no-compile-gate writes the uses clause', (R.ExitCode = 0) and C4Rx(TFile.ReadAllText(Need), 'uses\s+OwLib;'), 'exit ' + IntToStr(R.ExitCode) + ': ' + Merged(R));
    Before:= TFile.ReadAllText(Lib);
    R:= TT3.Go(Fx, ['safe-delete', '--name', 'OwLib.DeadProc', '--db', NDb, '--apply']);
    FRec.Add('N3 safe-delete --apply, no project: exit 2, REFUSED (no-project)', (R.ExitCode = 2) and C4Rx(Merged(R), 'REFUSED \(no-project\)'), 'exit ' + IntToStr(R.ExitCode) + ': ' + Merged(R));
    FRec.Add('N3 ... file unchanged', TFile.ReadAllText(Lib) = Before);
    R:= TT3.Go(Fx, ['safe-delete', '--name', 'OwLib.DeadProc', '--db', NDb, '--apply', '--no-compile-gate', '--no-backup']);
    FRec.Add('N4 control: --no-compile-gate deletes', (R.ExitCode = 0) and not C4Rx(TFile.ReadAllText(Lib), 'Writeln\(''dead''\)'), 'exit ' + IntToStr(R.ExitCode) + ': ' + Merged(R));
  finally
    J.Free;
    Fx.Free;
  end;
end;

procedure TDLT3s1OwedfixTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s1OwedfixTest.T1OwedfixCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1OwedfixCheck', ['R1 with inside DB-RAD: refused generated-region', 'R2 with inside DLFR: refused generated-region', 'R3 DB-RAD region inside the with body: refused generated-region',
    'R4 control: with in a region of another name stays a candidate', 'R5 control: a plain with stays a candidate', 'R6 lint --fix --fix-rule with-statement (the unwith route) refuses it too',
    'N1 find-unit --apply, no project: exit 2', 'N1 ... says REFUSED (no-project)', 'N1 ... file unchanged', 'N2 control: --no-compile-gate writes the uses clause',
    'N3 safe-delete --apply, no project: exit 2, REFUSED (no-project)', 'N3 ... file unchanged', 'N4 control: --no-compile-gate deletes']);
  TDUnitX.RegisterTestFixture(TDLT3s1OwedfixTest);

end.
