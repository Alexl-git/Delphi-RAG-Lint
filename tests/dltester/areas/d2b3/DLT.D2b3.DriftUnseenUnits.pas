unit DLT.D2b3.DriftUnseenUnits;

/// <summary>A managed facts block is not advertised as fixable when regeneration would delete facts the database cannot see (run_doc_drift_unseen_units.ps1 twin).</summary>
/// <remarks>Twin of tests\autotest\run_doc_drift_unseen_units.ps1 (21 tests, same expectations). Category d2b3.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Wide DB writes the fact blocks, the closure DB (no test unit) judges them.</summary>
  [TestFixture]
  [Category('d2b3')]
  TDLD2b3DriftUnseenUnitsTest = class
  strict private
    FWork: string;
    FFlags: array[0..9] of Boolean;
    FCodes: array[0..2] of Integer;
    FPingJ: string;
    FPingT: string;
    FOnlyJ: string;
    FOnlyT: string;
    FPingT2: string;
    FPingBlk: string;
    FReg: string;
    FBlkBefore: string;
    FBlkAfter: string;
    FGi: Integer;
    FCi: Integer;
  public
    /// <summary>Builds the fixture, the two databases and the injected blocks.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>setup: wide (folder) index built.</summary>
    [Test] procedure SetupWideIndexBuilt;
    /// <summary>setup: prod (closure) index built.</summary>
    [Test] procedure SetupProdIndexBuilt;
    /// <summary>setup: the closure DB does NOT hold the test unit.</summary>
    [Test] procedure SetupClosureLacksTestUnit;
    /// <summary>setup: the wide DB DOES hold the test unit.</summary>
    [Test] procedure SetupWideHoldsTestUnit;
    /// <summary>setup: fact blocks written from the WIDE db.</summary>
    [Test] procedure SetupFactBlocksWritten;
    /// <summary>setup: the written block names the TEST unit.</summary>
    [Test] procedure SetupBlockNamesTestUnit;
    /// <summary>setup: the ghost landed in ProdOnly's own block.</summary>
    [Test] procedure SetupGhostLanded;
    /// <summary>setup: the Covered-by landed in OnlyTested's own block.</summary>
    [Test] procedure SetupCoveredLanded;
    /// <summary>setup: the two injections are in different blocks.</summary>
    [Test] procedure SetupInjectionsDifferentBlocks;
    /// <summary>setup: closure DB reindexed after the edits.</summary>
    [Test] procedure SetupClosureReindexed;
    /// <summary>CONTROL-1 an in-scope ghost entry is reported.</summary>
    [Test] procedure Control1GhostReported;
    /// <summary>CONTROL-1 an in-scope ghost entry is still FIXABLE.</summary>
    [Test] procedure Control1GhostFixable;
    /// <summary>CASE-A a block naming an unseen TEST unit is not reported.</summary>
    [Test] procedure CaseANotReported;
    /// <summary>CASE-A nothing is offered as fixable (json).</summary>
    [Test] procedure CaseANotFixable;
    /// <summary>CASE-B FIXTURE: Ping's block carries an engine-written Covered by.</summary>
    [Test] procedure CaseBFixtureCoveredBy;
    /// <summary>CASE-B FIXTURE: Ping has an in-closure caller.</summary>
    [Test] procedure CaseBFixtureClosureCaller;
    /// <summary>CASE-B a non-empty render with unvouchable facts is not reported.</summary>
    [Test] procedure CaseBNotReported;
    /// <summary>CASE-COVERED the regeneration really drops the whole label.</summary>
    [Test] procedure CaseCoveredRegenDropsLabel;
    /// <summary>CASE-FIX FIXTURE: OnlyTested's own block names the test unit.</summary>
    [Test] procedure CaseFixFixture;
    /// <summary>CASE-FIX --fix --apply leaves the TEST entries.</summary>
    [Test] procedure CaseFixKeepsTestEntries;
    /// <summary>CASE-FIX --fix --apply leaves the Covered by line.</summary>
    [Test] procedure CaseFixKeepsCoveredBy;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  DLT.Doc1.Util,
  DLT.Engine,
  DLT.WorkDir;

const
  CTestUnitPat = 'Test\.Prod';
  CCoveredBy = 'Covered by:';

procedure TDLD2b3DriftUnseenUnitsTest.SetupFixture;

  function Inject(const pLines: TStringList; const pDeclPat, pText: string): Integer;
  begin
    Result:= -1;
    var D: Integer:= -1;
    for var I: Integer:= 0 to pLines.Count - 1 do
      if TD1.M(pLines[I], pDeclPat) then
      begin
        D:= I;
        Break;
      end;
    if D < 0 then Exit;
    for var I: Integer:= D - 1 downto 0 do
    begin
      if not TD1.M(pLines[I], '^\s*///') then Break;
      if TD1.M(pLines[I], '<para>(Called from:|Used by:|Used in units:)') then
      begin
        pLines.Insert(I, pText);
        Exit(I);
      end;
    end;
  end;

