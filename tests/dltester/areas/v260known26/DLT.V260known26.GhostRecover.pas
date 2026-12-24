unit DLT.V260known26.GhostRecover;

/// <summary>KNOWN26 item 8: ghost-recover ends with exit 1 when a file could not be restored, and keeps its journal.</summary>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>One journal of an interrupted ghost-check.</summary>
  [TestFixture]
  [Category('v260known26')]
  TDLTV260GhostRecoverTest = class
  public
    /// <summary>The unit may be read but not written: FAILED, exit 1, the journal and the original stay; after the lock is gone
    /// the next run restores it.</summary>
    [Test] procedure LockedForWriting_Fails;
    /// <summary>The unit may not even be read, so its crash-time content cannot be kept: exit 1 too.</summary>
    [Test] procedure LockedForReading_Fails;
    /// <summary>Control: a free file is restored, exit 0; a second run has nothing to do, exit 0.</summary>
    [Test] procedure Free_IsRestored;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  DLT.Process,
  DLT.WorkDir,
  DLT.V260known26.Common;

type
  TFixture = record
    Dir     : string;
    UnitPath: string;
    Journal : string;
    procedure Recover(pExit: Integer; const pSays: string);
    procedure RecoverLocked(pShare: Word; const pSays: string);
    procedure CheckRestored;
  end;

function NewFixture: TFixture;
begin
  Result.Dir:= TDLWorkDir.New('v260kghost');
  Result.UnitPath:= TPath.Combine(Result.Dir, 'U.pas');
  Result.Journal:= TPath.Combine(Result.Dir, '_D-RAG\U.ghost-journal');
  var Original: string:= TPath.Combine(Result.Dir, '_D-RAG\U.orig');
  WriteSource(Result.UnitPath, 'overlay');
  WriteSource(Original, 'original');
  WriteSource(Result.Journal, 'unit=' + Result.UnitPath + CRLF + 'orig=' + Original + CRLF);
end;

procedure TFixture.Recover(pExit: Integer; const pSays: string);
begin
  Assert.Contains(EngineExits(pExit, Dir, ['ghost-recover', Dir]).Both, pSays);
end;

procedure TFixture.RecoverLocked(pShare: Word; const pSays: string);
begin
  var Lock: TFileStream:= TFileStream.Create(UnitPath, fmOpenRead or pShare);
  try
    Recover(1, pSays);
  finally
    Lock.Free;
  end;
  Assert.IsTrue(TFile.Exists(Journal), 'the journal stays');
  Assert.AreEqual('overlay', TFile.ReadAllText(UnitPath));
  CheckRestored;
end;

procedure TFixture.CheckRestored;
begin
  Recover(0, '1 file(s) restored');
  Assert.AreEqual('original', TFile.ReadAllText(UnitPath));
  Assert.IsFalse(TFile.Exists(Journal), 'the journal is done');
end;

procedure TDLTV260GhostRecoverTest.LockedForWriting_Fails;
begin
  var Fx: TFixture:= NewFixture;
  Fx.RecoverLocked(fmShareDenyWrite, 'FAILED to recover');
end;

procedure TDLTV260GhostRecoverTest.LockedForReading_Fails;
begin
  var Fx: TFixture:= NewFixture;
  Fx.RecoverLocked(fmShareExclusive, 'could not keep the crash-time content');
end;

procedure TDLTV260GhostRecoverTest.Free_IsRestored;
begin
  var Fx: TFixture:= NewFixture;
  Fx.CheckRestored;
  Fx.Recover(0, '0 file(s) restored');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV260GhostRecoverTest);

end.