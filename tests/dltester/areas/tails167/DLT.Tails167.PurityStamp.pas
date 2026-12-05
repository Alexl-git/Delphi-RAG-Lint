unit DLT.Tails167.PurityStamp;

/// <summary>Pins TPurityStage.LibraryStampOf (1.67 TAILS167 row "purity stamp includes the
/// library -wal mtime"): a reader that only opens the WAL-mode library must not move the stamp,
/// a writer must.</summary>
/// <remarks>Replaces no PowerShell runner (new tests). Category tails167. The files are plain
/// bytes laid out like a SQLite database and its -wal (32-byte header, checkpoint sequence and
/// salts at bytes 12..23); the stamp reads no SQLite.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>LibraryStampOf: reader touches vs writer commits.</summary>
  [TestFixture]
  [Category('tails167')]
  TDLTails167PurityStamp = class
  public
    /// <summary>A reader creates an empty -wal at open: a later write time alone keeps the stamp.</summary>
    [Test] procedure EmptyWalTouchKeepsStamp;
    /// <summary>A -wal holding frames, touched but not written: the stamp stays.</summary>
    [Test] procedure FullWalTouchKeepsStamp;
    /// <summary>Positive control: a writer appends frames (the -wal grows) -- the stamp moves.</summary>
    [Test] procedure WalGrowthMovesStamp;
    /// <summary>Positive control: a writer restarts the -wal from its start (same size, same write
    /// time, new checkpoint sequence and salts) -- the stamp moves.</summary>
    [Test] procedure WalResetMovesStamp;
    /// <summary>Positive control: a checkpoint into the database file (its write time moves) moves
    /// the stamp.</summary>
    [Test] procedure DatabaseWriteMovesStamp;
    /// <summary>No -wal at all: the stamp names the database and ends in '-'.</summary>
    [Test] procedure MissingWalStampsDash;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.DateUtils,
  DRagLint.Analysis.PurityStage,
  DLT.Temp;

const
  DB_BYTES       = 4096;
  WAL_HEADER     = 32;
  FRAME_BYTES    = 4120;   { one 4096-byte page plus its 24-byte frame header }
  SALT_OFFSET    = 12;
  SALT_BYTES     = 12;
  TOUCH_HOURS    = 1;
  NEW_SALT       = 9;      { any byte the fixture's -wal does not hold (it is all 2s) }
  FIXTURE        = 'TDLTails167PurityStamp';

{ Writes ACount bytes of AFill to APath (replacing it). }
procedure WriteBytes(const APath: string; ACount: Integer; AFill: Byte);
var
  B: TBytes;
begin
  SetLength(B, ACount);
  if ACount > 0 then FillChar(B[0], ACount, AFill);
  TFile.WriteAllBytes(APath, B);
end;

{ A database file and a -wal of AWalBytes bytes in a fresh test folder; returns the database path. }
function MakeLibrary(const ATest: string; AWalBytes: Integer): string;
begin
  var Dir:= TDLTemp.NewTestDir(FIXTURE, ATest);
  Result:= TPath.Combine(Dir, 'lib.sqlite');
  WriteBytes(Result, DB_BYTES, 1);
  if AWalBytes >= 0 then WriteBytes(Result + '-wal', AWalBytes, 2);
end;

procedure Touch(const APath: string);
begin
  TFile.SetLastWriteTime(APath, IncHour(TFile.GetLastWriteTime(APath), TOUCH_HOURS));
end;

procedure TDLTails167PurityStamp.EmptyWalTouchKeepsStamp;
begin
  var Lib:= MakeLibrary('EmptyWalTouchKeepsStamp', 0);
  var Before:= TPurityStage.LibraryStampOf(Lib);
  Touch(Lib + '-wal');
  Assert.AreEqual(Before, TPurityStage.LibraryStampOf(Lib), 'a reader touched the empty -wal');
end;

procedure TDLTails167PurityStamp.FullWalTouchKeepsStamp;
begin
  var Lib:= MakeLibrary('FullWalTouchKeepsStamp', WAL_HEADER + FRAME_BYTES);
  var Before:= TPurityStage.LibraryStampOf(Lib);
  Touch(Lib + '-wal');
  Assert.AreEqual(Before, TPurityStage.LibraryStampOf(Lib), 'a reader touched the -wal');
end;

procedure TDLTails167PurityStamp.WalGrowthMovesStamp;
begin
  var Lib:= MakeLibrary('WalGrowthMovesStamp', WAL_HEADER + FRAME_BYTES);
  var Before:= TPurityStage.LibraryStampOf(Lib);
  var When:= TFile.GetLastWriteTime(Lib + '-wal');
  WriteBytes(Lib + '-wal', WAL_HEADER + FRAME_BYTES + FRAME_BYTES, 2);
  TFile.SetLastWriteTime(Lib + '-wal', When);
  Assert.AreNotEqual(Before, TPurityStage.LibraryStampOf(Lib), 'a writer appended a frame');
end;

procedure TDLTails167PurityStamp.WalResetMovesStamp;
var
  S: TFileStream;
  Salt: TBytes;
begin
  var Lib:= MakeLibrary('WalResetMovesStamp', WAL_HEADER + FRAME_BYTES);
  var Before:= TPurityStage.LibraryStampOf(Lib);
  var When:= TFile.GetLastWriteTime(Lib + '-wal');
  SetLength(Salt, SALT_BYTES);
  FillChar(Salt[0], SALT_BYTES, NEW_SALT);
  S:= TFileStream.Create(Lib + '-wal', fmOpenReadWrite or fmShareDenyNone);
  try
    S.Position:= SALT_OFFSET;
    S.WriteBuffer(Salt[0], SALT_BYTES);
  finally
    S.Free;
  end;
  TFile.SetLastWriteTime(Lib + '-wal', When);
  Assert.AreNotEqual(Before, TPurityStage.LibraryStampOf(Lib), 'a writer reset the -wal');
end;

procedure TDLTails167PurityStamp.DatabaseWriteMovesStamp;
begin
  var Lib:= MakeLibrary('DatabaseWriteMovesStamp', 0);
  var Before:= TPurityStage.LibraryStampOf(Lib);
  Touch(Lib);
  Assert.AreNotEqual(Before, TPurityStage.LibraryStampOf(Lib), 'a checkpoint wrote the database');
end;

procedure TDLTails167PurityStamp.MissingWalStampsDash;
begin
  var Lib:= MakeLibrary('MissingWalStampsDash', -1);
  var Stamp:= TPurityStage.LibraryStampOf(Lib);
  Assert.IsTrue(Stamp.StartsWith(LowerCase(Lib) + '|'), 'names the database: ' + Stamp);
  Assert.IsTrue(Stamp.EndsWith('|-'), 'no -wal stamps as -: ' + Stamp);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTails167PurityStamp);

end.
