unit DLT.Fix.TypeAware;

/// <summary>Store-aware AST rules: float-equality through an alias to Double, freeandnil-on-interface (fires on a
/// non-I-prefixed interface, suppressed on an I-prefixed class) and string-equality (not on integers).</summary>
/// <remarks>Twin of tests\heritage\run_typeaware_test.ps1 (5 checks -> 5 tests, same expectations, plus a positive
/// control that the findings JSON parsed, so a negative check cannot pass on empty output). Category fix.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Fix.Common;

type
  /// <summary>run_typeaware_test.ps1 twin.</summary>
  [TestFixture]
  [Category('fix')]
  TDLFixTypeAwareTest = class
  strict private
    FWork: string;
    FTc: TFixRows;
    FSe: TFixRows;
    function Has(const pRows: TFixRows; const pRule: string; pLine: Integer): Boolean;
  public
    /// <summary>Indexes the fixtures and runs check-ast on both files once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>float-equality fires on alias-to-Double (line 30).</summary>
    [Test] procedure FloatEqualityViaAlias;
    /// <summary>freeandnil fires on non-I-prefix interface (line 31).</summary>
    [Test] procedure FreeAndNilOnInterface;
    /// <summary>freeandnil SUPPRESSED on I-prefix class (line 32).</summary>
    [Test] procedure FreeAndNilSuppressedOnIClass;
    /// <summary>string-equality NOT on integer = (line 18).</summary>
    [Test] procedure StringEqualityNotOnInteger;
    /// <summary>string-equality fires on string = (line 19).</summary>
    [Test] procedure StringEqualityOnString;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Engine,
  DLT.WorkDir,
  DLT.FX;

function TDLFixTypeAwareTest.Has(const pRows: TFixRows; const pRule: string; pLine: Integer): Boolean;
begin
  Result:= False;
  for var R: TFixRow in pRows.Items do
    if (R.Rule = pRule) and (R.Line = pLine) then
      Exit(True);
end;

procedure TDLFixTypeAwareTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('typeaware');
  var Db: string:= TPath.Combine(FWork, 'typeaware.sqlite');
  TFX.Index(TFX.Fixture('tests\heritage\typeaware'), Db, FWork);
  FTc:= TFix.Rows(TDLEngine.Run(['check-ast', TFX.Fixture('tests\heritage\typeaware\tc_store.pas'), '--db', Db, '--format',
    'json'], FWork).StdOut);
  FSe:= TFix.Rows(TDLEngine.Run(['check-ast', TFX.Fixture('tests\heritage\typeaware\se_store.pas'), '--db', Db, '--format',
    'json'], FWork).StdOut);
end;

procedure TDLFixTypeAwareTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLFixTypeAwareTest.FloatEqualityViaAlias;
begin
  Assert.IsTrue(Has(FTc, 'float-equality-comparison', 30), FTc.Summary);  // dl:ok magic-literal@0472 -- REVIEWED 2026-12-03 DTEST1b: fixture line number of the old runner check
end;

procedure TDLFixTypeAwareTest.FreeAndNilOnInterface;
begin
  Assert.IsTrue(Has(FTc, 'freeandnil-on-interface', 31), FTc.Summary);  // dl:ok magic-literal@0472 -- REVIEWED 2026-12-03 DTEST1b: fixture line number of the old runner check
end;

procedure TDLFixTypeAwareTest.FreeAndNilSuppressedOnIClass;
begin
  Assert.IsTrue(FTc.Parsed and Has(FTc, 'float-equality-comparison', 30), 'positive control: the file was analysed: ' +  // dl:ok magic-literal@0472 -- REVIEWED 2026-12-03 DTEST1b: fixture line number of the old runner check
    FTc.Summary);
  Assert.IsFalse(Has(FTc, 'freeandnil-on-interface', 32), 'fires on the I-prefixed class');  // dl:ok magic-literal@0472 -- REVIEWED 2026-12-03 DTEST1b: fixture line number of the old runner check
end;

procedure TDLFixTypeAwareTest.StringEqualityNotOnInteger;
begin
  Assert.IsTrue(FSe.Parsed and Has(FSe, 'string-equality-comparison', 19), 'positive control: the file was analysed: ' +  // dl:ok magic-literal@0472 -- REVIEWED 2026-12-03 DTEST1b: fixture line number of the old runner check
    FSe.Summary);
  Assert.IsFalse(Has(FSe, 'string-equality-comparison', 18), 'fires on the integer comparison');  // dl:ok magic-literal@0472 -- REVIEWED 2026-12-03 DTEST1b: fixture line number of the old runner check
end;

procedure TDLFixTypeAwareTest.StringEqualityOnString;
begin
  Assert.IsTrue(Has(FSe, 'string-equality-comparison', 19), FSe.Summary);  // dl:ok magic-literal@0472 -- REVIEWED 2026-12-03 DTEST1b: fixture line number of the old runner check
end;

initialization
  TDUnitX.RegisterTestFixture(TDLFixTypeAwareTest);

end.
