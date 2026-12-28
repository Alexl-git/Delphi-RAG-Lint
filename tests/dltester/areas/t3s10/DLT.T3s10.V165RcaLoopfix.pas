unit DLT.T3s10.V165RcaLoopfix;

/// <summary>Twin of run_v165_RCA_loopfix.ps1 (1.65 lane RC-A): the loop-var-too-narrow autofix on tests\fixtures\v165\rca\LoopFix.pas. Fixable (b: Byte, two loops) -> the declaration becomes Integer in ONE edit; SharedDecl (i, j: Byte) and the routines that pass the counter on (w, nx, ml) are declined, their text unchanged. After --apply the rule reports the declined loops only and a second --fix applies nothing.</summary>
/// <remarks>10 runner checks -> 10 tests, 1:1 (ids = the runner's Check names). Every engine call is a SPAWNED engine (DLT.T3s1.Common TT3 / DLT.T3s10.Common TT10), the fixture file is copied into a scratch folder (the engine rewrites it with --apply). Category t3s10.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v165_RCA_loopfix.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s10')]
  TDLT3s10V165RcaLoopfixTest = class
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
    procedure T1LoopfixCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.T3s1.Common,
  DLT.T3s10.Common;

const
  FIXTURE_REL = 'tests\fixtures\v165\rca\LoopFix.pas';
  RULE_ID = 'loop-var-too-narrow';
  FIRES_BEFORE = 6;
  FIRES_AFTER = 4;
  ID_BEFORE = 'rule fires on all five routines before the fix (6 loops)';
  ID_DRY_ONE = 'dry run proposes exactly one edit';
  ID_DRY_RISKY = 'dry run flags the fix risky';
  ID_B = 'b is now Integer';
  ID_IJ = 'i, j: Byte untouched (shared declaration declined)';
  ID_W = 'w: Word untouched (passed to a call declined)';
  ID_NX = 'nx: Byte untouched (passed as an argument beside a nested call)';
  ID_ML = 'ml: Byte untouched (passed as an argument on a continuation line)';
  ID_AFTER = 'only the declined loops still report (4)';
  ID_AGAIN = 'second --fix applies nothing';

function RuleCount(pFx: TC4Fx; const pFile: string): Integer;
begin
  Result:= Length(TT3.LinesOf(TT3.Finds(pFx, ['lint', pFile]), RULE_ID));
end;

procedure TDLT3s10V165RcaLoopfixTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s10loopfix');
  try
    var F: string:= Fx.P('LoopFix.pas');
    TFile.Copy(TDLPaths.Repo(FIXTURE_REL), F);
    var N: Integer:= RuleCount(Fx, F);
    FRec.Add(ID_BEFORE, N = FIRES_BEFORE, 'got ' + IntToStr(N));
    var Dry: TOrmRun:= TT10.Run(Fx, ['lint', F, '--fix', '--fix-rule', RULE_ID]);
    FRec.Add(ID_DRY_ONE, TT10.CountLines(Dry.Out, '^\s+replace L') = 1, Dry.Out);
    FRec.Add(ID_DRY_RISKY, C4Rx(Dry.Out, 'risky'), Dry.Out);
    TT10.Run(Fx, ['lint', F, '--fix', '--fix-rule', RULE_ID, '--apply', '--no-compile-gate']);
    var T: string:= TT10.ReadText(F);
    FRec.Add(ID_B, C4Rx(T, '(?m)^\s*b: Integer;'));
    FRec.Add(ID_IJ, C4Rx(T, 'i, j: Byte;'));
    FRec.Add(ID_W, C4Rx(T, 'w: Word;'));
    FRec.Add(ID_NX, C4Rx(T, 'nx: Byte;'));
    FRec.Add(ID_ML, C4Rx(T, 'ml: Byte;'));
    N:= RuleCount(Fx, F);
    FRec.Add(ID_AFTER, N = FIRES_AFTER, 'got ' + IntToStr(N));
    var Again: TOrmRun:= TT10.Run(Fx, ['lint', F, '--fix', '--fix-rule', RULE_ID, '--apply', '--no-compile-gate']);
    FRec.Add(ID_AGAIN, not C4Rx(Again.Out, 'applied [1-9]'), Again.Out);
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s10V165RcaLoopfixTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s10V165RcaLoopfixTest.T1LoopfixCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1LoopfixCheck', [ID_BEFORE, ID_DRY_ONE, ID_DRY_RISKY, ID_B, ID_IJ, ID_W, ID_NX, ID_ML, ID_AFTER, ID_AGAIN]);
  TDUnitX.RegisterTestFixture(TDLT3s10V165RcaLoopfixTest);

end.
