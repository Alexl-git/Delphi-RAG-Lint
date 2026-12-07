unit DLT.T4bs5.Fps;

/// <summary>Twin of run_v152_FPS.ps1 (1.52 FPS, three FP/FN fixes with control twins): exception-escapes-thread stays quiet on an inline `var T := TTask.Run(..)` that is later Waited / WaitForAll'd (un-waited twins fire); duplicate-code does not anchor a clone on the closing `end;` of another statement (it is reported on its first statement; a clone starting on a header keeps its anchor); blocking-call-in-main-thread keeps the spelling verdict for a class whose library base TFrame is a homonym (unique-base twins and the index-less run behave as before).</summary>
/// <remarks>Same 11 checks as the runner. Lint fixtures are read from tests\lint in place; the scratch library + project index of arm 3 are built under the scratch folder from tests\autotest\fixtures\v152-FPS. The engine is SPAWNED (DLT.T3s1.Common). Category t4bs5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_FPS.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs5')]
  TDLT4bs5FpsTest = class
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
    procedure T1FpsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4bs4.Common;

/// <summary>Start lines of every finding of one lint run (--json).</summary>
/// <param name="pFx">The scratch folder.</param>
/// <param name="pArgs">The lint arguments (without --json).</param>
/// <returns>The lines.</returns>
function Lines(pFx: TC4Fx; const pArgs: array of string): TArray<Integer>;
begin
  Result:= nil;
  for var F: TTwinFind in TT3.Finds(pFx, pArgs) do
    Result:= Result + [F.Line];
end;

procedure TDLT4bs5FpsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs5fps');
  try
    var Lint: string:= TT4s.Repo('tests\lint\');
    var Fix: string:= TT4s.Repo('tests\autotest\fixtures\v152-FPS\');
    var G1: TArray<Integer>:= Lines(Fx, ['lint', Lint + 'exception-escapes-thread-inline-var.pas', '--rule', 'exception-escapes-thread']);
    FRec.Add('T1 inline var T := TTask.Run; T.Wait is quiet', not TT3.Has(G1, 20), TT3.Show(G1));  // dl:ok magic-literal@0039 -- REVIEWED 2026-12-06 DTEST4B: expected fixture line / count / literal copied from the runner check
    FRec.Add('T2 inline typed var passed to TTask.WaitForAll is quiet', not TT3.Has(G1, 30), TT3.Show(G1));  // dl:ok magic-literal@59e2 -- REVIEWED 2026-12-06 DTEST4B: expected fixture line / count / literal copied from the runner check
    FRec.Add('T3 control: un-waited inline var fires', TT3.Has(G1, 40), TT3.Show(G1));  // dl:ok large-magic-number@9159, magic-literal@9159 -- REVIEWED 2026-12-06 DTEST4B: expected fixture line / count / literal copied from the runner check
    FRec.Add('T4 control: un-waited inline typed var fires', TT3.Has(G1, 50), TT3.Show(G1));  // dl:ok magic-literal@4b03 -- REVIEWED 2026-12-06 DTEST4B: expected fixture line / count / literal copied from the runner check
    var G2: TArray<Integer>:= Lines(Fx, ['lint', Lint + 'duplicate-code-end-anchor.pas', '--rule', 'duplicate-code', '--config', Lint + 'duplicate-code-end-anchor.config.json']);
    FRec.Add('D1 not anchored on the closing end; (35)', not TT3.Has(G2, 35), TT3.Show(G2));  // dl:ok large-magic-number@f6fc, magic-literal@f6fc -- REVIEWED 2026-12-06 DTEST4B: expected fixture line / count / literal copied from the runner check
    FRec.Add('D2 control: the clone is still reported, on its first statement (36)', TT3.Has(G2, 36), TT3.Show(G2));  // dl:ok large-magic-number@0273, magic-literal@0273 -- REVIEWED 2026-12-06 DTEST4B: expected fixture line / count / literal copied from the runner check
    var G0: TArray<Integer>:= Lines(Fx, ['lint', Lint + 'duplicate-code.pas', '--rule', 'duplicate-code', '--config', Lint + 'duplicate-code.config.json']);
    FRec.Add('D3 control: a clone that starts on a header keeps its anchor (20)', TT3.Has(G0, 20), 'lines=' + TT3.Show(G0));  // dl:ok magic-literal@0875 -- REVIEWED 2026-12-06 DTEST4B: expected fixture line / count / literal copied from the runner check
    var Lib: string:= Fx.P('fps-lib.sqlite');
    var Prj: string:= Fx.P('fps-proj.sqlite');
    TT3.Go(Fx, ['index', Fix + 'lib', '--db', Lib]);
    TT3.Go(Fx, ['index', Fix + 'proj', '--db', Prj, '--library-db', Lib]);
    var F3: string:= Fix + 'proj\uFpsFrames.pas';
    var G3: TArray<Integer>:= Lines(Fx, ['lint', F3, '--db', Prj, '--library-db', Lib, '--rule', 'blocking-call-in-main-thread']);
    FRec.Add('R1 class(TFrame) with a homonym TFrame is not proven a non-frame: fires (39)', TT3.Has(G3, 39), TT3.Show(G3));  // dl:ok large-magic-number@888f, magic-literal@888f -- REVIEWED 2026-12-06 DTEST4B: expected fixture line / count / literal copied from the runner check
    FRec.Add('R2 control: unique base that descends TCustomFrame fires (44)', TT3.Has(G3, 44), TT3.Show(G3));  // dl:ok large-magic-number@c119, magic-literal@c119 -- REVIEWED 2026-12-06 DTEST4B: expected fixture line / count / literal copied from the runner check
    FRec.Add('R3 control: unique base proven not a form/frame stays quiet (49)', not TT3.Has(G3, 49), TT3.Show(G3));  // dl:ok large-magic-number@4009, magic-literal@4009 -- REVIEWED 2026-12-06 DTEST4B: expected fixture line / count / literal copied from the runner check
    var G3n: TArray<Integer>:= Lines(Fx, ['lint', F3, '--rule', 'blocking-call-in-main-thread']);
    FRec.Add('R4 control: without an index the spelling decides (all three fire)', Length(G3n) = 3, 'n=' + IntToStr(Length(G3n)));  // dl:ok magic-literal@2b29 -- REVIEWED 2026-12-06 DTEST4B: expected fixture line / count / literal copied from the runner check
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs5FpsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs5FpsTest.T1FpsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1FpsCheck', ['T1 inline var T := TTask.Run; T.Wait is quiet', 'T2 inline typed var passed to TTask.WaitForAll is quiet',
    'T3 control: un-waited inline var fires', 'T4 control: un-waited inline typed var fires', 'D1 not anchored on the closing end; (35)',
    'D2 control: the clone is still reported, on its first statement (36)', 'D3 control: a clone that starts on a header keeps its anchor (20)',
    'R1 class(TFrame) with a homonym TFrame is not proven a non-frame: fires (39)', 'R2 control: unique base that descends TCustomFrame fires (44)',
    'R3 control: unique base proven not a form/frame stays quiet (49)', 'R4 control: without an index the spelling decides (all three fire)']);
  TDUnitX.RegisterTestFixture(TDLT4bs5FpsTest);

end.
