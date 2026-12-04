unit DLT.Doc2.P2Owner;

/// <summary>Auto-Document phase 2: the "Owns returned" ownership fact (new / borrowed / self) and every gate that must omit it.</summary>
/// <remarks>Twin of tests\autodoc\run_doc_p2_owner.ps1 (32 checks -> 32 tests). Category doc2.</remarks>

interface

uses
  System.Generics.Collections,
  DUnitX.TestFramework;

type
  /// <summary>run_doc_p2_owner.ps1 twin.</summary>
  [TestFixture]  // dl:ok high-response@2f52 -- REVIEWED 2026-12-04 DLINT: DUnitX fixture: the response set is the sum of the scenario bodies, each a short arrange/run/assert over the same helpers; the fixture mirrors one twinned runner, splitting it would only spread one scenario list over several classes
  [Category('doc2')]
  TDLD2P2OwnerTest = class
  strict private
    FWork: string;
    FTarget: string;
    FDb: string;
    FIdxRc: Integer;
    FApplyRc: Integer;
    FLines: TArray<string>;
    FBlocks: TDictionary<string, string>;
    FBefore: TDictionary<string, string>;
    FAfter: TDictionary<string, string>;
  public
    /// <summary>Stages the fixture, indexes it and runs the engine steps once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>index exits 0.</summary>
    [Test] procedure IndexExitsZero;
    /// <summary>document --apply #1 exits 0.</summary>
    [Test] procedure Apply1ExitsZero;
    /// <summary>MakeIt has a managed block (AUTO_BEGIN).</summary>
    [Test] procedure MakeItHasBlock;
    /// <summary>MakeIt Owns returned is exactly 'new (caller owns)' (Result := TFoo.Create (unanimous new)).</summary>
    [Test] procedure MakeItOwns;
    /// <summary>GetIt has a managed block (AUTO_BEGIN).</summary>
    [Test] procedure GetItHasBlock;
    /// <summary>GetIt Owns returned is exactly 'borrowed' (Result := FFoo, a field (unanimous borrowed)).</summary>
    [Test] procedure GetItOwns;
    /// <summary>Me has a managed block (AUTO_BEGIN).</summary>
    [Test] procedure MeHasBlock;
    /// <summary>Me Owns returned is exactly 'self' (Result := Self as TFoo (unanimous self)).</summary>
    [Test] procedure MeOwns;
    /// <summary>Amb has a managed block (AUTO_BEGIN).</summary>
    [Test] procedure AmbHasBlock;
    /// <summary>Amb has NO Owns returned line (new and borrowed mixed: not unanimous, so omitted (still has a block via an unrelated Reads fact)).</summary>
    [Test] procedure AmbNoOwns;
    /// <summary>Count has a managed block (AUTO_BEGIN).</summary>
    [Test] procedure CountHasBlock;
    /// <summary>Count has NO Owns returned line (Integer is not a reference type (return-type gate)).</summary>
    [Test] procedure CountNoOwns;
    /// <summary>MakeViaExit has a managed block (AUTO_BEGIN).</summary>
    [Test] procedure MakeViaExitHasBlock;
    /// <summary>MakeViaExit Owns returned is exactly 'new (caller owns)' (the value-form Exit(...) site is collected).</summary>
    [Test] procedure MakeViaExitOwns;
    /// <summary>DisposedResult has a managed block (AUTO_BEGIN).</summary>
    [Test] procedure DisposedResultHasBlock;
    /// <summary>DisposedResult has NO Owns returned line (Result.Free seen: does not cleanly escape).</summary>
    [Test] procedure DisposedResultNoOwns;
    /// <summary>Borrow has a managed block (AUTO_BEGIN).</summary>
    [Test] procedure BorrowHasBlock;
    /// <summary>Borrow has NO Owns returned line (FIX 1: APool.Create has an instance receiver, not a type).</summary>
    [Test] procedure BorrowNoOwns;
    /// <summary>GetRec has a managed block (AUTO_BEGIN).</summary>
    [Test] procedure GetRecHasBlock;
    /// <summary>GetRec has NO Owns returned line (FIX 2: TMyRec is a record, not a reference type).</summary>
    [Test] procedure GetRecNoOwns;
    /// <summary>GetBounds has a managed block (AUTO_BEGIN).</summary>
    [Test] procedure GetBoundsHasBlock;
    /// <summary>GetBounds has NO Owns returned line (FINAL REVIEW FIX: TRect is an unresolved RTL value record).</summary>
    [Test] procedure GetBoundsNoOwns;
    /// <summary>MakeIt Owns returned is unchanged after a reindex and a second apply.</summary>
    [Test] procedure MakeItIdempotent;
    /// <summary>GetIt Owns returned is unchanged after a reindex and a second apply.</summary>
    [Test] procedure GetItIdempotent;
    /// <summary>Me Owns returned is unchanged after a reindex and a second apply.</summary>
    [Test] procedure MeIdempotent;
    /// <summary>Amb Owns returned is unchanged after a reindex and a second apply.</summary>
    [Test] procedure AmbIdempotent;
    /// <summary>Count Owns returned is unchanged after a reindex and a second apply.</summary>
    [Test] procedure CountIdempotent;
    /// <summary>MakeViaExit Owns returned is unchanged after a reindex and a second apply.</summary>
    [Test] procedure MakeViaExitIdempotent;
    /// <summary>DisposedResult Owns returned is unchanged after a reindex and a second apply.</summary>
    [Test] procedure DisposedResultIdempotent;
    /// <summary>Borrow Owns returned is unchanged after a reindex and a second apply.</summary>
    [Test] procedure BorrowIdempotent;
    /// <summary>GetRec Owns returned is unchanged after a reindex and a second apply.</summary>
    [Test] procedure GetRecIdempotent;
    /// <summary>GetBounds Owns returned is unchanged after a reindex and a second apply.</summary>
    [Test] procedure GetBoundsIdempotent;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.FX,
  DLT.Doc2.Util,  // dl:unit DLT.Doc2.Util accepted
  DLT.WorkDir;

