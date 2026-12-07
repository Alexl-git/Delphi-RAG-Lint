unit DLT.T4as4.UsedBeforeAssignmentArrays;

/// <summary>Twin of run_used_before_assignment_arrays.ps1: a never-assigned array of a managed element type (string) is not reported, an array of an unmanaged type (Integer) still is, and a bare string local stays silent.</summary>
/// <remarks>Same 3 checks as the runner: one spawned text-mode `lint &lt;file&gt; --rules-dir`. Category t4as4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_used_before_assignment_arrays.ps1 twin.</summary>
  [TestFixture]
  [Category('t4as4')]
  TDLT4as4UsedBeforeAssignmentArraysTest = class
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
    procedure T4ArraysCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T4as1.Common,
  DLT.T4as3.Common,
  DLT.T4as4.Common,
  DLT.T4as4.Fixtures;

procedure TDLT4as4UsedBeforeAssignmentArraysTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4as4arrays');
  try
    Fx.Put('uUBA.pas', TT44Fix.UsedBeforeAssignmentArrays1);
    var Named: TArray<string>:= TT44.Reported(TT4.Go(Fx, ['lint', Fx.P('uUBA.pas'), '--rules-dir', TT43.Rules]).Both);
    FRec.Add('array[0..2] of string is NOT reported', not TT44.Has(Named, 'arrmanaged'), TT44.Show(Named));
    FRec.Add('array[0..2] of Integer IS still reported', TT44.Has(Named, 'arrunmanaged'), 'reported: ' + TT44.Show(Named));
    FRec.Add('a bare string local is not reported (pre-existing)', not TT44.Has(Named, 'smanaged'), TT44.Show(Named));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4as4UsedBeforeAssignmentArraysTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4as4UsedBeforeAssignmentArraysTest.T4ArraysCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4ArraysCheck', ['array[0..2] of string is NOT reported', 'array[0..2] of Integer IS still reported', 'a bare string local is not reported (pre-existing)']);
  TDUnitX.RegisterTestFixture(TDLT4as4UsedBeforeAssignmentArraysTest);

end.
