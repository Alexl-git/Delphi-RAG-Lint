unit DLT.Doc1.LegacyPureUntouched;

/// <summary>A legacy "Pure" fact line alone is not drift and --apply leaves such blocks byte-identical, while a block with a real stale fact is regenerated (run_doc_legacy_pure_untouched.ps1 twin).</summary>
/// <remarks>Twin of tests\autodoc\run_doc_legacy_pure_untouched.ps1 (21 tests, same expectations). Category doc1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Doc1.Util;

type
  /// <summary>A legacy "Pure" fact line alone is not drift and --apply leaves such blocks byte-identical, while a block with a real stale fact is regenerated (run_doc_legacy_pure_untouched.ps1 twin).</summary>
  [TestFixture]
  [Category('doc1')]
  TDLDoc1LegacyPureUntouchedTest = class
  strict private
    FWork: string;
    FSrc: string;
    FIdxRc: Integer;
    FApplyRc1: Integer;
    FProven: Integer;
    FBumpManaged: Boolean;
    FDriftedStale: Boolean;
    FBumpPure: Boolean;
    FTwicePure: Boolean;
    FReidxRc: Integer;
    FDriftTwice: string;
    FDriftCaller: string;
    FDriftBump: string;
    FDriftDrifted: string;
    FWriteRc: Integer;
    FWriteOut: string;
    FSameTwice: Boolean;
    FSameCaller: Boolean;
    FSameBump: Boolean;
    FAfterDrifted: string;
    FFixedPoint: Boolean;
    FMigrateOut: string;
    FMigrateEdits: Integer;
    FDryRunUntouched: Boolean;
  public
    /// <summary>Stages the fixture and runs the engine once; the tests read the results.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>setup: indexed.</summary>
    [Test] procedure SetupIndexed;
    /// <summary>setup: blocks written by the current engine.</summary>
    [Test] procedure SetupBlocksWritten;
    /// <summary>setup: the engine proved Twice/Caller/Drifted effect-free.</summary>
    [Test] procedure SetupProvenEffectFree;
    /// <summary>setup: Bump carries its own managed block.</summary>
    [Test] procedure SetupBumpManagedBlock;
    /// <summary>setup: Drifted carries a stale Calls: line.</summary>
    [Test] procedure SetupDriftedStaleCalls;
    /// <summary>setup: Bump carries the legacy Pure line.</summary>
    [Test] procedure SetupBumpLegacyPure;
    /// <summary>setup: Twice carries the legacy Pure line.</summary>
    [Test] procedure SetupTwiceLegacyPure;
    /// <summary>setup: reindexed after the edit.</summary>
    [Test] procedure SetupReindexed;
    /// <summary>CHECK Twice (legacy Pure only) is not drift.</summary>
    [Test] procedure TwiceLegacyPureNotDrift;
    /// <summary>CHECK Caller (legacy Pure only) is not drift.</summary>
    [Test] procedure CallerLegacyPureNotDrift;
    /// <summary>CHECK Bump (legacy Pure only) is not drift.</summary>
    [Test] procedure BumpLegacyPureNotDrift;
    /// <summary>CONTROL Drifted (a real fact changed too) IS drift.</summary>
    [Test] procedure DriftedIsDrift;
    /// <summary>WRITE document --apply ran.</summary>
    [Test] procedure WriteApplyRan;
    /// <summary>WRITE function Twice block is byte-identical.</summary>
    [Test] procedure WriteTwiceIdentical;
    /// <summary>WRITE function Caller block is byte-identical.</summary>
    [Test] procedure WriteCallerIdentical;
    /// <summary>WRITE procedure Bump block is byte-identical.</summary>
    [Test] procedure WriteBumpIdentical;
    /// <summary>CONTROL Drifted block was regenerated (stale Calls: repaired).</summary>
    [Test] procedure DriftedRegenerated;
    /// <summary>CONTROL a regenerated block carries the v2 fact, not the legacy one.</summary>
    [Test] procedure RegeneratedCarriesV2Fact;
    /// <summary>FIXED POINT a second run changes nothing.</summary>
    [Test] procedure FixedPoint;
    /// <summary>MIGRATE --migrate-pure proposes the relabel/retract edits.</summary>
    [Test] procedure MigrateProposesEdits;
    /// <summary>MIGRATE dry run wrote nothing.</summary>
    [Test] procedure MigrateDryRunWroteNothing;
  end;

implementation

uses
  System.SysUtils,
  DLT.WorkDir,
  DLT.Process,
  System.RegularExpressions;