function Pick(const pDict: TDictionary<string, string>; const pKey: string): string;
begin
  if not pDict.TryGetValue(pKey, Result) then
    Result:= '';
end;

function OwnsOf(const pBlock: string): string;
begin
  if not TD2.LabelLine(pBlock, 'Owns returned', Result) then
    Result:= '<none>';
end;

procedure TDLD2P2OwnerTest.SetupFixture;  // dl:ok duplicate-code@0bf5 -- REVIEWED 2026-12-04 DLINT: parallel test scenarios with the same arrange/run/assert shape, each reading against its own fixture text; a shared helper would move the per-test setup away from the assertion it explains
begin
  var Src: string;
  FWork:= TFX.Stage('d2p2owner', ['tests\autodoc\fixtures\docp2\owner.pas'], Src);
  FTarget:= TPath.Combine(Src, 'owner.pas');
  FDb:= TPath.Combine(FWork, 'docp2owner.sqlite');
  FIdxRc:= TFX.Index(Src, FDb, FWork).ExitCode;
  FApplyRc:= TD2.Apply(FTarget, FDb, FWork).ExitCode;
  FLines:= TFile.ReadAllLines(FTarget);
  FBlocks:= TDictionary<string, string>.Create;
  FBefore:= TDictionary<string, string>.Create;
  FAfter:= TDictionary<string, string>.Create;
  var Specs: TArray<string>:= [
    'MakeIt=^\s*function MakeIt: TFoo;\s*$',
    'GetIt=^\s*function GetIt: TFoo;\s*$',
    'Me=^\s*function Me: TFoo;\s*$',
    'Amb=^\s*function Amb\(AFlag: Boolean\): TFoo;\s*$',
    'Count=^\s*function Count: Integer;\s*$',
    'MakeViaExit=^\s*function MakeViaExit: TFoo;\s*$',
    'DisposedResult=^\s*function DisposedResult: TFoo;\s*$',
    'Borrow=^\s*function Borrow\(APool: TWidgetPool\): TWidget;\s*$',
    'GetRec=^\s*function GetRec: TMyRec;\s*$',
    'GetBounds=^\s*function GetBounds: TRect;\s*$'];
  for var S: string in Specs do
  begin
    var P: TArray<string>:= S.Split(['='], 2);
    FBlocks.Add(P[0], TD2.BlockAbove(FLines, P[1]));
    FBefore.Add(P[0], OwnsOf(Pick(FBlocks, P[0])));
  end;
  TFX.Index(Src, FDb, FWork);
  TD2.Apply(FTarget, FDb, FWork);
  var Lines2: TArray<string>:= TFile.ReadAllLines(FTarget);
  for var S: string in Specs do
  begin
    var P: TArray<string>:= S.Split(['='], 2);
    FAfter.Add(P[0], OwnsOf(TD2.BlockAbove(Lines2, P[1])));
  end;
