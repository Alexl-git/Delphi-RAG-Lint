unit DLT.Doc1.LeafnameLocalvarCollision;

/// <summary>Called from: is withheld for a method whose leaf name collides with five local variables, and kept for a control method (run_doc_leafname_localvar_collision.ps1 twin).</summary>
/// <remarks>Twin of tests\autodoc\run_doc_leafname_localvar_collision.ps1 (10 tests, same expectations). Category doc1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Doc1.Util;

type
  /// <summary>Called from: is withheld for a method whose leaf name collides with five local variables, and kept for a control method (run_doc_leafname_localvar_collision.ps1 twin).</summary>
  [TestFixture]
  [Category('doc1')]
  TDLDoc1LeafnameLocalvarCollisionTest = class
  strict private
    FWork: string;
    FIdx: string;
    FRcJson: string;
    FRcOk: Boolean;
    FChildMethodRows: Integer;
    FChildBadRows: Integer;
    FChildWriteRows: Integer;
    FAnchor: string;
    FDocChild: string;
    FDocAnchor: string;
  public
    /// <summary>Stages the fixture and runs the engine once; the tests read the results.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>SANITY: both fixture units indexed with no errors.</summary>
    [Test] procedure BothUnitsIndexedNoErrors;
    /// <summary>SANITY: find-callers --name Child --resolved --json parsed.</summary>
    [Test] procedure JsonParsed;
    /// <summary>SANITY: the METHOD Child has NO resolved caller (the dangerous shape).</summary>
    [Test] procedure MethodChildNoResolvedCaller;
    /// <summary>SANITY: every Child row is a WRITE of one of the five locals (D31), nothing else.</summary>
    [Test] procedure ChildRowsAreLocalWrites;
    /// <summary>SANITY: and there are exactly five such rows (not vacuous on an empty answer).</summary>
    [Test] procedure ExactlyFiveWriteRows;
    /// <summary>SANITY: Anchor HAS a resolved caller (DriveAnchor).</summary>
    [Test] procedure AnchorHasResolvedCaller;
    /// <summary>SANITY: the generator actually produced an edit for each (not a no-op).</summary>
    [Test] procedure GeneratorProducedEdits;
    /// <summary>Child gets NO "Called from:" list (5 local vars make the name ambiguous).</summary>
    [Test] procedure ChildNoCalledFrom;
    /// <summary>POSITIVE CONTROL: Anchor STILL gets its "Called from:" list.</summary>
    [Test] procedure AnchorStillCalledFrom;
    /// <summary>POSITIVE CONTROL: and it names the real caller.</summary>
    [Test] procedure AnchorNamesRealCaller;
  end;

implementation

uses
  System.SysUtils,
  DLT.WorkDir,
  DLT.Engine,
  System.JSON,
  System.RegularExpressions;

procedure TDLDoc1LeafnameLocalvarCollisionTest.SetupFixture;
begin
  var Src: string;
  FWork:= TD1.StageDir('leafname', 'tests\autodoc\fixtures\leafname', Src);
  var Db: string:= FWork + '\leaf.sqlite';
  var R: TDLRunResult:= TDLEngine.Run(['index', Src, '--db', Db], FWork);
  FIdx:= R.StdOut + R.StdErr;
  FRcJson:= TDLEngine.Run(['query', 'find-callers', '--name', 'Child', '--resolved', '--json', '--db', Db], FWork).StdOut;
  var A: TDLRunResult:= TDLEngine.Run(['query', 'find-callers', '--name', 'Anchor', '--resolved', '--db', Db], FWork);
  FAnchor:= A.StdOut + A.StdErr;
  var V: TJSONValue:= TJSONObject.ParseJSONValue(FRcJson.Trim);
  try
    FRcOk:= V is TJSONArray;
    if FRcOk then
      for var Row: TJSONValue in TJSONArray(V) do
      begin
        var Q: string:= Row.GetValue<string>('target_qname', '');
        var Mode: string:= Row.GetValue<string>('mode', '');
        if Q = 'uLeafDecl.TWalker.Child' then
          Inc(FChildMethodRows);
        if (not TRegEx.IsMatch(Q, '^uLeafUse\.Use[A-E]\.Child$', [roIgnoreCase])) or (Mode <> 'write') then
          Inc(FChildBadRows);
        if TRegEx.IsMatch(Q, '^uLeafUse\.Use[A-E]\.Child$', [roIgnoreCase]) and (Mode = 'write') then
          Inc(FChildWriteRows);
      end;
  finally
    V.Free;
  end;
  FDocChild:= TD1.Spawn(['document', '--qname', 'uLeafDecl.TWalker.Child', '--db', Db], FWork).Both;
  FDocAnchor:= TD1.Spawn(['document', '--qname', 'uLeafDecl.TWalker.Anchor', '--db', Db], FWork).Both;
end;

procedure TDLDoc1LeafnameLocalvarCollisionTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLDoc1LeafnameLocalvarCollisionTest.BothUnitsIndexedNoErrors;
begin
  Assert.IsTrue(TD1.M(FIdx, 'uLeafDecl\.pas\s*->\s*\d+ symbols, \d+ refs, 0 errors') and TD1.M(FIdx, 'uLeafUse\.pas\s*->\s*\d+ symbols, \d+ refs, 0 errors'), FIdx);
end;

procedure TDLDoc1LeafnameLocalvarCollisionTest.JsonParsed;
begin
  Assert.IsTrue(FRcOk, FRcJson);
end;

procedure TDLDoc1LeafnameLocalvarCollisionTest.MethodChildNoResolvedCaller;
begin
  Assert.IsTrue(FRcOk and (FChildMethodRows = 0), FRcJson);
end;

procedure TDLDoc1LeafnameLocalvarCollisionTest.ChildRowsAreLocalWrites;
begin
  Assert.IsTrue(FRcOk and (FChildBadRows = 0), FRcJson);
end;

procedure TDLDoc1LeafnameLocalvarCollisionTest.ExactlyFiveWriteRows;
begin
  Assert.IsTrue(FRcOk and (FChildWriteRows = 5), FRcJson);  // dl:ok magic-literal@f5cd -- REVIEWED 2026-12-03 DTEST1b: the five local variables of the fixture
end;

procedure TDLDoc1LeafnameLocalvarCollisionTest.AnchorHasResolvedCaller;
begin
  Assert.IsTrue(TD1.M(FAnchor, 'DriveAnchor'), FAnchor);
end;

procedure TDLDoc1LeafnameLocalvarCollisionTest.GeneratorProducedEdits;
begin
  Assert.IsTrue(TD1.M(FDocChild, 'insert after line') and TD1.M(FDocAnchor, 'insert after line'), 'child=' + FDocChild + ' anchor=' + FDocAnchor);
end;

procedure TDLDoc1LeafnameLocalvarCollisionTest.ChildNoCalledFrom;
begin
  Assert.IsFalse(TD1.M(FDocChild, 'Called from'), FDocChild);
end;

procedure TDLDoc1LeafnameLocalvarCollisionTest.AnchorStillCalledFrom;
begin
  Assert.IsTrue(TD1.M(FDocAnchor, 'Called from'), FDocAnchor);
end;

procedure TDLDoc1LeafnameLocalvarCollisionTest.AnchorNamesRealCaller;
begin
  Assert.IsTrue(TD1.M(FDocAnchor, 'DriveAnchor'), FDocAnchor);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLDoc1LeafnameLocalvarCollisionTest);

end.
