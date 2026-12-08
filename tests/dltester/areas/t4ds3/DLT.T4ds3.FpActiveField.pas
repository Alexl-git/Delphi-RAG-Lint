unit DLT.T4ds3.FpActiveField;

/// <summary>Twin of run_lint_fp_active_field.ps1: dataset-open-without-close is silent for `lTop.Active := True` where lTop is a class declared IN THE SAME FILE with a plain Active field, and still reports a TFDQuery local opened with no Close (positive control).</summary>
/// <remarks>All 2 checks (1:1). Fixture fp_active_field\src.pas.txt; `lint &lt;file&gt; --rule dataset-open-without-close` stdout only (the runner discards stderr). Spawned engine in a scratch folder. Category t4ds3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lint_fp_active_field.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds3')]
  TDLT4ds3FpActiveFieldTest = class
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
    procedure T1FpActiveFieldCheck(const pId: string);
  end;

implementation

uses
  DLT.T4ds3.Common;

procedure TDLT4ds3FpActiveFieldTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds3fpactivefield');
  try
    var O: string:= TT43.LintStdout(Fx, 'fp_active_field\src.pas.txt', 'fpactive.pas', ['--rule', 'dataset-open-without-close']);
    FRec.Add('a plain Active field on a class declared in the file is not a dataset', not TT43.Rx(O, 'Dataset ltop is opened'), O);
    FRec.Add('a TFDQuery local set Active := True without Close is still reported', TT43.Rx(O, 'Dataset lqry is opened'), O);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds3FpActiveFieldTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds3FpActiveFieldTest.T1FpActiveFieldCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1FpActiveFieldCheck', ['a plain Active field on a class declared in the file is not a dataset',
    'a TFDQuery local set Active := True without Close is still reported']);
  TDUnitX.RegisterTestFixture(TDLT4ds3FpActiveFieldTest);

end.