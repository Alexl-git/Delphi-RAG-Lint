unit DLT.Fix.VirtCtor;

/// <summary>Cross-unit virtual-method-in-constructor: fires on a call to an inherited virtual method, not on a
/// non-virtual one.</summary>
/// <remarks>Twin of tests\heritage\run_virtctor_test.ps1 (2 checks -> 2 tests, same expectations; the negative one
/// has a positive control). Category fix.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Fix.Common;

type
  /// <summary>run_virtctor_test.ps1 twin.</summary>
  [TestFixture]
  [Category('fix')]
  TDLFixVirtCtorTest = class
  strict private
    FWork: string;
    FRows: TFixRows;
    function Has(pLine: Integer): Boolean;
  public
    /// <summary>Indexes the fixtures and runs check-ast on vchild.pas once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>fires on inherited virtual VVirt (line 23).</summary>
    [Test] procedure FiresOnVirtual;
    /// <summary>does NOT fire on non-virtual VPlain (line 24).</summary>
    [Test] procedure SilentOnNonVirtual;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Engine,
  DLT.WorkDir,
  DLT.FX;

const
  RULE = 'virtual-method-in-constructor';

function TDLFixVirtCtorTest.Has(pLine: Integer): Boolean;
begin
  Result:= False;
  for var R: TFixRow in FRows.Items do
    if (R.Rule = RULE) and (R.Line = pLine) then
      Exit(True);
end;

procedure TDLFixVirtCtorTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('virtctor');
  var Db: string:= TPath.Combine(FWork, 'virtctor.sqlite');
  TFX.Index(TFX.Fixture('tests\heritage\virtctor'), Db, FWork);
  FRows:= TFix.Rows(TDLEngine.Run(['check-ast', TFX.Fixture('tests\heritage\virtctor\vchild.pas'), '--db', Db, '--format',
    'json'], FWork).StdOut);
end;

procedure TDLFixVirtCtorTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLFixVirtCtorTest.FiresOnVirtual;
begin
  Assert.IsTrue(Has(23), FRows.Summary);  // dl:ok large-magic-number@4433,magic-literal@4433 -- REVIEWED 2026-12-03 DTEST1b: fixture line number / expected count of the old runner check
end;

procedure TDLFixVirtCtorTest.SilentOnNonVirtual;
begin
  Assert.IsTrue(Has(23), 'positive control: the rule fired on the virtual call: ' + FRows.Summary);  // dl:ok large-magic-number@f590,magic-literal@f590 -- REVIEWED 2026-12-03 DTEST1b: fixture line number / expected count of the old runner check
  Assert.IsFalse(Has(24), 'fires on the non-virtual call');  // dl:ok magic-literal@fe3e -- REVIEWED 2026-12-03 DTEST1b: fixture line number / expected count of the old runner check
end;

initialization
  TDUnitX.RegisterTestFixture(TDLFixVirtCtorTest);

end.
