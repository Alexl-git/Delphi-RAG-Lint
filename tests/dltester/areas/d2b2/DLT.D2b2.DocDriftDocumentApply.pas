unit DLT.D2b2.DocDriftDocumentApply;

/// <summary>document --apply does not delete facts the index cannot see (run_doc_drift_document_apply.ps1 twin).</summary>
/// <remarks>Twin of tests\autotest\run_doc_drift_document_apply.ps1 (14 checks -> 14 tests). Category d2b2.
/// Blocks are written from a WIDE index (incl. Tests\), two injections are aimed into separate blocks, then
/// `document --qname uProd.TProd.OnlyTested --apply` runs from the closure index (no test unit). The assertions
/// are scoped to OnlyTested's own block (a file-wide match was one of three vacuities of the old runner) and
/// the setup tests prove the command really ran.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Unvouchable-entry retention of document --qname --apply.</summary>
  [TestFixture]
  [Category('d2b2')]
  TDLD2b2DocDriftDocumentApplyTest = class
  strict private
    FWork: string;
    FWideExit: Integer;
    FProdExit: Integer;
    FClosureQuery: string;
    FWideQuery: string;
    FWriteExit: Integer;
    FNamesTest: Boolean;
    FGhostAt: Integer;
    FCoveredAt: Integer;
    FReindex1: Integer;
    FReindex2: Integer;
    FDocOut: string;
    FBlock: string;
  public
    /// <summary>Runs the scenario once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>setup: wide (folder) index built.</summary>
    [Test] procedure SetupWideIndex;
    /// <summary>setup: prod (closure) index built.</summary>
    [Test] procedure SetupProdIndex;
    /// <summary>setup: the closure DB does NOT hold the test unit.</summary>
    [Test] procedure SetupClosureLacksTests;
    /// <summary>setup: the wide DB DOES hold the test unit.</summary>
    [Test] procedure SetupWideHasTests;
    /// <summary>setup: fact blocks written from the WIDE db.</summary>
    [Test] procedure SetupBlocksWritten;
    /// <summary>setup: the written block names the TEST unit.</summary>
    [Test] procedure SetupBlockNamesTestUnit;
    /// <summary>setup: the ghost landed in ProdOnly's own block.</summary>
    [Test] procedure SetupGhostLanded;
    /// <summary>setup: the Covered-by landed in OnlyTested's own block.</summary>
    [Test] procedure SetupCoveredLanded;
    /// <summary>setup: the two injections are in different blocks.</summary>
    [Test] procedure SetupDifferentBlocks;
    /// <summary>setup: closure DB reindexed after the edits.</summary>
    [Test] procedure SetupClosureReindexed;
    /// <summary>CASE-DOC setup: reindexed before document --apply.</summary>
    [Test] procedure CaseDocReindexed;
    /// <summary>CASE-DOC setup: document --apply actually ran (not refused at a stale coordinate).</summary>
    [Test] procedure CaseDocActuallyRan;
    /// <summary>CASE-DOC: the TEST entries stay in OnlyTested's block.</summary>
    [Test] procedure CaseDocKeepsTestEntries;
    /// <summary>CASE-DOC: the Covered by line stays in OnlyTested's block.</summary>
    [Test] procedure CaseDocKeepsCoveredBy;
  end;

implementation

uses
  System.IOUtils,
  System.SysUtils,
  System.Generics.Collections,
  DLT.WorkDir,
  DLT.Doc1.Util;

// Inserts a line above the first Called from / Used by / Used in units line of the block above a declaration.
function InjectAbove(const pLines: TList<string>; const pDeclPattern, pText: string): Integer;
begin
  Result:= -1;
  var D: Integer:= -1;
  for var I: Integer:= 0 to pLines.Count - 1 do
    if TD1.M(pLines[I], pDeclPattern) then
    begin
      D:= I;
      Break;
    end;
  if D < 0 then
    Exit;
  var I: Integer:= D - 1;
  while I >= 0 do
  begin
    if not TD1.M(pLines[I], '^\s*///') then
      Break;
    if TD1.M(pLines[I], '<para>(Called from:|Used by:|Used in units:)') then
    begin
      pLines.Insert(I, pText);
      Exit(I);
    end;
    Dec(I);
  end;
end;

