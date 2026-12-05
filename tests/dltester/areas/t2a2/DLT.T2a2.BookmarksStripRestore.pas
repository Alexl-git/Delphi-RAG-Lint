unit DLT.T2a2.BookmarksStripRestore;

/// <summary>`bookmarks-strip` / `bookmarks-restore`: strip then restore returns every file BYTE-IDENTICAL (CRLF unit
/// with a trailing, an own-line, a tagged, a high-byte and a last-line-no-break anchor; a lone-LF unit); dry runs
/// write nothing; an existing sidecar is never overwritten; relocation re-places by anchor text; an unplaceable
/// anchor leaves the file untouched with exit 4; --name strips one code; exit codes 1/2/3.</summary>
/// <remarks>Twin of tests\autotest\run_bookmarks_strip_restore.ps1 (24 checks -> 24 tests, same expectations; the
/// sequence of verb calls runs once in SetupFixture because each step builds on the previous file state). Category
/// t2a2.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_bookmarks_strip_restore.ps1 twin.</summary>
  [TestFixture]  // dl:ok god-class@be45 -- REVIEWED 2026-12-04 DLINT: DUnitX fixture: one [Test] method per scenario of the area and the fields are the shared run state (fixture tree, engine result, counters) every scenario reads; splitting would copy the setup into several fixtures and detach the scenarios from the twinned runner they mirror
  [Category('t2a2')]
  TT2a2BookmarksStripRestoreTest = class
  strict private
    FWork: string;
    FDryExit: Integer;
    FDryCount: Integer;
    FDryFiles: Integer;
    FDryApply: string;
    FDryNoSideAndUnchanged: Boolean;
    FDryModes: string;
    FStripExit: Integer;
    FSidecarWritten: Boolean;
    FStripChanged: Boolean;
    FAnchorsLeft: Integer;
    FStrippedA: string;
    FStrippedB: string;
    FRefuseExit: Integer;
    FNoOutputExit: Integer;
    FRestoreDryExit: Integer;
    FRestoreDryUnchanged: Boolean;
    FRestoreExit: Integer;
    FRestored: Integer;
    FUnplaced: Integer;
    FRoundTripA: Boolean;
    FRoundTripB: Boolean;
    FAgainExit: Integer;
    FAgainAlready: Integer;
    FAgainUnchanged: Boolean;
    FRelocExit: Integer;
    FRelocText: string;
    FRelocLines: string;
    FUnplacedExit: Integer;
    FUnplacedUntouched: Boolean;
    FUnplacedCount: Integer;
    FHeldCount: Integer;
    FNameExit: Integer;
    FNameCount: Integer;
    FNameAnchorsLeft: Integer;
    FNoHitExit: Integer;
    FMissingPathExit: Integer;
    FMissingSidecarExit: Integer;
    FNoFromExit: Integer;
    FExpectedStrippedA: string;
    FExpectedRelocated: string;
    function Cli(const pArgs: array of string; out pJson: TObject): Integer;
  public
    /// <summary>Writes the fixtures and walks the whole strip / restore sequence once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>1 dry run: exit 0.</summary>
    [Test] procedure DryRunExitsZero;
    /// <summary>2 dry run: count 5 in 2 files, apply false.</summary>
    [Test] procedure DryRunCounts;
    /// <summary>3 dry run: no sidecar, sources unchanged.</summary>
    [Test] procedure DryRunWritesNothing;
    /// <summary>4 dry run: modes trailing,line,trailing,line.</summary>
    [Test] procedure DryRunModes;
    /// <summary>5 strip: exit 0, sidecar written.</summary>
    [Test] procedure StripWritesSidecar;
    /// <summary>6 strip removed the anchors (only the string literal tag is left).</summary>
    [Test] procedure StripRemovedAnchors;
    /// <summary>7 strip: trailing anchor takes its blanks, own-line takes its line.</summary>
    [Test] procedure StripExactText;
    /// <summary>8 strip: lone-LF unit keeps LF.</summary>
    [Test] procedure StripKeepsLf;
    /// <summary>9 strip: refuses an existing sidecar (exit 1).</summary>
    [Test] procedure StripRefusesExistingSidecar;
    /// <summary>10 strip: --apply without --output is usage (exit 1).</summary>
    [Test] procedure StripApplyNeedsOutput;
    /// <summary>11 restore dry run: exit 0, writes nothing.</summary>
    [Test] procedure RestoreDryRunWritesNothing;
    /// <summary>12 restore: exit 0, restored 5.</summary>
    [Test] procedure RestoreRestoredFive;
    /// <summary>13 ROUND TRIP: CRLF unit byte-identical.</summary>
    [Test] procedure RoundTripCrlf;
    /// <summary>14 ROUND TRIP: LF unit byte-identical.</summary>
    [Test] procedure RoundTripLf;
    /// <summary>15 restore again: already 5, bytes unchanged.</summary>
    [Test] procedure RestoreAgainIdempotent;
    /// <summary>16 relocate: exit 0, anchors re-placed by their lines.</summary>
    [Test] procedure RelocateReplaced;
    /// <summary>17 relocate: reported lines are the new ones (8,9,11,14).</summary>
    [Test] procedure RelocateReportedLines;
    /// <summary>18 unplaced: exit 4, file untouched.</summary>
    [Test] procedure UnplacedExitFourUntouched;
    /// <summary>19 unplaced: 1 unplaced, the rest held.</summary>
    [Test] procedure UnplacedOneRestHeld;
    /// <summary>20 --name: only that anchor.</summary>
    [Test] procedure NameStripsOneAnchor;
    /// <summary>21 no hit exits 3.</summary>
    [Test] procedure NoHitExitsThree;
    /// <summary>22 missing path exits 2.</summary>
    [Test] procedure MissingPathExitsTwo;
    /// <summary>23 missing sidecar exits 2.</summary>
    [Test] procedure MissingSidecarExitsTwo;
    /// <summary>24 restore without --from exits 1.</summary>
    [Test] procedure RestoreWithoutFromExitsOne;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Engine,
  DLT.WorkDir,
  DLT.T2a2;