begin
  var Root: string:= TDLWorkDir.New('d2b3unseen');
  FWork:= Root;
  var Proj: string:= Root + '\proj';
  var Tst: string:= Proj + '\Tests';
  TDirectory.CreateDirectory(Tst);
  TD1.Put(Proj + '\uProd.pas', 'unit uProd;'#10'interface'#10'type'#10'  TProd = class'#10'  public'#10 +
    '    procedure Ping;'#10'    procedure ProdOnly;'#10'    procedure OnlyTested;'#10'  end;'#10'implementation'#10 +
    'procedure TProd.Ping; begin end;'#10'procedure TProd.ProdOnly; begin end;'#10 +
    'procedure TProd.OnlyTested; begin end;'#10'end.');
  TD1.Put(Proj + '\uOther.pas', 'unit uOther;'#10'interface'#10'procedure OtherCalls;'#10'implementation'#10'uses uProd;'#10 +
    'procedure OtherCalls;'#10'var P: TProd;'#10'begin'#10'  P:= TProd.Create;'#10'  P.Ping;'#10'  P.ProdOnly;'#10'end;'#10'end.');
  TD1.Put(Tst + '\Test.Prod.pas', 'unit Test.Prod;'#10'interface'#10'procedure TestAll;'#10'implementation'#10'uses uProd;'#10 +
    'procedure TestAll;'#10'var P: TProd;'#10'begin'#10'  P:= TProd.Create;'#10'  P.Ping;'#10'  P.OnlyTested;'#10'end;'#10'end.');
  TD1.Put(Proj + '\Prod.dpr', 'program Prod;'#10'uses uProd in ''uProd.pas'', uOther in ''uOther.pas'';'#10'begin'#10'end.');
  var Wide: string:= Root + '\wide.sqlite';
  var Prod: string:= Root + '\prod.sqlite';
  var Dpr: string:= Proj + '\Prod.dpr';
  var UProd: string:= Proj + '\uProd.pas';
  FCodes[0]:= TDLEngine.Run(['index', Proj, '--db', Wide], Root).ExitCode;
  FCodes[1]:= TDLEngine.Run(['index', '--project', Dpr, '--db', Prod], Root).ExitCode;
  var Q: TDLRunResult:= TDLEngine.Run(['query', '--name', 'TestAll', '--db', Prod], Root);
  FFlags[0]:= not TD1.M(Q.StdOut + Q.StdErr, 'Test\.Prod');
  Q:= TDLEngine.Run(['query', '--name', 'TestAll', '--db', Wide], Root);
  FFlags[1]:= TD1.M(Q.StdOut + Q.StdErr, 'TestAll');
  FCodes[2]:= TD1.Spawn(['document', '--unit', UProd, '--db', Wide, '--apply'], Root).ExitCode;
  FFlags[2]:= TD1.M(TD1.Get(UProd), CTestUnitPat);
  var Ls: TStringList:= TStringList.Create;
  try
    Ls.Text:= TD1.Get(UProd);
    FGi:= Inject(Ls, 'procedure ProdOnly;', '/// <para>Called from: uOther.NoSuchProc (uOther.pas)</para>');
    FCi:= Inject(Ls, 'procedure OnlyTested;', '/// <para>Covered by: Test.Prod.TProdTests.Ping_works, Test.Prod.TProdTests.OnlyTested_works</para>');
    TD1.Put(UProd, Ls.Text);
  finally
    Ls.Free;
  end;
  FFlags[3]:= TDLEngine.Run(['index', '--project', Dpr, '--db', Prod], Root).ExitCode = 0;
  FPingJ:= TD1.Spawn(['doc-drift', '--qname', 'uProd.TProd.ProdOnly', '--db', Prod, '--json'], Root).Both;
  FPingT:= TD1.Spawn(['doc-drift', '--qname', 'uProd.TProd.ProdOnly', '--db', Prod], Root).Both;
  FOnlyJ:= TD1.Spawn(['doc-drift', '--qname', 'uProd.TProd.OnlyTested', '--db', Prod, '--json'], Root).Both;
  FOnlyT:= TD1.Spawn(['doc-drift', '--qname', 'uProd.TProd.OnlyTested', '--db', Prod], Root).Both;
  FPingT2:= TD1.Spawn(['doc-drift', '--qname', 'uProd.TProd.Ping', '--db', Prod], Root).Both;
  FPingBlk:= TD1.BlockAbove(TD1.Lines(TD1.Get(UProd)), 'procedure Ping;');
  FReg:= TD1.Spawn(['document', '--qname', 'uProd.TProd.OnlyTested', '--db', Prod], Root).Both;
  FBlkBefore:= TD1.BlockAbove(TD1.Lines(TD1.Get(UProd)), 'procedure OnlyTested;');
  TD1.Spawn(['lint-all', '--db', Prod, '--fix', '--apply'], Root);
  FBlkAfter:= TD1.BlockAbove(TD1.Lines(TD1.Get(UProd)), 'procedure OnlyTested;');
end;

procedure TDLD2b3DriftUnseenUnitsTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLD2b3DriftUnseenUnitsTest.SetupWideIndexBuilt;
begin
  Assert.AreEqual(0, FCodes[0], 'exit');
end;

procedure TDLD2b3DriftUnseenUnitsTest.SetupProdIndexBuilt;
begin
  Assert.AreEqual(0, FCodes[1], 'exit');
end;

procedure TDLD2b3DriftUnseenUnitsTest.SetupClosureLacksTestUnit;
begin
  Assert.IsTrue(FFlags[0], 'TestAll present in prod.sqlite');
end;

procedure TDLD2b3DriftUnseenUnitsTest.SetupWideHoldsTestUnit;
begin
  Assert.IsTrue(FFlags[1], 'TestAll absent from wide.sqlite');
end;

procedure TDLD2b3DriftUnseenUnitsTest.SetupFactBlocksWritten;
begin
  Assert.AreEqual(0, FCodes[2], 'document --unit exit');
end;

procedure TDLD2b3DriftUnseenUnitsTest.SetupBlockNamesTestUnit;
begin
  Assert.IsTrue(FFlags[2], 'Test.Prod missing from uProd.pas');
end;

procedure TDLD2b3DriftUnseenUnitsTest.SetupGhostLanded;
begin
  Assert.IsTrue(FGi >= 0, 'line ' + FGi.ToString);
end;

procedure TDLD2b3DriftUnseenUnitsTest.SetupCoveredLanded;
begin
  Assert.IsTrue(FCi >= 0, 'line ' + FCi.ToString);
end;

procedure TDLD2b3DriftUnseenUnitsTest.SetupInjectionsDifferentBlocks;
begin
  Assert.IsTrue((FGi >= 0) and (FCi > FGi + 1), Format('ghost@%d covered@%d', [FGi, FCi]));
end;

procedure TDLD2b3DriftUnseenUnitsTest.SetupClosureReindexed;
begin
  Assert.IsTrue(FFlags[3], 'reindex of the closure DB failed');
end;

procedure TDLD2b3DriftUnseenUnitsTest.Control1GhostReported;
begin
  Assert.IsTrue(TD1.M(FPingT, 'ddFactsBlockStale'), FPingT.Trim);
end;

procedure TDLD2b3DriftUnseenUnitsTest.Control1GhostFixable;
begin
  Assert.IsTrue(TD1.M(FPingT, '\[FIXABLE\]'), FPingT.Trim);
end;

procedure TDLD2b3DriftUnseenUnitsTest.CaseANotReported;
begin
  Assert.IsFalse(TD1.M(FOnlyT, 'ddFactsBlockStale'), FOnlyT.Trim);
end;

procedure TDLD2b3DriftUnseenUnitsTest.CaseANotFixable;
begin
  Assert.IsFalse(TD1.M(FOnlyJ, '"fixable"\s*:\s*true'), FOnlyJ.Trim);
end;

procedure TDLD2b3DriftUnseenUnitsTest.CaseBFixtureCoveredBy;
begin
  Assert.IsTrue(TD1.M(FPingBlk, CCoveredBy), FPingBlk);
end;

procedure TDLD2b3DriftUnseenUnitsTest.CaseBFixtureClosureCaller;
begin
  Assert.IsTrue(TD1.M(FPingBlk, 'uOther'), FPingBlk);
end;

procedure TDLD2b3DriftUnseenUnitsTest.CaseBNotReported;
begin
  Assert.IsFalse(TD1.M(FPingT2, 'ddFactsBlockStale'), FPingT2.Trim);
end;

procedure TDLD2b3DriftUnseenUnitsTest.CaseCoveredRegenDropsLabel;
begin
  Assert.IsFalse(TD1.M(FReg, CCoveredBy), 'Covered by: in the proposed text');
end;

procedure TDLD2b3DriftUnseenUnitsTest.CaseFixFixture;
begin
  Assert.IsTrue(TD1.M(FBlkBefore, CTestUnitPat), FBlkBefore);
end;

procedure TDLD2b3DriftUnseenUnitsTest.CaseFixKeepsTestEntries;
begin
  Assert.IsTrue(TD1.M(FBlkAfter, CTestUnitPat), FBlkAfter);
end;

procedure TDLD2b3DriftUnseenUnitsTest.CaseFixKeepsCoveredBy;
begin
  Assert.IsTrue(TD1.M(FBlkAfter, CCoveredBy), FBlkAfter);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2b3DriftUnseenUnitsTest);

end.
