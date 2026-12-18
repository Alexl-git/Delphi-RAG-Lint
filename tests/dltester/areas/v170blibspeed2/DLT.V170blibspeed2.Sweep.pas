unit DLT.V170blibspeed2.Sweep;

/// <summary>1.70 LIBSPEED2: the freshness sweep reads one folder listing per folder that holds several indexed files
/// instead of one file query per file; every state must be the one the per-file read gives.</summary>
/// <remarks>Fixture: a folder of eleven stamps (one changed, one written in another case, one gone) and a folder of
/// three (one changed). Only the first folder is listed.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>DRagLint.Index.Freshness.SweepStampStates against the per-file read.</summary>
  [TestFixture]
  [Category('v170blibspeed2')]
  TDLV170bSweepTest = class
  strict private
    FFx  : TC4Fx;
    FWork: string;
  public
    /// <summary>Creates the private work folder (DLT temp root).</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the work folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Same, changed and gone per stamp equal the per-file read; one folder is listed.</summary>
    [Test] procedure W1_ListedStatesEqualPerFileStates;
    /// <summary>A file written after the listing's folder was read is still reported changed (the per-file read
    /// decides every stamp the listing does not prove unchanged).</summary>
    [Test] procedure W2_ChangedStampIsConfirmedPerFile;
    /// <summary>v170 FIXDOC: a file rewritten in the same second the index stamped it keeps its mtime (unix
    /// seconds), so only the recorded size can tell: a recorded size that differs from the disk is ssChanged, in a
    /// listed folder and in a per-file one; an equal size and an unrecorded size (0) stay ssSame.</summary>
    [Test] procedure W3_SameSecondEditIsChangedBySize;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.DateUtils,
  Winapi.Windows,
  DRagLint.Core.Model,
  DRagLint.Core.FileTime,
  DRagLint.Index.Freshness;

const
  BigCount   = 10;
  SmallCount = 3;

procedure TDLV170bSweepTest.Setup;
begin
  FFx  := TC4Fx.Create('v170b-sweep');
  FWork:= FFx.Work;
  TDirectory.CreateDirectory(TPath.Combine(FWork, 'big'));
  TDirectory.CreateDirectory(TPath.Combine(FWork, 'small'));
end;

procedure TDLV170bSweepTest.TearDown;
begin
  FFx.Free;
end;

{ A stamp of pPath as the indexer records it, moved by pShift seconds. }
function StampOf(const pPath: string; pShift: Int64): TFileStamp;
begin
  Result:= Default(TFileStamp);
  Result.Path:= pPath;
  Result.MTimeUnix:= FileMTimeUnix(pPath) + pShift;
end;

function PerFile(const pStamp: TFileStamp): TStampState;
var
  Disk: Int64;
begin
  if not TryGetFileMTimeUnix(pStamp.Path, Disk) then Exit(ssGone);
  Result:= if Disk = pStamp.MTimeUnix then ssSame else ssChanged;
end;

procedure TDLV170bSweepTest.W1_ListedStatesEqualPerFileStates;
var
  Stamps : TArray<TFileStamp>;
  States : TArray<TStampState>;
  Listed : Integer;
