unit DLT.V170blibspeed2.Sweep;

/// <summary>1.70 LIBSPEED2: the freshness sweep reads one folder listing per folder that holds several indexed files
/// instead of one file query per file; every state must be the one the per-file read gives.</summary>
/// <remarks>Fixture: a folder of eleven stamps (one changed, one written in another case, one gone) and a folder of
/// three (one changed). Only the first folder is listed.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>DRagLint.Index.Freshness.SweepStampStates against the per-file read.</summary>
  [TestFixture]
  [Category('v170blibspeed2')]
  TDLV170bSweepTest = class
  strict private
    FWork: string;
  public
    /// <summary>Creates the private work folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the work folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Same, changed and gone per stamp equal the per-file read; one folder is listed.</summary>
    [Test] procedure W1_ListedStatesEqualPerFileStates;
    /// <summary>A file written after the listing's folder was read is still reported changed (the per-file read
    /// decides every stamp the listing does not prove unchanged).</summary>
    [Test] procedure W2_ChangedStampIsConfirmedPerFile;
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
  FWork:= TPath.Combine(TPath.GetTempPath, 'dlt-v170b-sweep-' + IntToStr(GetCurrentProcessId));
  if TDirectory.Exists(FWork) then TDirectory.Delete(FWork, True);
  TDirectory.CreateDirectory(TPath.Combine(FWork, 'big'));
  TDirectory.CreateDirectory(TPath.Combine(FWork, 'small'));
end;

procedure TDLV170bSweepTest.TearDown;
begin
  if TDirectory.Exists(FWork) then TDirectory.Delete(FWork, True);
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

initialization
  TDUnitX.RegisterTestFixture(TDLV170bSweepTest);

end.