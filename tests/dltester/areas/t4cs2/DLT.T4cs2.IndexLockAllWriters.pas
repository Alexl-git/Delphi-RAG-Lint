unit DLT.T4cs2.IndexLockAllWriters;

/// <summary>Twin of run_index_lock_all_writers.ps1 (1.40 IDX-LOCK): every verb that WRITES the index (purge-locals, fb-snapshot, refresh-findings, reconcile-project --db) takes `&lt;db&gt;.indexing.lock` like `index` does. Per verb: with the lock held by another handle (exclusive, as the runner's FileShare.None) the verb exits 2 with "another index run"; with it free the same call is NOT refused with that text (positive control) and no lock file is left behind. Then a `.drag-lint.json` in the cwd whose "db" key points outside the verb's tree is refused (exit 2, names the "db" key) for the three verbs that take it, the victim DB is not written, and an explicit --db control runs.</summary>
/// <remarks>18 runner checks -> 18 tests, 1:1 (ids = the runner's Check names with the verb in them). Every engine call is a SPAWNED engine; the lock is held through a Win32 handle with no sharing (DLT.T4cs2.Common T4HoldExclusive). Category t4cs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_index_lock_all_writers.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs2')]
  TDLT4cs2IndexLockAllWritersTest = class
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
    procedure T1LockAllWritersCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.DateUtils,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4cs2.Common;

const
  ID_SEED = 'seed: index built';
  VERBS: array[0..3] of string = ('purge-locals', 'fb-snapshot', 'refresh-findings', 'reconcile-project');
  CFG_VERBS: array[0..2] of string = ('purge-locals', 'refresh-findings', 'reconcile-project');
  ID_VICTIM = 'the victim DB was not written';
  ID_CONTROL = 'CONTROL: the same verb with an explicit --db runs';

function IdHeld(const pVerb: string): string;
begin
  Result:= pVerb + ' held: exit 2 + ''another index run''';
end;

function IdFree(const pVerb: string): string;
begin
  Result:= pVerb + ' free: CONTROL not refused by the lock';
end;

function IdNoFile(const pVerb: string): string;
begin
  Result:= pVerb + ' free: CONTROL no lock file left';
end;

function IdCfg(const pVerb: string): string;
begin
  Result:= pVerb + ': config db outside its tree refused (exit 2, names the key)';
end;

/// <summary>The runner's per-verb argument list.</summary>
function VerbArgs(const pVerb, pDb, pDpr: string): TArray<string>;
begin
  if pVerb = 'purge-locals' then
    Result:= ['purge-locals', '--db', pDb]
  else if pVerb = 'fb-snapshot' then
    Result:= ['fb-snapshot', '--connection', 'Database=nowhere.fdb;DriverID=FB', '--db', pDb]
  else if pVerb = 'refresh-findings' then
    Result:= ['refresh-findings', '--project', pDpr, '--db', pDb]
  else
    Result:= ['reconcile-project', pDpr, '--db', pDb];
end;

/// <summary>The runner's per-verb argument list when the DB comes from the cwd config.</summary>
function CfgArgs(const pVerb, pDpr: string): TArray<string>;
begin
  if pVerb = 'purge-locals' then
    Result:= ['purge-locals']
  else if pVerb = 'refresh-findings' then
    Result:= ['refresh-findings', '--project', pDpr]
  else
    Result:= ['reconcile-project', pDpr];
end;

procedure TDLT4cs2IndexLockAllWritersTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs2lockall');
  try
    Fx.Put('p\Lock.dpr', 'program Lock;'#10'uses'#10'  ULock in ''ULock.pas'';'#10'begin'#10'end.'#10);
    Fx.Put('p\ULock.pas', 'unit ULock;'#10'interface'#10'procedure Touch;'#10'implementation'#10'procedure Touch;'#10'begin'#10'end;'#10'end.'#10);
    var Dpr: string:= Fx.P('p\Lock.dpr');
    var Db: string:= Fx.P('w.sqlite');
    var LockPath: string:= Db + '.indexing.lock';
    var Seed: TDLProcResult:= TT3.Go(Fx, ['index', '--project', Dpr, '--db', Db]);
    FRec.Add(ID_SEED, Seed.ExitCode = 0, 'exit=' + IntToStr(Seed.ExitCode));
    for var V: string in VERBS do
    begin
      var Held: THandle:= T4HoldExclusive(LockPath);
      var R: TDLProcResult;
      try
        R:= TT3.Go(Fx, VerbArgs(V, Db, Dpr));
      finally
        T4Release(Held);
        TFile.Delete(LockPath);
      end;
      FRec.Add(IdHeld(V), (R.ExitCode = 2) and C4Rx(R.Both, 'another index run'), 'exit=' + IntToStr(R.ExitCode));
      var F: TDLProcResult:= TT3.Go(Fx, VerbArgs(V, Db, Dpr));
      FRec.Add(IdFree(V), not C4Rx(F.Both, 'another index run'), 'exit=' + IntToStr(F.ExitCode));
      FRec.Add(IdNoFile(V), not TFile.Exists(LockPath), '');
    end;

    // cwd config db redirect
    var CwdDir: string:= Fx.P('cwd');
    TDirectory.CreateDirectory(CwdDir);
    var Victim: string:= Fx.P('victim.sqlite');
    TFile.Copy(Db, Victim);
    Fx.Put('cwd\.drag-lint.json', '{"db": "' + Victim.Replace('\', '/') + '"}');
    var Before: TDateTime:= TFile.GetLastWriteTimeUtc(Victim);
    Fx.Cwd:= CwdDir;
    for var V: string in CFG_VERBS do
    begin
      var R: TDLProcResult:= TT3.Go(Fx, CfgArgs(V, Dpr));
      FRec.Add(IdCfg(V), (R.ExitCode = 2) and C4Rx(R.Both, '"db" key'), 'exit=' + IntToStr(R.ExitCode));
    end;
    FRec.Add(ID_VICTIM, CompareDateTime(TFile.GetLastWriteTimeUtc(Victim), Before) = 0, '');
    var C: TDLProcResult:= TT3.Go(Fx, ['purge-locals', '--db', Victim]);
    FRec.Add(ID_CONTROL, C.ExitCode = 0, 'exit=' + IntToStr(C.ExitCode));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs2IndexLockAllWritersTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs2IndexLockAllWritersTest.T1LockAllWritersCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  var Ids: TArray<string>:= [ID_SEED];
  for var V: string in VERBS do
    Ids:= Ids + [IdHeld(V), IdFree(V), IdNoFile(V)];
  for var V: string in CFG_VERBS do
    Ids:= Ids + [IdCfg(V)];
  Ids:= Ids + [ID_VICTIM, ID_CONTROL];
  TC4Registry.Add('T1LockAllWritersCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4cs2IndexLockAllWritersTest);

end.