const
  SOURCE =
    'unit PureLegacy;' + #10 +
    'interface' + #10 +
    'var' + #10 +
    '  GCount: Integer;' + #10 +
    'function Twice(X: Integer): Integer;' + #10 +
    'function Caller(Y: Integer): Integer;' + #10 +
    'procedure Bump;' + #10 +
    'procedure Kick;' + #10 +
    'function Drifted(Z: Integer): Integer;' + #10 +
    'implementation' + #10 +
    'function Twice(X: Integer): Integer;' + #10 +
    'begin' + #10 +
    '  Result:= X * 2;' + #10 +
    'end;' + #10 +
    'function Caller(Y: Integer): Integer;' + #10 +
    'begin' + #10 +
    '  Result:= Twice(Y) + 1;' + #10 +
    'end;' + #10 +
    'procedure Bump;' + #10 +
    'begin' + #10 +
    '  Inc(GCount);' + #10 +
    'end;' + #10 +
    'procedure Kick;' + #10 +
    'begin' + #10 +
    '  Bump;' + #10 +
    'end;' + #10 +
    'function Drifted(Z: Integer): Integer;' + #10 +
    'begin' + #10 +
    '  Result:= Twice(Z);' + #10 +
    'end;' + #10 +
    'end.' + #10;

  function Block(const pPath, pDecl: string): string;
  begin
    Result:= TD1.BlockAbove(TD1.Lines(TD1.Get(pPath)), pDecl);
  end;

