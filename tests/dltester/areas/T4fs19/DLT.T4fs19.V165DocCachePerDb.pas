unit DLT.T4fs19.V165DocCachePerDb;

/// <summary>Twin of run_v165_doc_cache_per_db.ps1: the in-process `document` verb must not keep run-level fact memos (keyed by store pointer + symbol id) across two --db files in ONE process -- the doccache area's two tests (document on DB A then DB B, and B then A, each must name its OWN callers) must run and pass.</summary>
/// <remarks>Twin of run_v165_doc_cache_per_db.ps1. The runner builds tests\dltester\DLTester1.dpr and runs `DLTester1.exe --include:doccache --exitbehavior:Continue`, exit 0 only when the output says "Tests Passed : 2" and "Tests Failed : 0". The twin spawns THIS already built DLTester1.exe with the same arguments (a real child process, the doccache category only, so no recursion) and asserts the same three conditions (exit 0, Passed 2, Failed 0). The runner's build step has no twin arm: the twin runs inside the built exe (its `FAIL: DLTester1 did not build` and `FAIL (exit n)` arms are failure prints; the PASS (2 tests) check holds exactly when the runner would not print them). Category T4fs19.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v165_doc_cache_per_db.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs19')]
  TDLT4fs19V165DocCacheTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the doccache child once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1S19V165DocCacheCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  System.RegularExpressions,
  DLT.Process;

const
  IdPass = 'PASS (2 tests)';
  IdNoBuild = 'FAIL: DLTester1 did not build';
  IdFail = 'FAIL (exit *)';
  CTail = 400;

procedure TDLT4fs19V165DocCacheTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs19-doccache');
  try
    var R: TDLProcResult:= TDLProcess.Run(ParamStr(0), ['--include:doccache', '--exitbehavior:Continue'], Fx.Work);
    var Txt: string:= R.Both;
    var Ok: Boolean:= (R.ExitCode = 0) and TRegEx.IsMatch(Txt, 'Tests Passed\s*:\s*2', [roIgnoreCase]) and TRegEx.IsMatch(Txt, 'Tests Failed\s*:\s*0', [roIgnoreCase]);
    FRec.Add(IdPass, Ok, Format('exit %d; %s', [R.ExitCode, Txt.Substring(Max(0, Txt.Length - CTail))]));
    FRec.Add(IdNoBuild, True, 'SKIP-ARM: the twin runs inside the built DLTester1 (a failure print of the runner)');
    FRec.Add(IdFail, True, 'SKIP-ARM: failure print; PASS (2 tests) asserts the same condition');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs19V165DocCacheTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs19V165DocCacheTest.T1S19V165DocCacheCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S19V165DocCacheCheck', [IdPass, IdNoBuild, IdFail]);
  TDUnitX.RegisterTestFixture(TDLT4fs19V165DocCacheTest);

end.
