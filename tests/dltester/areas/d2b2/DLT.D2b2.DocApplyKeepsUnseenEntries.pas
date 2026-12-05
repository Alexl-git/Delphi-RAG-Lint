unit DLT.D2b2.DocApplyKeepsUnseenEntries;

/// <summary>document --unit --apply keeps every inbound entry the index cannot see and converges (run_doc_apply_keeps_unseen_entries.ps1 twin).</summary>
/// <remarks>Twin of tests\autotest\run_doc_apply_keeps_unseen_entries.ps1 (21 checks -> 21 tests). Category d2b2.
/// Blocks are written from a WIDE index (folder incl. Tests\), then re-applied from the closure index
/// (project only). CASE-UNIT: Test.* entries survive, the in-scope ghost is removed; CASE-SUMMARY: hand
/// summary + test caller survive; CASE-FIXED: doc-drift is quiet and a second apply is byte-identical.
/// The scenario is order dependent, so SetupFixture runs it once and each test reads a recorded value.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Unseen-entry retention of document --apply.</summary>
  [TestFixture]  // dl:ok god-class@cc82 -- REVIEWED 2026-12-04 DLINT: DUnitX fixture: one [Test] method per scenario of the area and the fields are the shared run state (fixture tree, engine result, counters) every scenario reads; splitting would copy the setup into several fixtures and detach the scenarios from the twinned runner they mirror
  [Category('d2b2')]
  TDLD2b2DocApplyKeepsUnseenEntriesTest = class
  strict private
    FWork: string;
    FWideExit: Integer;
    FProdExit: Integer;
    FQueryOut: string;
    FWriteExit: Integer;
    FPingBefore: string;
    FDocBefore: string;
    FTestsBefore: TArray<string>;
    FGhostLanded: Boolean;
    FReindexExit: Integer;
    FApplyExit: Integer;
    FApplyOut: string;
    FPingAfter: string;
    FDocAfter: string;
    FTestsAfter: TArray<string>;
    FAsciiCrlf: Boolean;
    FDriftOut: string;
    FSameAfterSecond: Boolean;
    function Lost: string;
  public
    /// <summary>Runs the whole scenario once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>setup: wide (folder) index built.</summary>
    [Test] procedure SetupWideIndex;
    /// <summary>setup: prod (closure) index built.</summary>
    [Test] procedure SetupProdIndex;
    /// <summary>setup: the closure DB does NOT hold the test unit.</summary>
    [Test] procedure SetupClosureLacksTests;
    /// <summary>setup: fact blocks written from the WIDE db.</summary>
    [Test] procedure SetupBlocksWritten;
    /// <summary>setup: Ping's block has an in-closure caller.</summary>
    [Test] procedure SetupPingHasInClosureCaller;
    /// <summary>setup: Ping's block names two test callers.</summary>
    [Test] procedure SetupPingTwoTestCallers;
    /// <summary>setup: Ping's block carries an engine-written Covered by.</summary>
    [Test] procedure SetupPingCoveredBy;
    /// <summary>setup: OnlyTestedDoc keeps its hand summary beside the block.</summary>
    [Test] procedure SetupHandSummaryBesideBlock;
    /// <summary>setup: the ghost landed in Ping's own block.</summary>
    [Test] procedure SetupGhostLanded;
    /// <summary>setup: closure DB reindexed after the edits.</summary>
    [Test] procedure SetupClosureReindexed;
    /// <summary>CASE-UNIT: document --unit --apply ran from the closure db.</summary>
    [Test] procedure UnitApplyRan;
    /// <summary>CASE-UNIT: the in-scope ghost was removed.</summary>
    [Test] procedure UnitGhostRemoved;
    /// <summary>CASE-UNIT: the in-closure caller survived.</summary>
    [Test] procedure UnitInClosureCallerSurvived;
    /// <summary>CASE-UNIT: every Test.* entry survived in Ping's block.</summary>
    [Test] procedure UnitTestEntriesSurvived;
    /// <summary>CASE-UNIT: Covered by survived in Ping's block.</summary>
    [Test] procedure UnitCoveredBySurvived;
    /// <summary>CASE-UNIT: the file is still 7-bit ASCII with CRLF.</summary>
    [Test] procedure UnitStillAsciiCrlf;
    /// <summary>CASE-SUMMARY: the hand summary is still there.</summary>
    [Test] procedure SummaryHandTextKept;
    /// <summary>CASE-SUMMARY: the test caller this index cannot see is still there.</summary>
    [Test] procedure SummaryTestCallerKept;
    /// <summary>CASE-SUMMARY: Covered by is still there.</summary>
    [Test] procedure SummaryCoveredByKept;
    /// <summary>CASE-FIXED: doc-drift reports nothing on the applied file.</summary>
    [Test] procedure FixedDocDriftQuiet;
    /// <summary>CASE-FIXED: a second apply is byte-identical.</summary>
    [Test] procedure FixedSecondApplyIdentical;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.WorkDir,
  DLT.Doc1.Util;