function TT2a2BookmarksStripRestoreTest.Cli(const pArgs: array of string; out pJson: TObject): Integer;
begin
  var R: TDLRunResult:= TDLEngine.Run(pArgs, FWork);
  Result:= R.ExitCode;
  pJson:= TJSONObject.ParseJSONValue(R.StdOut);
end;

procedure TT2a2BookmarksStripRestoreTest.SetupFixture;
const
  CRLF = #13#10;
begin
  FWork:= TDLWorkDir.New('t2a2bkstrip');
  var E9: string:= #$E9;
  var Crlf_: string:= 'unit uA;' + CRLF + 'interface' + CRLF + 'implementation' + CRLF + 'procedure A;' + CRLF + 'begin' + CRLF +
    '  Foo;   // dl:bk3' + CRLF + '  // dl:bk:A7K3QX -- check the lock order' + CRLF + '  Bar(''caf' + E9 + ''');' + CRLF +
    '  S := ''// dl:bk4''; // dl:bk12@7f3a' + CRLF + 'end;' + CRLF + 'end.' + CRLF + '// dl:bk9';
  var Lf: string:= 'unit uB;'#10'implementation'#10'  X; // dl:bk1 free text'#10'end.'#10;
  var Dir: string:= TPath.Combine(FWork, 'src');
  TDirectory.CreateDirectory(Dir);
  var A: string:= TPath.Combine(Dir, 'uA.pas');
  var B: string:= TPath.Combine(Dir, 'uB.pas');
  TT2.PutLatin1(A, Crlf_);
  TT2.PutLatin1(B, Lf);
  var OrigA: TBytes:= TT2.Bytes(A);
  var OrigB: TBytes:= TT2.Bytes(B);
  var Side: string:= TPath.Combine(FWork, 'bk.json');
  var J: TObject;
  FExpectedStrippedA:= 'unit uA;' + CRLF + 'interface' + CRLF + 'implementation' + CRLF + 'procedure A;' + CRLF + 'begin' + CRLF + '  Foo;' + CRLF +
    '  Bar(''caf' + E9 + ''');' + CRLF + '  S := ''// dl:bk4'';' + CRLF + 'end;' + CRLF + 'end.' + CRLF;
  FExpectedRelocated:= '// added 1' + CRLF + '// added 2' + CRLF + Crlf_;

  // 1. dry run writes nothing
  FDryExit:= Cli(['bookmarks-strip', '--in', Dir, '--output', Side, '--json'], J);
  try
    var OD: TJSONObject:= J as TJSONObject;
    if Assigned(OD) then
    begin
      FDryCount:= OD.GetValue<Integer>('count');
      FDryFiles:= OD.GetValue<Integer>('files');
      FDryApply:= OD.GetValue<TJSONValue>('apply').ToString;
      var ArrD: TJSONArray:= OD.GetValue<TJSONArray>('bookmarks');
      for var I: Integer:= 0 to ArrD.Count - 1 do
      begin
        var Bm: TJSONObject:= ArrD.Items[I] as TJSONObject;
        if Bm.GetValue<string>('file').EndsWith('uA.pas') then
          FDryModes:= FDryModes + (if FDryModes = '' then '' else ',') + Bm.GetValue<string>('mode');
      end;
    end
    else
      FDryCount:= -1;
  finally
    FreeAndNil(J);
  end;
  FDryNoSideAndUnchanged:= (not TFile.Exists(Side)) and TT2.SameBytes(TT2.Bytes(A), OrigA) and TT2.SameBytes(TT2.Bytes(B), OrigB);

  // 2. strip --apply removes the anchors
  FStripExit:= Cli(['bookmarks-strip', '--in', Dir, '--output', Side, '--apply', '--json'], J);
  FreeAndNil(J);
  FSidecarWritten:= TFile.Exists(Side);
  FStrippedA:= TT2.GetLatin1(A);
  FStripChanged:= not TT2.SameBytes(TT2.Bytes(A), OrigA);
  FAnchorsLeft:= TT2.CountRx(FStrippedA, 'dl:bk');
  FStrippedB:= TT2.GetLatin1(B);

  // 3. an existing sidecar is never overwritten
  FRefuseExit:= TDLEngine.Run(['bookmarks-strip', '--in', Dir, '--output', Side, '--apply'], FWork).ExitCode;
  FNoOutputExit:= TDLEngine.Run(['bookmarks-strip', '--in', Dir, '--apply'], FWork).ExitCode;

  // 4. restore dry run writes nothing; restore --apply is byte-identical
  var Stripped: TBytes:= TT2.Bytes(A);
  FRestoreDryExit:= TDLEngine.Run(['bookmarks-restore', '--from', Side], FWork).ExitCode;
  FRestoreDryUnchanged:= TT2.SameBytes(TT2.Bytes(A), Stripped);
  FRestoreExit:= Cli(['bookmarks-restore', '--from', Side, '--apply', '--json'], J);
  try
    var OX: TJSONObject:= J as TJSONObject;
    FRestored:= (if Assigned(OX) then OX.GetValue<Integer>('restored') else -1);
    FUnplaced:= (if Assigned(OX) then OX.GetValue<Integer>('unplaced') else -1);
  finally
    FreeAndNil(J);
  end;
  FRoundTripA:= TT2.SameBytes(TT2.Bytes(A), OrigA);
  FRoundTripB:= TT2.SameBytes(TT2.Bytes(B), OrigB);
  FAgainExit:= Cli(['bookmarks-restore', '--from', Side, '--apply', '--json'], J);
  try
    var OA: TJSONObject:= J as TJSONObject;
    FAgainAlready:= (if Assigned(OA) then OA.GetValue<Integer>('already') else -1);
  finally
    FreeAndNil(J);
  end;
  FAgainUnchanged:= TT2.SameBytes(TT2.Bytes(A), OrigA);

  // 5. relocation: the file was edited after the strip (2 lines added at the top)
  TFile.Delete(Side);
  TDLEngine.Run(['bookmarks-strip', '--in', A, '--output', Side, '--apply'], FWork);
  TT2.PutLatin1(A, '// added 1' + CRLF + '// added 2' + CRLF + TT2.GetLatin1(A));
  FRelocExit:= Cli(['bookmarks-restore', '--from', Side, '--apply', '--json'], J);
  try
    FRelocText:= TT2.GetLatin1(A);
    var OL: TJSONObject:= J as TJSONObject;
    if Assigned(OL) then
    begin
      var ArrL: TJSONArray:= OL.GetValue<TJSONArray>('bookmarks');
      for var I: Integer:= 0 to ArrL.Count - 1 do
        FRelocLines:= FRelocLines + (if FRelocLines = '' then '' else ',') + (ArrL.Items[I] as TJSONObject).GetValue<string>('line');
    end;
  finally
    FreeAndNil(J);
  end;

  // 6. unplaceable: the anchor line is gone -> the file is left untouched, exit 4
  TT2.PutLatin1(A, Crlf_);
  TFile.Delete(Side);
  TDLEngine.Run(['bookmarks-strip', '--in', A, '--output', Side, '--apply'], FWork);
  var Edited: string:= TT2.GetLatin1(A).Replace('  Foo;' + CRLF, '');
  TT2.PutLatin1(A, Edited);
  FUnplacedExit:= Cli(['bookmarks-restore', '--from', Side, '--apply', '--json'], J);
  try
    FUnplacedUntouched:= TT2.GetLatin1(A) = Edited;
    var OU: TJSONObject:= J as TJSONObject;
    if Assigned(OU) then
    begin
      FUnplacedCount:= OU.GetValue<Integer>('unplaced');
      var ArrU: TJSONArray:= OU.GetValue<TJSONArray>('bookmarks');
      for var I: Integer:= 0 to ArrU.Count - 1 do
        if (ArrU.Items[I] as TJSONObject).GetValue<string>('status') = 'held' then
          Inc(FHeldCount);
    end
    else
      FUnplacedCount:= -1;
  finally
    FreeAndNil(J);
  end;

  // 7. --name strips one code only; no hit exits 3; missing path 2; missing sidecar 2
  TT2.PutLatin1(A, Crlf_);
  TFile.Delete(Side);
  FNameExit:= Cli(['bookmarks-strip', '--in', A, '--name', 'a7k3qx', '--output', Side, '--apply', '--json'], J);
  try
    var ON: TJSONObject:= J as TJSONObject;
    FNameCount:= (if Assigned(ON) then ON.GetValue<Integer>('count') else -1);
  finally
    FreeAndNil(J);
  end;
  FNameAnchorsLeft:= TT2.CountRx(TT2.GetLatin1(A), 'dl:bk');
  FNoHitExit:= TDLEngine.Run(['bookmarks-strip', '--in', A, '--name', '77'], FWork).ExitCode;
  FMissingPathExit:= TDLEngine.Run(['bookmarks-strip', '--in', TPath.Combine(FWork, 'nope.pas')], FWork).ExitCode;
  FMissingSidecarExit:= TDLEngine.Run(['bookmarks-restore', '--from', TPath.Combine(FWork, 'nope.json')], FWork).ExitCode;
  FNoFromExit:= TDLEngine.Run(['bookmarks-restore'], FWork).ExitCode;
