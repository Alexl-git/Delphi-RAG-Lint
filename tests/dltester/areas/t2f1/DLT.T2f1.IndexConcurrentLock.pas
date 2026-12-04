unit DLT.T2f1.IndexConcurrentLock;

/// <summary>A second `index` on a database another run is writing (its .indexing.lock held with no sharing) is refused at the START:
/// exit 2, "another index run is writing", no database file made; a reader (query) is not blocked; once the lock is free the same
/// index runs and leaves no lock file behind.</summary>
/// <remarks>Twin of tests\autotest\run_index_concurrent_lock.ps1 (6 checks -> 6 tests, same expectations). The other run is played
/// by opening the lock file with fmShareExclusive, exactly what a live indexer holds. Category t2f1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_index_concurrent_lock.ps1 twin.</summary>
  [TestFixture]
  [Category('t2f1')]
  TDLT2f1IndexConcurrentLockTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure F1ConcurrentLockCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils;

procedure TDLT2f1IndexConcurrentLockTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2f1lock');
  try
    Fx.Put('p\Lock.dpr', 'program Lock;'#10'uses'#10'  ULock in ''ULock.pas'';'#10'begin'#10'end.'#10);
    Fx.Put('p\ULock.pas', 'unit ULock;'#10'interface'#10'procedure Touch;'#10'implementation'#10'procedure Touch;'#10'begin'#10'end;'#10'end.'#10);
    var Dpr: string:= Fx.P('p\Lock.dpr');
    var Db: string:= Fx.P('fresh.sqlite');
    var LockPath: string:= Db + '.indexing.lock';
    var DbRead: string:= Fx.P('read.sqlite');
    var Seed: TC4Res:= Fx.Run(['index', '--project', Dpr, '--db', DbRead]);
    FRec.Add('seed', Seed.Code = 0, 'exit=' + IntToStr(Seed.Code));
    var Held: TFileStream:= TFileStream.Create(LockPath, fmCreate or fmShareExclusive);
    try
      var ReadLock: TFileStream:= TFileStream.Create(DbRead + '.indexing.lock', fmCreate or fmShareExclusive);
      try
        var R: TC4Res:= Fx.Run(['index', '--project', Dpr, '--db', Db]);
        FRec.Add('1', (R.Code = 2) and C4Rx(R.Out, 'another index run is writing'), 'exit=' + IntToStr(R.Code) + ' ' + R.Out);
        FRec.Add('2', not TFile.Exists(Db), 'a database file was made: ' + Db);
        var Q: TC4Res:= Fx.Run(['query', '--name', 'Touch', '--db', DbRead, '--exact']);
        FRec.Add('3', (Q.Code = 0) and C4Rx(Q.Out, 'ULock\.Touch'), 'exit=' + IntToStr(Q.Code) + ' ' + Q.Out);
      finally
        ReadLock.Free;
      end;
    finally
      Held.Free;
    end;
    TFile.Delete(LockPath);
    TFile.Delete(DbRead + '.indexing.lock');
    var Ok: TC4Res:= Fx.Run(['index', '--project', Dpr, '--db', Db]);
    FRec.Add('4', Ok.Code = 0, 'exit=' + IntToStr(Ok.Code) + ' ' + Ok.Out);
    FRec.Add('5', not TFile.Exists(LockPath), 'lock file left behind: ' + LockPath);
  finally
    Fx.Free;
  end;
end;

procedure TDLT2f1IndexConcurrentLockTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2f1IndexConcurrentLockTest.F1ConcurrentLockCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('F1ConcurrentLockCheck', ['seed', '1', '2', '3', '4', '5']);
  TDUnitX.RegisterTestFixture(TDLT2f1IndexConcurrentLockTest);

end.