const
  FIRST_NON_ASCII = 128;
  BYTE_LF = 10;
  BYTE_CR = 13;

function TestEntries(const pBlock: string): TArray<string>;
begin
  var L: TList<string>:= TList<string>.Create;
  try
    for var M: TMatch in TRegEx.Matches(pBlock, 'Test\.Prod\.[A-Za-z0-9_.]+') do
      if not L.Contains(M.Value) then
        L.Add(M.Value);
    L.Sort;
    Result:= L.ToArray;
  finally
    L.Free;
  end;
end;

function ContainsName(const pList: TArray<string>; const pName: string): Boolean;
begin
  Result:= False;
  for var S: string in pList do
    if S = pName then
      Exit(True);
end;

function Above(const pFile, pDeclPattern: string): string;
begin
  Result:= TD1.BlockAbove(TD1.Lines(TD1.Get(pFile)), pDeclPattern);
end;

function TDLD2b2DocApplyKeepsUnseenEntriesTest.Lost: string;
begin
  Result:= '';
  for var S: string in FTestsBefore do
    if not ContainsName(FTestsAfter, S) then
      Result:= Result + (if Result = '' then '' else ', ') + S;
end;

procedure TDLD2b2DocApplyKeepsUnseenEntriesTest.SetupFixture;
begin
  var Src: string;
  FWork:= TD1.NewWork('d2b2keepunseen', Src);
  var Proj: string:= FWork + '\proj';
  var Tst: string:= Proj + '\Tests';
  TDirectory.CreateDirectory(Tst);
  var UProd: string:= Proj + '\uProd.pas';
  TD1.Put(UProd, 'unit uProd;'#10'interface'#10'type'#10'  TProd = class'#10'  public'#10 +
    '    procedure Ping;'#10'    procedure ProdOnly;'#10'    /// <summary>Hand-written, and it stays.</summary>'#10 +
    '    procedure OnlyTestedDoc;'#10'  end;'#10'implementation'#10'procedure TProd.Ping; begin end;'#10 +
    'procedure TProd.ProdOnly; begin end;'#10'procedure TProd.OnlyTestedDoc; begin end;'#10'end.'#10);
  TD1.Put(Proj + '\uOther.pas', 'unit uOther;'#10'interface'#10'procedure OtherCalls;'#10'implementation'#10 +
    'uses uProd;'#10'procedure OtherCalls;'#10'var P: TProd;'#10'begin'#10'  P:= TProd.Create;'#10'  P.Ping;'#10 +
    '  P.ProdOnly;'#10'end;'#10'end.'#10);
  TD1.Put(Tst + '\Test.Prod.pas', 'unit Test.Prod;'#10'interface'#10'procedure TestAll;'#10'procedure TestDoc;'#10 +
    'implementation'#10'uses uProd;'#10'procedure TestAll;'#10'var P: TProd;'#10'begin'#10'  P:= TProd.Create;'#10 +
    '  P.Ping;'#10'end;'#10'procedure TestDoc;'#10'var P: TProd;'#10'begin'#10'  P:= TProd.Create;'#10'  P.Ping;'#10 +
    '  P.OnlyTestedDoc;'#10'end;'#10'end.'#10);
  var Dpr: string:= Proj + '\Prod.dpr';
  TD1.Put(Dpr, 'program Prod;'#10'uses uProd in ''uProd.pas'', uOther in ''uOther.pas'';'#10'begin'#10'end.'#10);
  var Wide: string:= FWork + '\wide.sqlite';
  var Prod: string:= FWork + '\prod.sqlite';
  FWideExit:= TD1.Spawn(['index', Proj, '--db', Wide], FWork).ExitCode;
  FProdExit:= TD1.Spawn(['index', '--project', Dpr, '--db', Prod], FWork).ExitCode;
  FQueryOut:= TD1.Spawn(['query', '--name', 'TestAll', '--db', Prod], FWork).Both;
  FWriteExit:= TD1.Spawn(['document', '--unit', UProd, '--db', Wide, '--apply'], FWork).ExitCode;
  FPingBefore:= Above(UProd, 'procedure Ping;');
  FDocBefore:= Above(UProd, 'procedure OnlyTestedDoc;');
  var T: string:= TD1.Get(UProd).Replace('uOther.OtherCalls (uOther.pas)</para>',
    'uOther.NoSuchProc (uOther.pas), uOther.OtherCalls (uOther.pas)</para>');
  TD1.Put(UProd, T);
  FPingBefore:= Above(UProd, 'procedure Ping;');
  FGhostLanded:= TD1.M(FPingBefore, 'NoSuchProc');
  FReindexExit:= TD1.Spawn(['index', '--project', Dpr, '--db', Prod], FWork).ExitCode;
  FTestsBefore:= TestEntries(FPingBefore);
  var R := TD1.Spawn(['document', '--unit', UProd, '--db', Prod, '--apply'], FWork);
  FApplyExit:= R.ExitCode;
  FApplyOut:= R.Both;
  FPingAfter:= Above(UProd, 'procedure Ping;');
  FTestsAfter:= TestEntries(FPingAfter);
  var Bytes: TBytes:= TFile.ReadAllBytes(UProd);
  FAsciiCrlf:= True;
  for var I: Integer:= 0 to High(Bytes) do
    if (Bytes[I] >= FIRST_NON_ASCII) or ((Bytes[I] = BYTE_LF) and ((I = 0) or (Bytes[I - 1] <> BYTE_CR))) then
      FAsciiCrlf:= False;
  FDocAfter:= Above(UProd, 'procedure OnlyTestedDoc;');
  TD1.Spawn(['index', '--project', Dpr, '--db', Prod], FWork);
  FDriftOut:= TD1.Spawn(['lint', UProd, '--db', Prod, '--project-rules', '--rule', 'doc-drift'], FWork).Both;
  var H0: string:= TD1.Md5(UProd);
  TD1.Spawn(['document', '--unit', UProd, '--db', Prod, '--apply'], FWork);
  FSameAfterSecond:= H0 = TD1.Md5(UProd);
end;

procedure TDLD2b2DocApplyKeepsUnseenEntriesTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLD2b2DocApplyKeepsUnseenEntriesTest.SetupWideIndex;
begin
  Assert.AreEqual(0, FWideExit, 'exit');
end;

procedure TDLD2b2DocApplyKeepsUnseenEntriesTest.SetupProdIndex;
begin
  Assert.AreEqual(0, FProdExit, 'exit');
end;

procedure TDLD2b2DocApplyKeepsUnseenEntriesTest.SetupClosureLacksTests;
begin
  Assert.IsFalse(TD1.M(FQueryOut, 'Test\.Prod'), 'TestAll present in prod.sqlite: ' + FQueryOut);
end;

procedure TDLD2b2DocApplyKeepsUnseenEntriesTest.SetupBlocksWritten;
begin
  Assert.AreEqual(0, FWriteExit, 'exit');
end;

procedure TDLD2b2DocApplyKeepsUnseenEntriesTest.SetupPingHasInClosureCaller;
begin
  Assert.IsTrue(TD1.M(FPingBefore, 'uOther'), FPingBefore);
end;

procedure TDLD2b2DocApplyKeepsUnseenEntriesTest.SetupPingTwoTestCallers;
begin
  Assert.IsTrue(Length(FTestsBefore) >= 2, IntToStr(Length(FTestsBefore)) + ' test entries');
end;

procedure TDLD2b2DocApplyKeepsUnseenEntriesTest.SetupPingCoveredBy;
begin
  Assert.IsTrue(TD1.M(FPingBefore, 'Covered by:'), FPingBefore);
end;

procedure TDLD2b2DocApplyKeepsUnseenEntriesTest.SetupHandSummaryBesideBlock;
begin
  Assert.IsTrue(TD1.M(FDocBefore, 'Hand-written') and TD1.M(FDocBefore, 'Test\.Prod'), FDocBefore);
end;

procedure TDLD2b2DocApplyKeepsUnseenEntriesTest.SetupGhostLanded;
begin
  Assert.IsTrue(FGhostLanded, 'ghost not in Ping block');
end;

procedure TDLD2b2DocApplyKeepsUnseenEntriesTest.SetupClosureReindexed;
begin
  Assert.AreEqual(0, FReindexExit, 'exit');
end;

procedure TDLD2b2DocApplyKeepsUnseenEntriesTest.UnitApplyRan;
begin
  Assert.AreEqual(0, FApplyExit, FApplyOut);
end;

procedure TDLD2b2DocApplyKeepsUnseenEntriesTest.UnitGhostRemoved;
begin
  Assert.IsFalse(TD1.M(FPingAfter, 'NoSuchProc'), FPingAfter);
end;

procedure TDLD2b2DocApplyKeepsUnseenEntriesTest.UnitInClosureCallerSurvived;
begin
  Assert.IsTrue(TD1.M(FPingAfter, 'uOther\.OtherCalls'), FPingAfter);
end;

procedure TDLD2b2DocApplyKeepsUnseenEntriesTest.UnitTestEntriesSurvived;
begin
  Assert.AreEqual('', Lost, 'lost');
end;

procedure TDLD2b2DocApplyKeepsUnseenEntriesTest.UnitCoveredBySurvived;
begin
  Assert.IsTrue(TD1.M(FPingAfter, 'Covered by:'), FPingAfter);
end;

procedure TDLD2b2DocApplyKeepsUnseenEntriesTest.UnitStillAsciiCrlf;
begin
  Assert.IsTrue(FAsciiCrlf, 'bytes');
end;

procedure TDLD2b2DocApplyKeepsUnseenEntriesTest.SummaryHandTextKept;
begin
  Assert.IsTrue(TD1.M(FDocAfter, 'Hand-written'), FDocAfter);
end;

procedure TDLD2b2DocApplyKeepsUnseenEntriesTest.SummaryTestCallerKept;
begin
  Assert.IsTrue(TD1.M(FDocAfter, 'Called from: .*Test\.Prod'), FDocAfter);
end;

procedure TDLD2b2DocApplyKeepsUnseenEntriesTest.SummaryCoveredByKept;
begin
  Assert.IsTrue(TD1.M(FDocAfter, 'Covered by:'), FDocAfter);
end;

procedure TDLD2b2DocApplyKeepsUnseenEntriesTest.FixedDocDriftQuiet;
begin
  Assert.IsTrue(TRegEx.IsMatch(FDriftOut, '^0 finding\(s\)', [roMultiLine, roIgnoreCase]), FDriftOut);
end;

procedure TDLD2b2DocApplyKeepsUnseenEntriesTest.FixedSecondApplyIdentical;
begin
  Assert.IsTrue(FSameAfterSecond, 'second apply changed the file');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2b2DocApplyKeepsUnseenEntriesTest);

end.
