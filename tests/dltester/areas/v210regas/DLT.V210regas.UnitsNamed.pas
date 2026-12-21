unit DLT.V210regas.UnitsNamed;

/// <summary>`Registered as:` on a class registered in two DI config units names both units; one unit twice collapses to one fact.</summary>
/// <remarks>N04. Fixture tests\dltester\areas\v210regas\fixtures: TImcX registered transient in uContainerConfig and uDIContainerConfig, TImcY registered twice in uContainerConfig, TImcZ once. The second `document --apply` after a reindex must change nothing (doc-drift fixpoint). Category v210regas.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The Registered as: line of three classes after `document --apply`.</summary>
  [TestFixture]
  [Category('v210regas')]
  TDLV210regasUnitsNamedTest = class
  strict private
    FWork: string;
    FBindingRows: Integer;
    FX: string;
    FY: string;
    FZ: string;
    FFixpoint: Boolean;
  public
    /// <summary>Stages the three units, indexes, documents uImc.pas twice.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Control: the extractor wrote five di_bindings rows (TImcX 2, TImcY 2, TImcZ 1).</summary>
    [Test] procedure PreconditionBindingRows;
    /// <summary>GATE: two units register TImcX: both are named, in path order.</summary>
    [Test] procedure TwoUnitsAreNamed;
    /// <summary>GATE: the same registration twice in one unit is one fact and names no unit.</summary>
    [Test] procedure OneUnitTwiceIsOneFact;
    /// <summary>Control: one registration names no unit.</summary>
    [Test] procedure SingleRegistrationUnchanged;
    /// <summary>GATE: a second `document --apply` after a reindex writes the same bytes.</summary>
    [Test] procedure SecondDocumentIsStable;
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  DLT.WorkDir,
  DLT.FX,
  DLT.Doc1.Util;

const
  CUnit = 'uImc.pas';

{ The text after "label: " on the first fact line of a block, or ''. }
function FactLine(const pBlock, pLabel: string): string;
begin
  Result:= '';
  for var L: string in pBlock.Split([#10]) do
  begin
    var T: string:= TRegEx.Replace(TRegEx.Replace(L, '^\s*///\s?', ''), '</?para>', '').Trim;
    var M: TMatch:= TRegEx.Match(T, '^' + pLabel + ': (.*)$', [roIgnoreCase]);
    if M.Success then Exit(M.Groups[1].Value.Trim);
  end;
end;

procedure TDLV210regasUnitsNamedTest.SetupFixture;
begin
  var Src: string;
  FWork:= TFX.Stage('v210regas', ['tests\dltester\areas\v210regas\fixtures\uImc.pas',
    'tests\dltester\areas\v210regas\fixtures\uContainerConfig.pas',
    'tests\dltester\areas\v210regas\fixtures\uDIContainerConfig.pas'], Src);
  var Tgt: string:= Src + '\' + CUnit;
  var Db: string:= FWork + '\w.sqlite';
  Assert.AreEqual(0, TD1.Idx(Src, Db, FWork), 'index');
  FBindingRows:= TFX.Sql(Db, FWork, 'SELECT id FROM di_bindings').RowCount;
  Assert.AreEqual(0, TD1.Spawn(['document', '--unit', Tgt, '--db', Db, '--apply'], FWork).ExitCode, 'document --apply');
  var Md5First: string:= TD1.Md5(Tgt);
  var Lines: TArray<string>:= TD1.Lines(TD1.Get(Tgt));
  FX:= FactLine(TD1.BlockAbove(Lines, '^\s*TImcX = class'), 'Registered as');
  FY:= FactLine(TD1.BlockAbove(Lines, '^\s*TImcY = class'), 'Registered as');
  FZ:= FactLine(TD1.BlockAbove(Lines, '^\s*TImcZ = class'), 'Registered as');
  TD1.Idx(Src, Db, FWork);
  TD1.Spawn(['document', '--unit', Tgt, '--db', Db, '--apply'], FWork);
  FFixpoint:= TD1.Md5(Tgt) = Md5First;
end;

procedure TDLV210regasUnitsNamedTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLV210regasUnitsNamedTest.PreconditionBindingRows;
begin
  Assert.AreEqual(5, FBindingRows, 'di_bindings rows: X twice (two units), Y twice, Z once');
end;

procedure TDLV210regasUnitsNamedTest.TwoUnitsAreNamed;
begin
  Assert.AreEqual('IImcX (transient) in uContainerConfig, uDIContainerConfig', FX);
end;

procedure TDLV210regasUnitsNamedTest.OneUnitTwiceIsOneFact;
begin
  Assert.AreEqual('IImcY (singleton)', FY);
end;

procedure TDLV210regasUnitsNamedTest.SingleRegistrationUnchanged;
begin
  Assert.AreEqual('IImcZ (transient)', FZ);
end;

procedure TDLV210regasUnitsNamedTest.SecondDocumentIsStable;
begin
  Assert.IsTrue(FFixpoint, 'second document --apply changed the file');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210regasUnitsNamedTest);

end.