end;

procedure TT2a2BookmarksStripRestoreTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TT2a2BookmarksStripRestoreTest.DryRunExitsZero;
begin
  Assert.AreEqual(0, FDryExit, 'exit');
end;

procedure TT2a2BookmarksStripRestoreTest.DryRunCounts;
begin
  Assert.IsTrue((FDryCount = 5) and (FDryFiles = 2) and (FDryApply = 'false'),  // dl:ok magic-literal@6192 -- REVIEWED 2026-12-03 DTEST2a: expected count/line/exit code copied from the old runner check, a test fixture value
    'count=' + IntToStr(FDryCount) + ' files=' + IntToStr(FDryFiles) + ' apply=' + FDryApply);
end;

procedure TT2a2BookmarksStripRestoreTest.DryRunWritesNothing;
begin
  Assert.IsTrue(FDryNoSideAndUnchanged, 'a sidecar was written or a source changed by the dry run');
end;

procedure TT2a2BookmarksStripRestoreTest.DryRunModes;
begin
  Assert.AreEqual('trailing,line,trailing,line', FDryModes, 'modes');
end;

procedure TT2a2BookmarksStripRestoreTest.StripWritesSidecar;
begin
  Assert.IsTrue((FStripExit = 0) and FSidecarWritten, 'exit=' + IntToStr(FStripExit));