begin
  Stamps:= nil;
  for var I: Integer:= 1 to BigCount do
  begin
    var P: string:= TPath.Combine(FWork, Format('big\Unit%d.pas', [I]));
    TFile.WriteAllText(P, 'unit x;');
    Stamps:= Stamps + [StampOf(P, 0)];
  end;
  Stamps[2].MTimeUnix:= Stamps[2].MTimeUnix - 5;                                     { changed }
  Stamps[3].Path:= TPath.Combine(FWork, 'big\UNIT4.PAS');                           { other case, same file }
  Stamps:= Stamps + [StampOf(TPath.Combine(FWork, 'big\Unit1.pas'), 0)];
  Stamps[High(Stamps)].Path:= TPath.Combine(FWork, 'big\Gone.pas');                 { gone }
  for var I: Integer:= 1 to SmallCount do
  begin
    var P: string:= TPath.Combine(FWork, Format('small\S%d.pas', [I]));
    TFile.WriteAllText(P, 'unit y;');
    Stamps:= Stamps + [StampOf(P, if I = 2 then 7 else 0)];                         { S2 changed }
  end;

  SweepStampStates(Stamps, States, Listed);

  Assert.AreEqual(1, Listed, 'only the folder of eleven stamps is listed');
  Assert.AreEqual(Length(Stamps), Length(States));
  var Seen: set of TStampState:= [];
  for var I: Integer:= 0 to High(Stamps) do
  begin
    Assert.AreEqual(Ord(PerFile(Stamps[I])), Ord(States[I]), Stamps[I].Path);
    Include(Seen, States[I]);
  end;
  Assert.IsTrue(Seen = [ssSame, ssChanged, ssGone], 'the fixture must hold every state, or the comparison says nothing');
  Assert.AreEqual(Ord(ssSame), Ord(States[3]), 'a path in another case is the same file');
  Assert.AreEqual(Ord(ssGone), Ord(States[BigCount]), 'a file that is not on disk is gone');
end;

procedure TDLV170bSweepTest.W2_ChangedStampIsConfirmedPerFile;
var
  Stamps : TArray<TFileStamp>;
  States : TArray<TStampState>;
  Listed : Integer;
begin
  Stamps:= nil;
  for var I: Integer:= 1 to BigCount do
  begin
    var P: string:= TPath.Combine(FWork, Format('big\W%d.pas', [I]));
    TFile.WriteAllText(P, 'unit w;');
    Stamps:= Stamps + [StampOf(P, 0)];
  end;
  TFile.SetLastWriteTimeUtc(Stamps[0].Path, IncSecond(TFile.GetLastWriteTimeUtc(Stamps[0].Path), 30));
  SweepStampStates(Stamps, States, Listed);
  Assert.AreEqual(1, Listed);
  Assert.AreEqual(Ord(ssChanged), Ord(States[0]), 'the edited file');
  for var I: Integer:= 1 to High(Stamps) do Assert.AreEqual(Ord(ssSame), Ord(States[I]), Stamps[I].Path);
end;

procedure TDLV170bSweepTest.W3_SameSecondEditIsChangedBySize;
const
  UnitText = 'unit z;';
var
  Stamps : TArray<TFileStamp>;
  States : TArray<TStampState>;
  Listed : Integer;
begin
  Stamps:= nil;
  for var I: Integer:= 1 to BigCount do
  begin
    var P: string:= TPath.Combine(FWork, Format('big\Z%d.pas', [I]));
    TFile.WriteAllText(P, UnitText);
    Stamps:= Stamps + [StampOf(P, 0)];
    Stamps[High(Stamps)].Size:= Length(UnitText);                                     { recorded = disk }
  end;
  for var I: Integer:= 1 to SmallCount do
  begin
    var P: string:= TPath.Combine(FWork, Format('small\Z%d.pas', [I]));
    TFile.WriteAllText(P, UnitText);
    Stamps:= Stamps + [StampOf(P, 0)];
    Stamps[High(Stamps)].Size:= Length(UnitText);
  end;
  Stamps[0].Size:= Length(UnitText) + 1;                                              { listed folder, edited }
  Stamps[1].Size:= 0;                                                                 { listed folder, unrecorded }
  Stamps[BigCount].Size:= Length(UnitText) - 1;                                       { per-file folder, edited }
  Stamps[BigCount + 1].Size:= 0;                                                      { per-file folder, unrecorded }
  SweepStampStates(Stamps, States, Listed);
  Assert.AreEqual(1, Listed, 'only the big folder is listed');
  Assert.AreEqual(Length(Stamps), Length(States));
  Assert.AreEqual(Ord(ssChanged), Ord(States[0]), 'listed: same mtime, other size');
  Assert.AreEqual(Ord(ssChanged), Ord(States[BigCount]), 'per-file: same mtime, other size');
  for var I: Integer:= 1 to High(States) do
    if I <> BigCount then Assert.AreEqual(Ord(ssSame), Ord(States[I]), Format('stamp %d', [I]));   { positive control }
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV170bSweepTest);

end.