end;

procedure TDLD2P2OwnerTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
  FAfter.Free;
  FBefore.Free;
  FBlocks.Free;
end;

procedure TDLD2P2OwnerTest.IndexExitsZero;
begin
  Assert.AreEqual(0, FIdxRc, 'index exit');
end;

procedure TDLD2P2OwnerTest.Apply1ExitsZero;
begin
  Assert.AreEqual(0, FApplyRc, 'document exit');
end;

procedure TDLD2P2OwnerTest.MakeItHasBlock;
begin
  Assert.IsTrue(Pick(FBlocks, 'MakeIt').Contains(AUTO_BEGIN), TD2.Flat(Pick(FBlocks, 'MakeIt')));
end;

procedure TDLD2P2OwnerTest.MakeItOwns;
begin
  Assert.AreEqual('new (caller owns)', OwnsOf(Pick(FBlocks, 'MakeIt')), TD2.Flat(Pick(FBlocks, 'MakeIt')));
end;

procedure TDLD2P2OwnerTest.GetItHasBlock;
begin
  Assert.IsTrue(Pick(FBlocks, 'GetIt').Contains(AUTO_BEGIN), TD2.Flat(Pick(FBlocks, 'GetIt')));
end;

procedure TDLD2P2OwnerTest.GetItOwns;
begin
  Assert.AreEqual('borrowed', OwnsOf(Pick(FBlocks, 'GetIt')), TD2.Flat(Pick(FBlocks, 'GetIt')));
end;

procedure TDLD2P2OwnerTest.MeHasBlock;
begin
  Assert.IsTrue(Pick(FBlocks, 'Me').Contains(AUTO_BEGIN), TD2.Flat(Pick(FBlocks, 'Me')));
end;

procedure TDLD2P2OwnerTest.MeOwns;
begin
  Assert.AreEqual('self', OwnsOf(Pick(FBlocks, 'Me')), TD2.Flat(Pick(FBlocks, 'Me')));
end;

procedure TDLD2P2OwnerTest.AmbHasBlock;
begin
  Assert.IsTrue(Pick(FBlocks, 'Amb').Contains(AUTO_BEGIN), TD2.Flat(Pick(FBlocks, 'Amb')));
end;

procedure TDLD2P2OwnerTest.AmbNoOwns;
begin
  Assert.AreEqual('<none>', OwnsOf(Pick(FBlocks, 'Amb')), TD2.Flat(Pick(FBlocks, 'Amb')));
end;

procedure TDLD2P2OwnerTest.CountHasBlock;
begin
  Assert.IsTrue(Pick(FBlocks, 'Count').Contains(AUTO_BEGIN), TD2.Flat(Pick(FBlocks, 'Count')));
end;

procedure TDLD2P2OwnerTest.CountNoOwns;
begin
  Assert.AreEqual('<none>', OwnsOf(Pick(FBlocks, 'Count')), TD2.Flat(Pick(FBlocks, 'Count')));
end;

procedure TDLD2P2OwnerTest.MakeViaExitHasBlock;
begin
  Assert.IsTrue(Pick(FBlocks, 'MakeViaExit').Contains(AUTO_BEGIN), TD2.Flat(Pick(FBlocks, 'MakeViaExit')));
end;

procedure TDLD2P2OwnerTest.MakeViaExitOwns;
begin
  Assert.AreEqual('new (caller owns)', OwnsOf(Pick(FBlocks, 'MakeViaExit')), TD2.Flat(Pick(FBlocks, 'MakeViaExit')));
end;

procedure TDLD2P2OwnerTest.DisposedResultHasBlock;
begin
  Assert.IsTrue(Pick(FBlocks, 'DisposedResult').Contains(AUTO_BEGIN), TD2.Flat(Pick(FBlocks, 'DisposedResult')));