end;

procedure TT2a2BookmarksStripRestoreTest.StripRemovedAnchors;
begin
  Assert.IsTrue(FStripChanged and (FAnchorsLeft = 1), 'anchors left=' + IntToStr(FAnchorsLeft) + ' text=' + FStrippedA);
end;

procedure TT2a2BookmarksStripRestoreTest.StripExactText;
begin
  Assert.AreEqual(FExpectedStrippedA, FStrippedA, 'stripped CRLF unit');
end;

procedure TT2a2BookmarksStripRestoreTest.StripKeepsLf;
begin
  Assert.AreEqual('unit uB;'#10'implementation'#10'  X;'#10'end.'#10, FStrippedB, 'stripped LF unit');
end;

procedure TT2a2BookmarksStripRestoreTest.StripRefusesExistingSidecar;
begin
  Assert.AreEqual(1, FRefuseExit, 'exit');
end;

procedure TT2a2BookmarksStripRestoreTest.StripApplyNeedsOutput;
begin
  Assert.AreEqual(1, FNoOutputExit, 'exit');
end;

procedure TT2a2BookmarksStripRestoreTest.RestoreDryRunWritesNothing;
begin
  Assert.IsTrue((FRestoreDryExit = 0) and FRestoreDryUnchanged, 'exit=' + IntToStr(FRestoreDryExit));
end;

procedure TT2a2BookmarksStripRestoreTest.RestoreRestoredFive;
begin
  Assert.IsTrue((FRestoreExit = 0) and (FRestored = 5) and (FUnplaced = 0),  // dl:ok magic-literal@07cf -- REVIEWED 2026-12-03 DTEST2a: expected count/line/exit code copied from the old runner check, a test fixture value
    'exit=' + IntToStr(FRestoreExit) + ' restored=' + IntToStr(FRestored) + ' unplaced=' + IntToStr(FUnplaced));
end;

procedure TT2a2BookmarksStripRestoreTest.RoundTripCrlf;
begin
  Assert.IsTrue(FRoundTripA, 'CRLF unit not byte-identical after strip + restore');
end;

procedure TT2a2BookmarksStripRestoreTest.RoundTripLf;
begin
  Assert.IsTrue(FRoundTripB, 'LF unit not byte-identical after strip + restore');
end;

procedure TT2a2BookmarksStripRestoreTest.RestoreAgainIdempotent;
begin
  Assert.IsTrue((FAgainExit = 0) and (FAgainAlready = 5) and FAgainUnchanged, 'exit=' + IntToStr(FAgainExit) + ' already=' + IntToStr(FAgainAlready));  // dl:ok magic-literal@286b -- REVIEWED 2026-12-03 DTEST2a: expected count/line/exit code copied from the old runner check, a test fixture value
end;

procedure TT2a2BookmarksStripRestoreTest.RelocateReplaced;
begin
  Assert.IsTrue((FRelocExit = 0) and (FRelocText = FExpectedRelocated), 'exit=' + IntToStr(FRelocExit));
end;

procedure TT2a2BookmarksStripRestoreTest.RelocateReportedLines;
begin
  Assert.AreEqual('8,9,11,14', FRelocLines, 'reported lines');
end;

procedure TT2a2BookmarksStripRestoreTest.UnplacedExitFourUntouched;
begin
  Assert.IsTrue((FUnplacedExit = 4) and FUnplacedUntouched, 'exit=' + IntToStr(FUnplacedExit));  // dl:ok magic-literal@742b -- REVIEWED 2026-12-03 DTEST2a: expected count/line/exit code copied from the old runner check, a test fixture value
end;

procedure TT2a2BookmarksStripRestoreTest.UnplacedOneRestHeld;
begin
  Assert.IsTrue((FUnplacedCount = 1) and (FHeldCount = 3), 'unplaced=' + IntToStr(FUnplacedCount) + ' held=' + IntToStr(FHeldCount));  // dl:ok magic-literal@0008 -- REVIEWED 2026-12-03 DTEST2a: expected count/line/exit code copied from the old runner check, a test fixture value
end;

procedure TT2a2BookmarksStripRestoreTest.NameStripsOneAnchor;
begin
  Assert.IsTrue((FNameExit = 0) and (FNameCount = 1) and (FNameAnchorsLeft = 4),  // dl:ok magic-literal@3836 -- REVIEWED 2026-12-03 DTEST2a: expected count/line/exit code copied from the old runner check, a test fixture value
    'exit=' + IntToStr(FNameExit) + ' count=' + IntToStr(FNameCount) + ' left=' + IntToStr(FNameAnchorsLeft));
end;

procedure TT2a2BookmarksStripRestoreTest.NoHitExitsThree;
begin
  Assert.AreEqual(3, FNoHitExit, 'exit');
end;

procedure TT2a2BookmarksStripRestoreTest.MissingPathExitsTwo;
begin
  Assert.AreEqual(2, FMissingPathExit, 'exit');
end;

procedure TT2a2BookmarksStripRestoreTest.MissingSidecarExitsTwo;
begin
  Assert.AreEqual(2, FMissingSidecarExit, 'exit');
end;

procedure TT2a2BookmarksStripRestoreTest.RestoreWithoutFromExitsOne;
begin
  Assert.AreEqual(1, FNoFromExit, 'exit');
end;

initialization
  TDUnitX.RegisterTestFixture(TT2a2BookmarksStripRestoreTest);

end.
