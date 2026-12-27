unit DLT.T5bs2.ObjleakInterproc;

/// <summary>Twin of run_objleak_interproc.ps1: maybe-object-leak is interprocedural: a leak via a non-owning helper at line 12, none via the owning helper at 19.</summary>
/// <remarks>One test per Check of the runner. The engine is SPAWNED (TT3.Go); the fixtures stay in the runner folder (read via TDLPaths.Repo). Category t5bs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_objleak_interproc.ps1 twin.</summary>
  [TestFixture]
  [Category('t5bs2')]
  TDLT5bs2ObjleakInterprocTest = class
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
    procedure T1ObjleakInterprocCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T3s1.Common,
  DLT.T5bs2.Common;

const
  CLeakLine = 12;
  CCleanLine = 19;

procedure TDLT5bs2ObjleakInterprocTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t5bs2objleakinterproc');
  try
    TT5.CopySrc(Fx, 'tests\lint-project\objleak-interproc', 'src');
    TT3.Go(Fx, ['index', Fx.P('src'), '--db', Fx.Db]);
    { 2.10: a TStringList is a known class without a library, so the leak through a routine that does not free it is proved: object-leak }
    var Leaks : TArray<Integer>:= TT5.RuleLines(TT5.Json(Fx, ['check-ast', Fx.P('src\callers.pas'), '--db', Fx.Db]), 'maybe-object-leak');
    var Proved: TArray<Integer>:= TT5.RuleLines(TT5.Json(Fx, ['check-ast', Fx.P('src\callers.pas'), '--db', Fx.Db]), 'object-leak');
    var At12: Boolean:= TT3.Has(Proved, CLeakLine);
    var At19: Boolean:= TT3.Has(Leaks, CCleanLine) or TT3.Has(Proved, CCleanLine);
    FRec.Add('leak via non-owning at 12; clean via owning at 19', At12 and not At19, 'at12=' + BoolToStr(At12, True) + ' at19=' + BoolToStr(At19, True));
  finally
    Fx.Free;
  end;
end;

procedure TDLT5bs2ObjleakInterprocTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5bs2ObjleakInterprocTest.T1ObjleakInterprocCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ObjleakInterprocCheck', ['leak via non-owning at 12; clean via owning at 19']);
  TDUnitX.RegisterTestFixture(TDLT5bs2ObjleakInterprocTest);

end.
