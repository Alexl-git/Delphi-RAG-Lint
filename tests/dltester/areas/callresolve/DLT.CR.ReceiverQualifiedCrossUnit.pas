unit DLT.CR.ReceiverQualifiedCrossUnit;

/// <summary>A unit-qualified constructor call (qual_decl.TOnlyOnce.Create) resolves [certain]
/// exactly like the unqualified one; an unknown receiver does not resolve.</summary>
/// <remarks>Twin of tests\callresolve\run_receiver_qualified_cross_unit.ps1 (5 checks -> 5 tests,
/// same expectations, including both controls). Category callresolve.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_receiver_qualified_cross_unit.ps1 twin.</summary>
  [TestFixture]
  [Category('callresolve')]
  TDLCrReceiverQualifiedCrossUnitTest = class
  strict private
    FWork: string;
    FIdx: string;
    FRes: string;
  public
    /// <summary>Indexes both units and runs query find-callers --resolved once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>SANITY: both fixture units indexed with no errors.</summary>
    [Test] procedure BothUnitsIndexedClean;
    /// <summary>the constructor is the resolved target.</summary>
    [Test] procedure ConstructorIsResolvedTarget;
    /// <summary>POSITIVE CONTROL: MakePlain resolves [certain].</summary>
    [Test] procedure PlainCallerCertain;
    /// <summary>SUBJECT: MakeQualified resolves [certain].</summary>
    [Test] procedure QualifiedCallerCertain;
    /// <summary>NEGATIVE CONTROL: NoiseUnknown does NOT resolve.</summary>
    [Test] procedure NoiseUnknownAbsent;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.CR,
  DLT.Engine,
  DLT.WorkDir;

procedure TDLCrReceiverQualifiedCrossUnitTest.SetupFixture;
begin
  var Src: string;
  FWork:= TCR.Stage('qualcross', ['qual_decl.pas', 'qual_call.pas'], Src);
  var Db: string:= TPath.Combine(FWork, 'qual.sqlite');
  FIdx:= TCR.Index(Src, Db, FWork).Both;
  FRes:= TDLEngine.Run(['query', 'find-callers', '--name', 'Create', '--resolved', '--db', Db], FWork).Both;
end;

procedure TDLCrReceiverQualifiedCrossUnitTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLCrReceiverQualifiedCrossUnitTest.BothUnitsIndexedClean;
begin
  Assert.IsTrue(TRegEx.IsMatch(FIdx, 'qual_decl\.pas\s*->\s*\d+ symbols, \d+ refs, 0 errors') and
    TRegEx.IsMatch(FIdx, 'qual_call\.pas\s*->\s*\d+ symbols, \d+ refs, 0 errors'), FIdx);
end;

procedure TDLCrReceiverQualifiedCrossUnitTest.ConstructorIsResolvedTarget;
begin
  Assert.IsTrue(FRes.Contains('qual_decl.TOnlyOnce.Create'), FRes);
end;

procedure TDLCrReceiverQualifiedCrossUnitTest.PlainCallerCertain;
begin
  Assert.IsTrue(TRegEx.IsMatch(FRes, 'qual_call\.MakePlain\b[^\r\n]*\[certain\]'), FRes);
end;

procedure TDLCrReceiverQualifiedCrossUnitTest.QualifiedCallerCertain;
begin
  Assert.IsTrue(TRegEx.IsMatch(FRes, 'qual_call\.MakeQualified\b[^\r\n]*\[certain\]'), FRes);
end;

procedure TDLCrReceiverQualifiedCrossUnitTest.NoiseUnknownAbsent;
begin
  Assert.IsTrue(FRes.Contains('qual_call.MakePlain'), 'positive control: the listing has callers');
  Assert.IsFalse(FRes.Contains('qual_call.NoiseUnknown'), FRes);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrReceiverQualifiedCrossUnitTest);

end.