end;

procedure TDLD2P2OwnerTest.DisposedResultNoOwns;
begin
  Assert.AreEqual('<none>', OwnsOf(Pick(FBlocks, 'DisposedResult')), TD2.Flat(Pick(FBlocks, 'DisposedResult')));
end;

procedure TDLD2P2OwnerTest.BorrowHasBlock;
begin
  Assert.IsTrue(Pick(FBlocks, 'Borrow').Contains(AUTO_BEGIN), TD2.Flat(Pick(FBlocks, 'Borrow')));
end;

procedure TDLD2P2OwnerTest.BorrowNoOwns;
begin
  Assert.AreEqual('<none>', OwnsOf(Pick(FBlocks, 'Borrow')), TD2.Flat(Pick(FBlocks, 'Borrow')));
end;

procedure TDLD2P2OwnerTest.GetRecHasBlock;
begin
  Assert.IsTrue(Pick(FBlocks, 'GetRec').Contains(AUTO_BEGIN), TD2.Flat(Pick(FBlocks, 'GetRec')));
end;

procedure TDLD2P2OwnerTest.GetRecNoOwns;
begin
  Assert.AreEqual('<none>', OwnsOf(Pick(FBlocks, 'GetRec')), TD2.Flat(Pick(FBlocks, 'GetRec')));
end;

procedure TDLD2P2OwnerTest.GetBoundsHasBlock;
begin
  Assert.IsTrue(Pick(FBlocks, 'GetBounds').Contains(AUTO_BEGIN), TD2.Flat(Pick(FBlocks, 'GetBounds')));
end;

procedure TDLD2P2OwnerTest.GetBoundsNoOwns;
begin
  Assert.AreEqual('<none>', OwnsOf(Pick(FBlocks, 'GetBounds')), TD2.Flat(Pick(FBlocks, 'GetBounds')));
end;

procedure TDLD2P2OwnerTest.MakeItIdempotent;
begin
  Assert.AreEqual(Pick(FBefore, 'MakeIt'), Pick(FAfter, 'MakeIt'), 'MakeIt');
end;

procedure TDLD2P2OwnerTest.GetItIdempotent;
begin
  Assert.AreEqual(Pick(FBefore, 'GetIt'), Pick(FAfter, 'GetIt'), 'GetIt');
end;

procedure TDLD2P2OwnerTest.MeIdempotent;
begin
  Assert.AreEqual(Pick(FBefore, 'Me'), Pick(FAfter, 'Me'), 'Me');
end;

procedure TDLD2P2OwnerTest.AmbIdempotent;
begin
  Assert.AreEqual(Pick(FBefore, 'Amb'), Pick(FAfter, 'Amb'), 'Amb');
end;

procedure TDLD2P2OwnerTest.CountIdempotent;
begin
  Assert.AreEqual(Pick(FBefore, 'Count'), Pick(FAfter, 'Count'), 'Count');
end;

procedure TDLD2P2OwnerTest.MakeViaExitIdempotent;
begin
  Assert.AreEqual(Pick(FBefore, 'MakeViaExit'), Pick(FAfter, 'MakeViaExit'), 'MakeViaExit');
end;

procedure TDLD2P2OwnerTest.DisposedResultIdempotent;
begin
  Assert.AreEqual(Pick(FBefore, 'DisposedResult'), Pick(FAfter, 'DisposedResult'), 'DisposedResult');
end;

procedure TDLD2P2OwnerTest.BorrowIdempotent;
begin
  Assert.AreEqual(Pick(FBefore, 'Borrow'), Pick(FAfter, 'Borrow'), 'Borrow');
end;

procedure TDLD2P2OwnerTest.GetRecIdempotent;
begin
  Assert.AreEqual(Pick(FBefore, 'GetRec'), Pick(FAfter, 'GetRec'), 'GetRec');
end;

procedure TDLD2P2OwnerTest.GetBoundsIdempotent;
begin
  Assert.AreEqual(Pick(FBefore, 'GetBounds'), Pick(FAfter, 'GetBounds'), 'GetBounds');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2P2OwnerTest);

end.