procedure TDLDoc1LegacyPureUntouchedTest.SetupFixture;
begin
  var Dir: string;
  FWork:= TD1.NewWork('legacypure', Dir);
  FSrc:= Dir + '\PureLegacy.pas';
  var Db: string:= FWork + '\PureLegacy.sqlite';
  TD1.Put(FSrc, SOURCE);
  FIdxRc:= TD1.Idx(Dir, Db, FWork);
  FApplyRc1:= TD1.Spawn(['document', '--unit', FSrc, '--db', Db, '--apply', '--no-backup'], FWork).ExitCode;
  var T: string:= TD1.Get(FSrc);
  FProven:= TRegEx.Matches(T, 'Effect-free \(proven\)').Count;
  T:= T.Replace('<para>Effect-free (proven)</para>', '<para>Pure</para>');
  var Ls: TArray<string>:= T.Split([#13#10]);
  var BumpDecl: Integer:= -1;
  for var I: Integer:= 0 to High(Ls) do
    if TD1.M(Ls[I], '^procedure Bump;') then
    begin
      BumpDecl:= I;
      Break;
    end;
  var EndAt: Integer:= -1;
  var K: Integer:= BumpDecl - 1;
  while (K >= 0) and TD1.M(Ls[K], '^\s*///') do
  begin
    if TD1.M(Ls[K], 'drag-lint:auto END') then
    begin
      EndAt:= K;
      Break;
    end;
    Dec(K);
  end;
  FBumpManaged:= EndAt >= 0;
  if EndAt >= 0 then
    Insert('/// <para>Pure</para>', Ls, EndAt);
  T:= string.Join(#13#10, Ls);
  T:= TRegEx.Replace(T, '(?s)(<para>Calls: PureLegacy\.Twice</para>)(?=(?:(?!function ).)*function Drifted)', '<para>Calls: PureLegacy.Nothing</para>');
  TD1.Put(FSrc, T);
  FDriftedStale:= TD1.M(Block(FSrc, 'function Drifted'), 'Calls: PureLegacy\.Nothing');
  FBumpPure:= TD1.M(Block(FSrc, 'procedure Bump'), '<para>Pure</para>');
  FTwicePure:= TD1.M(Block(FSrc, 'function Twice'), '<para>Pure</para>');
  FReidxRc:= TD1.Idx(Dir, Db, FWork);
  FDriftTwice:= TD1.Spawn(['doc-drift', '--qname', 'PureLegacy.Twice', '--db', Db], FWork).Both;
  FDriftCaller:= TD1.Spawn(['doc-drift', '--qname', 'PureLegacy.Caller', '--db', Db], FWork).Both;
  FDriftBump:= TD1.Spawn(['doc-drift', '--qname', 'PureLegacy.Bump', '--db', Db], FWork).Both;
  FDriftDrifted:= TD1.Spawn(['doc-drift', '--qname', 'PureLegacy.Drifted', '--db', Db], FWork).Both;
  var BTwice: string:= Block(FSrc, 'function Twice');
  var BCaller: string:= Block(FSrc, 'function Caller');
  var BBump: string:= Block(FSrc, 'procedure Bump');
  var W: TDLProcResult:= TD1.Spawn(['document', '--unit', FSrc, '--db', Db, '--apply', '--no-backup'], FWork);
  FWriteRc:= W.ExitCode;
  FWriteOut:= W.Both.Trim;
  FSameTwice:= Block(FSrc, 'function Twice') = BTwice;
  FSameCaller:= Block(FSrc, 'function Caller') = BCaller;
  FSameBump:= Block(FSrc, 'procedure Bump') = BBump;
  FAfterDrifted:= Block(FSrc, 'function Drifted');
  TD1.Idx(Dir, Db, FWork);
  var H1: string:= TD1.Md5(FSrc);
  TD1.Spawn(['document', '--unit', FSrc, '--db', Db, '--apply', '--no-backup'], FWork);
  FFixedPoint:= H1 = TD1.Md5(FSrc);
  FMigrateOut:= TD1.Spawn(['document', '--unit', FSrc, '--db', Db, '--migrate-pure'], FWork).Both;
  var Mt: TMatch:= TRegEx.Match(FMigrateOut, '(\d+) edit\(s\)', [roIgnoreCase]);
  if Mt.Success then
    FMigrateEdits:= StrToInt(Mt.Groups[1].Value);
  FDryRunUntouched:= H1 = TD1.Md5(FSrc);
end;

procedure TDLDoc1LegacyPureUntouchedTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLDoc1LegacyPureUntouchedTest.SetupIndexed;
begin
  Assert.AreEqual(0, FIdxRc, 'index exit');
end;

procedure TDLDoc1LegacyPureUntouchedTest.SetupBlocksWritten;
begin
  Assert.AreEqual(0, FApplyRc1, 'document exit');
end;

procedure TDLDoc1LegacyPureUntouchedTest.SetupProvenEffectFree;
begin
  Assert.IsTrue(FProven >= 3, 'relabel case needs the v2 line to exist, found ' + IntToStr(FProven));  // dl:ok magic-literal@b7e3 -- REVIEWED 2026-12-03 DTEST1b: Twice, Caller, Drifted
end;

procedure TDLDoc1LegacyPureUntouchedTest.SetupBumpManagedBlock;
begin
  Assert.IsTrue(FBumpManaged, 'END marker above Bump');
end;

procedure TDLDoc1LegacyPureUntouchedTest.SetupDriftedStaleCalls;
begin
  Assert.IsTrue(FDriftedStale, 'stale Calls line');
end;

procedure TDLDoc1LegacyPureUntouchedTest.SetupBumpLegacyPure;
begin
  Assert.IsTrue(FBumpPure, 'Pure line on Bump');
end;

procedure TDLDoc1LegacyPureUntouchedTest.SetupTwiceLegacyPure;
begin
  Assert.IsTrue(FTwicePure, 'Pure line on Twice');
end;

procedure TDLDoc1LegacyPureUntouchedTest.SetupReindexed;
begin
  Assert.AreEqual(0, FReidxRc, 'index exit');
end;

procedure TDLDoc1LegacyPureUntouchedTest.TwiceLegacyPureNotDrift;
begin
  Assert.IsFalse(TD1.M(FDriftTwice, 'ddFactsBlockStale'), FDriftTwice.Trim);
end;

procedure TDLDoc1LegacyPureUntouchedTest.CallerLegacyPureNotDrift;
begin
  Assert.IsFalse(TD1.M(FDriftCaller, 'ddFactsBlockStale'), FDriftCaller.Trim);
end;

procedure TDLDoc1LegacyPureUntouchedTest.BumpLegacyPureNotDrift;
begin
  Assert.IsFalse(TD1.M(FDriftBump, 'ddFactsBlockStale'), FDriftBump.Trim);
end;

procedure TDLDoc1LegacyPureUntouchedTest.DriftedIsDrift;
begin
  Assert.IsTrue(TD1.M(FDriftDrifted, 'ddFactsBlockStale'), FDriftDrifted.Trim);
end;

procedure TDLDoc1LegacyPureUntouchedTest.WriteApplyRan;
begin
  Assert.AreEqual(0, FWriteRc, FWriteOut);
end;

procedure TDLDoc1LegacyPureUntouchedTest.WriteTwiceIdentical;
begin
  Assert.IsTrue(FSameTwice, 'Twice block changed');
end;

procedure TDLDoc1LegacyPureUntouchedTest.WriteCallerIdentical;
begin
  Assert.IsTrue(FSameCaller, 'Caller block changed');
end;

procedure TDLDoc1LegacyPureUntouchedTest.WriteBumpIdentical;
begin
  Assert.IsTrue(FSameBump, 'Bump block changed');
end;

procedure TDLDoc1LegacyPureUntouchedTest.DriftedRegenerated;
begin
  Assert.IsTrue(TD1.M(FAfterDrifted, 'Calls: PureLegacy\.Twice') and not TD1.M(FAfterDrifted, 'PureLegacy\.Nothing'), FAfterDrifted);
end;

procedure TDLDoc1LegacyPureUntouchedTest.RegeneratedCarriesV2Fact;
begin
  Assert.IsTrue(TD1.M(FAfterDrifted, 'Effect-free \(proven\)') and not TD1.M(FAfterDrifted, '<para>Pure</para>'), FAfterDrifted);
end;

procedure TDLDoc1LegacyPureUntouchedTest.FixedPoint;
begin
  Assert.IsTrue(FFixedPoint, 'file changed by the second run');
end;

procedure TDLDoc1LegacyPureUntouchedTest.MigrateProposesEdits;
begin
  Assert.IsTrue(FMigrateEdits >= 3, FMigrateOut.Trim);  // dl:ok magic-literal@7869 -- REVIEWED 2026-12-03 DTEST1b: minimum edit count of the old runner check
end;

procedure TDLDoc1LegacyPureUntouchedTest.MigrateDryRunWroteNothing;
begin
  Assert.IsTrue(FDryRunUntouched, 'file changed by the dry run');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLDoc1LegacyPureUntouchedTest);

end.
