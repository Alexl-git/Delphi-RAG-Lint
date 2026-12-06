unit DLT.T4ds3.FpRnsOtherInstance;

/// <summary>Twin of run_lint_fp_rns_other_instance.ps1: referenced-never-set credits a field written through ANOTHER INSTANCE of the same class (parameter and local), and still reports a never-written field and a field of another class written only through a TNode receiver (positive controls).</summary>
/// <remarks>All 4 checks (1:1). Fixture fp_rns_other_instance\src.pas.txt; `lint &lt;file&gt; --rule referenced-never-set` stdout only (the runner discards stderr). Spawned engine in a scratch folder. Category t4ds3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lint_fp_rns_other_instance.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds3')]
  TDLT4ds3FpRnsOtherInstanceTest = class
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
    procedure T1FpRnsOtherInstanceCheck(const pId: string);
  end;

implementation

uses
  DLT.T4ds3.Common;

procedure TDLT4ds3FpRnsOtherInstanceTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds3fprnsotherinstance');
  try
    var O: string:= TT43.LintStdout(Fx, 'fp_rns_other_instance\src.pas.txt', 'fprnsother.pas', ['--rule', 'referenced-never-set']);
    FRec.Add('TNode.FParent written via a parameter of the same class is not reported', not TT43.Hit(O, 'fprnsother.pas', 8), O);
    FRec.Add('TNode.FSibling written via a local of the same class is not reported', not TT43.Hit(O, 'fprnsother.pas', 9), O);
    FRec.Add('TNode.FNever, read and never written, is still reported', TT43.Hit(O, 'fprnsother.pas', 10), O);
    FRec.Add('TOther.FParent, written only through a TNode receiver, is still reported', TT43.Hit(O, 'fprnsother.pas', 19), O);  // dl:ok large-magic-number@1cee -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds3FpRnsOtherInstanceTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds3FpRnsOtherInstanceTest.T1FpRnsOtherInstanceCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1FpRnsOtherInstanceCheck', ['TNode.FParent written via a parameter of the same class is not reported',
    'TNode.FSibling written via a local of the same class is not reported',
    'TNode.FNever, read and never written, is still reported',
    'TOther.FParent, written only through a TNode receiver, is still reported']);
  TDUnitX.RegisterTestFixture(TDLT4ds3FpRnsOtherInstanceTest);

end.