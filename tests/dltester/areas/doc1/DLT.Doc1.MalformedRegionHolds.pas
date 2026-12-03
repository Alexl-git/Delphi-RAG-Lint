unit DLT.Doc1.MalformedRegionHolds;

/// <summary>document declines to touch a malformed managed region (unterminated BEGIN) while the same routine without one gets a real block (run_doc_malformed_region_holds.ps1 twin).</summary>
/// <remarks>Twin of tests\autodoc\run_doc_malformed_region_holds.ps1 (5 tests, same expectations). The two arms use the multi-root drag-lint-project.json (ownRoots) layout of the old runner. Category doc1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Doc1.Util;

type
  /// <summary>document declines to touch a malformed managed region (unterminated BEGIN) while the same routine without one gets a real block (run_doc_malformed_region_holds.ps1 twin).</summary>
  [TestFixture]
  [Category('doc1')]
  TDLDoc1MalformedRegionHoldsTest = class
  strict private
    FWork: string;
    FDry: string;
    FIdentical: Boolean;
    FProseSurvives: Boolean;
    FCtlDry: string;
  public
    /// <summary>Stages the fixture and runs the engine once; the tests read the results.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>the engine declines to document a malformed region.</summary>
    [Test] procedure DeclinesMalformedRegion;
    /// <summary>the file is byte-identical after --apply.</summary>
    [Test] procedure ByteIdenticalAfterApply;
    /// <summary>the hand-written value survives.</summary>
    [Test] procedure HandWrittenValueSurvives;
    /// <summary>same routine, same caller, no block: the engine WANTS to write.</summary>
    [Test] procedure ControlWantsToWrite;
    /// <summary>and what it would write is a real fact, not an empty block.</summary>
    [Test] procedure ControlWritesRealFact;
  end;

implementation

uses
  System.SysUtils,
  DLT.WorkDir,
  DLT.Engine,
  System.IOUtils;

const
  SOURCE =
    'unit Mal;' + #10 +
    'interface' + #10 +
    '/// <remarks>' + #10 +
    '/// <!-- drag-lint:auto BEGIN -->' + #10 +
    '/// Called from: somebody.Old (Old.pas)' + #10 +
    '/// <value>HAND WRITTEN PROSE THAT MUST SURVIVE</value>' + #10 +
    '/// </remarks>' + #10 +
    'procedure Documented;' + #10 +
    'implementation' + #10 +
    'procedure Documented;' + #10 +
    'begin' + #10 +
    'end;' + #10 +
    'end.' + #10;

const
  SOURCE2 =
    'unit Mal;' + #10 +
    'interface' + #10 +
    'procedure Documented;' + #10 +
    'implementation' + #10 +
    'procedure Documented;' + #10 +
    'begin' + #10 +
    'end;' + #10 +
    'end.' + #10;

  const
    CALLER_UNIT =
      'unit AOnly;' + #10 +
      'interface' + #10 +
      'procedure CallFromA;' + #10 +
      'implementation' + #10 +
      'uses Mal;' + #10 +
      'procedure CallFromA;' + #10 +
      'begin' + #10 +
      '  Documented;' + #10 +
      'end;' + #10 +
      'end.' + #10;

  function NewArm(const pRoot, pMalUnit: string; out pPas, pDb: string): string;
  begin
    TDirectory.CreateDirectory(pRoot + '\shared');
    TDirectory.CreateDirectory(pRoot + '\a\_D-RAG');
    pPas:= pRoot + '\shared\Mal.pas';
    TD1.Put(pPas, pMalUnit);
    TD1.Put(pRoot + '\a\AOnly.pas', CALLER_UNIT);
    TD1.Put(pRoot + '\a\_D-RAG\drag-lint-project.json', '{ "ownRoots": [".", "../shared"] }');
    pDb:= pRoot + '\a\_D-RAG\A.sqlite';
    TDLEngine.Run(['index', pRoot + '\shared', '--db', pDb], pRoot);
    TDLEngine.Run(['index', pRoot + '\a', '--db', pDb], pRoot);
    Result:= pRoot;
  end;

procedure TDLDoc1MalformedRegionHoldsTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('malformed');
  var Pas, Db: string;
  NewArm(FWork + '\malformed', SOURCE, Pas, Db);
  var Before: string:= TD1.Get(Pas);
  FDry:= TD1.Spawn(['document', '--unit', Pas, '--db', Db], FWork).Both;
  TD1.Spawn(['document', '--unit', Pas, '--db', Db, '--apply', '--no-backup'], FWork);
  var After: string:= TD1.Get(Pas);
  FIdentical:= After = Before;
  FProseSurvives:= After.Contains('HAND WRITTEN PROSE THAT MUST SURVIVE');
  var CPas, CDb: string;
  NewArm(FWork + '\control', SOURCE2, CPas, CDb);
  FCtlDry:= TD1.Spawn(['document', '--unit', CPas, '--db', CDb], FWork).Both;
end;

procedure TDLDoc1MalformedRegionHoldsTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLDoc1MalformedRegionHoldsTest.DeclinesMalformedRegion;
begin
  Assert.IsTrue(TD1.M(FDry, 'nothing to document'), FDry);
end;

procedure TDLDoc1MalformedRegionHoldsTest.ByteIdenticalAfterApply;
begin
  Assert.IsTrue(FIdentical, 'file changed');
end;

procedure TDLDoc1MalformedRegionHoldsTest.HandWrittenValueSurvives;
begin
  Assert.IsTrue(FProseSurvives, 'prose lost');
end;

procedure TDLDoc1MalformedRegionHoldsTest.ControlWantsToWrite;
begin
  Assert.IsTrue(TD1.M(FCtlDry, '1 edit\(s\)'), FCtlDry);
end;

procedure TDLDoc1MalformedRegionHoldsTest.ControlWritesRealFact;
begin
  Assert.IsTrue(TD1.M(FCtlDry, 'Called from: AOnly\.CallFromA'), FCtlDry);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLDoc1MalformedRegionHoldsTest);

end.