procedure TDLD2b2DocDriftDocumentApplyTest.SetupFixture;
begin
  var Src: string;
  FWork:= TD1.NewWork('d2b2docapply', Src);
  var Proj: string:= FWork + '\proj';
  TDirectory.CreateDirectory(Proj + '\Tests');
  var UProd: string:= Proj + '\uProd.pas';
  TD1.Put(UProd, 'unit uProd;'#10'interface'#10'type'#10'  TProd = class'#10'  public'#10'    procedure Ping;'#10 +
    '    procedure ProdOnly;'#10'    procedure OnlyTested;'#10'  end;'#10'implementation'#10'procedure TProd.Ping; begin end;'#10 +
    'procedure TProd.ProdOnly; begin end;'#10'procedure TProd.OnlyTested; begin end;'#10'end.'#10);
  TD1.Put(Proj + '\uOther.pas', 'unit uOther;'#10'interface'#10'procedure OtherCalls;'#10'implementation'#10'uses uProd;'#10 +
    'procedure OtherCalls;'#10'var P: TProd;'#10'begin'#10'  P:= TProd.Create;'#10'  P.Ping;'#10'  P.ProdOnly;'#10'end;'#10'end.'#10);
  TD1.Put(Proj + '\Tests\Test.Prod.pas', 'unit Test.Prod;'#10'interface'#10'procedure TestAll;'#10'implementation'#10 +
    'uses uProd;'#10'procedure TestAll;'#10'var P: TProd;'#10'begin'#10'  P:= TProd.Create;'#10'  P.Ping;'#10 +
    '  P.OnlyTested;'#10'end;'#10'end.'#10);
  var Dpr: string:= Proj + '\Prod.dpr';
  TD1.Put(Dpr, 'program Prod;'#10'uses uProd in ''uProd.pas'', uOther in ''uOther.pas'';'#10'begin'#10'end.'#10);
  var Wide: string:= FWork + '\wide.sqlite';
  var Prod: string:= FWork + '\prod.sqlite';
  FWideExit:= TD1.Spawn(['index', Proj, '--db', Wide], FWork).ExitCode;
  FProdExit:= TD1.Spawn(['index', '--project', Dpr, '--db', Prod], FWork).ExitCode;
  FClosureQuery:= TD1.Spawn(['query', '--name', 'TestAll', '--db', Prod], FWork).Both;
  FWideQuery:= TD1.Spawn(['query', '--name', 'TestAll', '--db', Wide], FWork).Both;
  FWriteExit:= TD1.Spawn(['document', '--unit', UProd, '--db', Wide, '--apply'], FWork).ExitCode;
  var Text: string:= TD1.Get(UProd);
  FNamesTest:= TD1.M(Text, 'Test\.Prod');
  var Lines: TList<string>:= TList<string>.Create;
  try
    Lines.AddRange(TD1.Lines(Text));
    FGhostAt:= InjectAbove(Lines, 'procedure ProdOnly;', '/// <para>Called from: uOther.NoSuchProc (uOther.pas)</para>');
    FCoveredAt:= InjectAbove(Lines, 'procedure OnlyTested;',
      '/// <para>Covered by: Test.Prod.TProdTests.Ping_works, Test.Prod.TProdTests.OnlyTested_works</para>');
    var Joined: string:= '';
    for var L: string in Lines do
      Joined:= Joined + L + #13#10;
    TD1.Put(UProd, Joined);
  finally
    Lines.Free;
  end;
  FReindex1:= TD1.Spawn(['index', '--project', Dpr, '--db', Prod], FWork).ExitCode;
  // REINDEX FIRST: the earlier apply shifted lines, a stale coordinate would make document refuse and the checks vacuous
  FReindex2:= TD1.Spawn(['index', '--project', Dpr, '--db', Prod], FWork).ExitCode;
  FDocOut:= TD1.Spawn(['document', '--qname', 'uProd.TProd.OnlyTested', '--db', Prod, '--apply'], FWork).Both;
  FBlock:= TD1.BlockAbove(TD1.Lines(TD1.Get(UProd)), 'procedure OnlyTested;');
end;

procedure TDLD2b2DocDriftDocumentApplyTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLD2b2DocDriftDocumentApplyTest.SetupWideIndex;
begin
  Assert.AreEqual(0, FWideExit, 'exit');
end;

procedure TDLD2b2DocDriftDocumentApplyTest.SetupProdIndex;
begin
  Assert.AreEqual(0, FProdExit, 'exit');
end;

procedure TDLD2b2DocDriftDocumentApplyTest.SetupClosureLacksTests;
begin
  Assert.IsFalse(TD1.M(FClosureQuery, 'Test\.Prod'), 'TestAll present in prod.sqlite: ' + FClosureQuery);
end;

procedure TDLD2b2DocDriftDocumentApplyTest.SetupWideHasTests;
begin
  Assert.IsTrue(TD1.M(FWideQuery, 'TestAll'), 'TestAll absent from wide.sqlite: ' + FWideQuery);
end;

procedure TDLD2b2DocDriftDocumentApplyTest.SetupBlocksWritten;
begin
  Assert.AreEqual(0, FWriteExit, 'exit');
end;

procedure TDLD2b2DocDriftDocumentApplyTest.SetupBlockNamesTestUnit;
begin
  Assert.IsTrue(FNamesTest, 'Test.Prod does not appear in uProd.pas');
end;

procedure TDLD2b2DocDriftDocumentApplyTest.SetupGhostLanded;
begin
  Assert.IsTrue(FGhostAt >= 0, 'line ' + IntToStr(FGhostAt));
end;

procedure TDLD2b2DocDriftDocumentApplyTest.SetupCoveredLanded;
begin
  Assert.IsTrue(FCoveredAt >= 0, 'line ' + IntToStr(FCoveredAt));
end;

procedure TDLD2b2DocDriftDocumentApplyTest.SetupDifferentBlocks;
begin
  Assert.IsTrue((FGhostAt >= 0) and (FCoveredAt > FGhostAt + 1), Format('ghost@%d covered@%d', [FGhostAt, FCoveredAt]));
end;

procedure TDLD2b2DocDriftDocumentApplyTest.SetupClosureReindexed;
begin
  Assert.AreEqual(0, FReindex1, 'exit');
end;

procedure TDLD2b2DocDriftDocumentApplyTest.CaseDocReindexed;
begin
  Assert.AreEqual(0, FReindex2, 'exit');
end;

procedure TDLD2b2DocDriftDocumentApplyTest.CaseDocActuallyRan;
begin
  Assert.IsFalse(TD1.M(FDocOut, 'Nothing was written'), FDocOut);
end;

procedure TDLD2b2DocDriftDocumentApplyTest.CaseDocKeepsTestEntries;
begin
  Assert.IsTrue(TD1.M(FBlock, 'Test\.Prod'), 'scoped to OnlyTested: ' + FBlock);
end;

procedure TDLD2b2DocDriftDocumentApplyTest.CaseDocKeepsCoveredBy;
begin
  Assert.IsTrue(TD1.M(FBlock, 'Covered by:'), 'scoped to OnlyTested: ' + FBlock);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2b2DocDriftDocumentApplyTest);

end.
