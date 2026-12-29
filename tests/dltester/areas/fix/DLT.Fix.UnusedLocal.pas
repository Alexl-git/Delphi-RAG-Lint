unit DLT.Fix.UnusedLocal;

/// <summary>The unused-local fixer removes dead variables in every declaration shape and keeps the live ones.</summary>
/// <remarks>Twin of tests\autofix\run_fix_unused_local.ps1 (1 + 4 + 7 + 1 checks -> 13 tests, same expectations).
/// Category fix.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_fix_unused_local.ps1 twin.</summary>
  [TestFixture]
  [Category('fix')]
  TDLFixUnusedLocalTest = class
  strict private
    FWork: string;
    FGot: string;
    FWant: string;
  public
    /// <summary>Applies the unused-local fix to the shapes fixture once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The fixed file matches .expected.</summary>
    [Test] procedure MatchesExpected;
    /// <summary>A live variable is still declared.</summary>
    /// <param name="pName">Variable name.</param>
    [Test]
    [TestCase('Live', 'Live')]
    [TestCase('Kept1', 'Kept1')]
    [TestCase('Kept2', 'Kept2')]
    [TestCase('Survivor', 'Survivor')]
    procedure LiveStillDeclared(const pName: string);
    /// <summary>A dead variable is removed.</summary>
    /// <param name="pName">Variable name.</param>
    [Test]
    [TestCase('Dead1', 'Dead1')]
    [TestCase('Dead2', 'Dead2')]
    [TestCase('DeadTail', 'DeadTail')]
    [TestCase('DeadHead', 'DeadHead')]
    [TestCase('D1', 'D1')]
    [TestCase('D2', 'D2')]
    [TestCase('D3', 'D3')]
    procedure DeadRemoved(const pName: string);
    /// <summary>No orphaned var before begin.</summary>
    [Test] procedure NoOrphanVar;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Engine,
  DLT.WorkDir,
  DLT.FX;

procedure TDLFixUnusedLocalTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('fixunusedlocal');
  var Target: string:= TDLWorkDir.CopyInto(TFX.Fixture('tests\autofix\fixtures\unused_local_shapes.pas'), FWork);
  TDLEngine.Run(['lint', '--file', Target, '--fix', '--fix-rule', 'unused-local', '--apply', '--no-compile-gate'], FWork);
  FGot:= TFile.ReadAllText(Target).Replace(#13#10, #10);
  FWant:= TFile.ReadAllText(TFX.Fixture('tests\autofix\fixtures\unused_local_shapes.expected')).Replace(#13#10, #10);
end;

procedure TDLFixUnusedLocalTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLFixUnusedLocalTest.MatchesExpected;
begin
  Assert.AreEqual(FWant, FGot, True, 'fixed file vs .expected');
end;

procedure TDLFixUnusedLocalTest.LiveStillDeclared(const pName: string);
begin
  Assert.IsTrue(TRegEx.IsMatch(FGot, '(?m)^\s*' + pName + '.*:'), 'live variable ' + pName + ' must stay declared');
end;

procedure TDLFixUnusedLocalTest.DeadRemoved(const pName: string);
begin
  Assert.IsFalse(TRegEx.IsMatch(FGot, '(?m)^\s*' + pName + '\s*[,:]'), 'dead variable ' + pName + ' must be removed');
end;

procedure TDLFixUnusedLocalTest.NoOrphanVar;
begin
  Assert.IsFalse(TRegEx.IsMatch(FGot, '(?m)^\s*var\s*\r?\n\s*begin'), 'orphaned var before begin');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLFixUnusedLocalTest);

end.
