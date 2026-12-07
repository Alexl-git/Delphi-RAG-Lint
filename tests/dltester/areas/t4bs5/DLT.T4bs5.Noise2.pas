unit DLT.T4bs5.Noise2;

/// <summary>Twin of run_v152_NOISE2.ps1 (1.52 NOISE2, FP-only noise audit): large-magic-number is silent on the literal that starts the rhs of an assignment to a dotted member (Q.Length := 50000, Q.Interval := 3000, Self.Q.Size := 5000000) and on the default value of an INI Read* call whose key names it (ReadInteger / ReadInt64), each paired with a still-firing true-positive twin.</summary>
/// <remarks>Same 11 checks as the runner. The fixture is tests\lint\large-magic-number-v152.pas, the rules come from the repo's rules\ through --rules-dir (the checked-in json, not whatever sits beside the exe). The engine is SPAWNED (DLT.T3s1.Common). Category t4bs5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_NOISE2.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs5')]
  TDLT4bs5Noise2Test = class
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
    procedure T1Noise2Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T3s1.Common,
  DLT.T4bs4.Common;

procedure TDLT4bs5Noise2Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs5noise2');
  try
    var L: TArray<Integer>:= TT3.LinesOf(TT3.Finds(Fx, ['lint', TT4s.Repo('tests\lint\large-magic-number-v152.pas'), '--rules-dir', TT4s.Repo('rules')]), 'large-magic-number');
    var Sh: string:= TT3.Show(L);
    FRec.Add('rule is live on the fixture (positive control: any finding)', Length(L) > 0, Sh);
    FRec.Add('(a) Q.Length := 50000 is silent', not TT3.Has(L, 9), Sh);  // dl:ok magic-literal@6024 -- REVIEWED 2026-12-06 DTEST4B: expected fixture line / count / literal copied from the runner check
    FRec.Add('(a) Q.Interval := 3000 is silent', not TT3.Has(L, 10), Sh);  // dl:ok magic-literal@7eef -- REVIEWED 2026-12-06 DTEST4B: expected fixture line / count / literal copied from the runner check
    FRec.Add('(a) Self.Q.Size := 5000000 is silent', not TT3.Has(L, 11), Sh);  // dl:ok magic-literal@9c5b -- REVIEWED 2026-12-06 DTEST4B: expected fixture line / count / literal copied from the runner check
    FRec.Add('(a) twin: X := 50000 still fires', TT3.Has(L, 12), Sh);  // dl:ok magic-literal@4877 -- REVIEWED 2026-12-06 DTEST4B: expected fixture line / count / literal copied from the runner check
    FRec.Add('(a) twin: X := Q.Count * 3000 still fires', TT3.Has(L, 13), Sh);  // dl:ok magic-literal@100a -- REVIEWED 2026-12-06 DTEST4B: expected fixture line / count / literal copied from the runner check
    FRec.Add('(a) twin: Q.Interval := X * 3000 still fires', TT3.Has(L, 14), Sh);  // dl:ok magic-literal@c8c0 -- REVIEWED 2026-12-06 DTEST4B: expected fixture line / count / literal copied from the runner check
    FRec.Add('(b) ReadInteger default is silent', not TT3.Has(L, 15), Sh);  // dl:ok magic-literal@933e -- REVIEWED 2026-12-06 DTEST4B: expected fixture line / count / literal copied from the runner check
    FRec.Add('(b) ReadInt64 default is silent', not TT3.Has(L, 16), Sh);  // dl:ok magic-literal@8e5d -- REVIEWED 2026-12-06 DTEST4B: expected fixture line / count / literal copied from the runner check
    FRec.Add('(b) twin: same shape on Lookup still fires', TT3.Has(L, 17), Sh);  // dl:ok large-magic-number@1f1e, magic-literal@1f1e -- REVIEWED 2026-12-06 DTEST4B: expected fixture line / count / literal copied from the runner check
    FRec.Add('(b) twin: literal after the Read* call fires', TT3.Has(L, 18), Sh);  // dl:ok large-magic-number@91ce, magic-literal@91ce -- REVIEWED 2026-12-06 DTEST4B: expected fixture line / count / literal copied from the runner check
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs5Noise2Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs5Noise2Test.T1Noise2Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1Noise2Check', ['rule is live on the fixture (positive control: any finding)', '(a) Q.Length := 50000 is silent',
    '(a) Q.Interval := 3000 is silent', '(a) Self.Q.Size := 5000000 is silent', '(a) twin: X := 50000 still fires',
    '(a) twin: X := Q.Count * 3000 still fires', '(a) twin: Q.Interval := X * 3000 still fires', '(b) ReadInteger default is silent',
    '(b) ReadInt64 default is silent', '(b) twin: same shape on Lookup still fires', '(b) twin: literal after the Read* call fires']);
  TDUnitX.RegisterTestFixture(TDLT4bs5Noise2Test);

end.
