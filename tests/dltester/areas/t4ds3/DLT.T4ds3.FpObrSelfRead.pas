unit DLT.T4ds3.FpObrSelfRead;

/// <summary>Twin of run_lint_fp_obr_self_read.ps1: overwrite-before-read is silent on `X := Stamp; ...; X := Now - X;` (the second store reads X on its rhs) and still reports a genuine dead store (positive control).</summary>
/// <remarks>All 2 checks (1:1). Fixture fp_obr_self_read\src.pas.txt; `lint &lt;file&gt; --rule overwrite-before-read` stdout only (the runner discards stderr). Spawned engine in a scratch folder. Category t4ds3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lint_fp_obr_self_read.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds3')]
  TDLT4ds3FpObrSelfReadTest = class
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
    procedure T1FpObrSelfReadCheck(const pId: string);
  end;

implementation

uses
  DLT.T4ds3.Common;

procedure TDLT4ds3FpObrSelfReadTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds3fpobrselfread');
  try
    var O: string:= TT43.LintStdout(Fx, 'fp_obr_self_read\src.pas.txt', 'fpobrself.pas', ['--rule', 'overwrite-before-read']);
    FRec.Add('a store whose value the next store reads on its rhs is not a dead store', TT43.HitCount(O, 'fpobrself.pas', '2[0-9]|3[0-9]|4[0-7]') = 0, O);
    FRec.Add('a store overwritten without being read is still reported', TT43.Hit(O, 'fpobrself.pas', 52), O);  // dl:ok large-magic-number@0687 -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds3FpObrSelfReadTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds3FpObrSelfReadTest.T1FpObrSelfReadCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1FpObrSelfReadCheck', ['a store whose value the next store reads on its rhs is not a dead store',
    'a store overwritten without being read is still reported']);
  TDUnitX.RegisterTestFixture(TDLT4ds3FpObrSelfReadTest);

end.