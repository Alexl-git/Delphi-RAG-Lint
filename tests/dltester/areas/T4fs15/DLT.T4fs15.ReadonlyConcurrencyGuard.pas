unit DLT.T4fs15.ReadonlyConcurrencyGuard;

/// <summary>Twin of run_readonly_concurrency_guard.ps1: a READ-ONLY verb must never fail with "database is locked" because another connection held a lock for a moment, and must never write to the index it reads. (1) A reader WAITS for a held lock: the test takes the byte-range lock SQLite's Windows VFS takes for EXCLUSIVE (510 bytes at 0x40000002), starts the verb (sql, query, top, graph), releases the lock after 1500 ms; the verb exits 0, prints, and never says "database is locked". (2) Seven read verbs (sql, query, top, graph, query hints, diff, --selftest-schema) leave the WAL header (bytes 18/19 = 2,2), the DB bytes and the -wal unchanged. (3) 12 processes x 25 concurrent `sql` calls all complete with exit 0 and a "n" column, and leave the DB bytes unchanged. (4) A pre-migration (v12, WAL) DB is refused by `query` with "schema v12 &lt; v..." and exit nonzero and is NOT migrated by `query` or `sql` (bytes and header 2,2 unchanged).</summary>
/// <remarks>Twin of run_readonly_concurrency_guard.ps1, check for check (3 + 4 x 3 + 7 x 3 + 3 + 6 = 45 checks; loop labels are recorded once per case under the case name). The runner's -SourceDb arm (a big caller DB) is not exercised, as in the default run: the scratch fixture index is built. The held lock is LockFile on the scratch DB; the reader is a live child (TT4fPipe); the 300 stress calls run on 12 threads, each spawning 25 engines (TDLProcess). The v12 fixture DB is built with FireDAC SQLite (WAL). PowerShell -match is case-insensitive (roIgnoreCase). Category T4fs15.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_readonly_concurrency_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs15')]
  TDLT4fs15ReadonlyConcurrencyGuardTest = class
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
    procedure T1S15ReadonlyConcurrencyCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.Hash,
  System.Threading,
  System.RegularExpressions,
  Winapi.Windows,
  Data.DB,
  FireDAC.Comp.Client,
  FireDAC.Stan.Def,
  FireDAC.Stan.Async,
  FireDAC.Phys.SQLite,
  FireDAC.DApt,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  Procs = 12;
  Calls = 25;
  LockHoldMs = 1500;
  SharedFirst = $40000002;
  SharedSize = 510;
  ReaderWaitMs = 60000;
  CountSql = 'SELECT COUNT(*) AS n FROM files';
  FixtureText = 'unit Fixture;'#13#10#13#10'interface'#13#10#13#10'type'#13#10'  TFoo = class'#13#10'  public'#13#10'    function Greet: string;'#13#10'  end;'#13#10#13#10'implementation'#13#10#13#10 +
    'function TFoo.Greet: string;'#13#10'begin'#13#10'  Result := ''hello world from fixture'';'#13#10'end;'#13#10#13#10'end.'#13#10;
  V12Schema =
    'CREATE TABLE schema_meta (key TEXT PRIMARY KEY, value TEXT NOT NULL);' +
    'INSERT INTO schema_meta(key, value) VALUES (''schema_version'', ''12'');' +
    'CREATE TABLE files (id INTEGER PRIMARY KEY, path TEXT NOT NULL UNIQUE, mtime_unix INTEGER NOT NULL, sha256 TEXT NOT NULL, parsed_at INTEGER NOT NULL, language TEXT NOT NULL);' +
    'CREATE TABLE symbols (id INTEGER PRIMARY KEY, file_id INTEGER NOT NULL, parent_id INTEGER, kind TEXT NOT NULL, name TEXT NOT NULL, qualified_name TEXT NOT NULL, start_line INTEGER NOT NULL, ' +
    'start_col INTEGER NOT NULL, end_line INTEGER NOT NULL, end_col INTEGER NOT NULL);';
  IdIndex = 'index fixture exits 0';
  IdWal = 'positive control: the DB under test is WAL (header 2,2)';
  IdAnswers = 'positive control: sql answers with a row';
  IdStress1 = 'stress: 300 of 300 calls completed';
  IdStress2 = 'stress: 0 failed calls';
  IdStress3 = 'stress leaves the DB bytes unchanged';
  IdV12Made = 'v12 fixture DB created';
  IdV12Exit = 'query on a pre-migration DB exits nonzero';
  IdV12Gap = 'query on a pre-migration DB names the schema gap';
  IdV12Query = 'query on a pre-migration DB does NOT migrate it';
  IdV12Sql = 'sql on a pre-migration DB does NOT migrate it';
  IdV12Hdr = 'sql on a pre-migration DB keeps its header';
  LockLabels: array[0..3] of string = ('sql', 'query', 'top', 'graph');

type
  TDb = record
    Work: string;
    Db: string;
    Pristine: string;
    Eng: string;
  end;

{ PowerShell -match: case-insensitive. }
function Rx(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase]);
end;

function Md5Of(const pPath: string): string;
begin
  Result:= THashMD5.GetHashStringFromFile(pPath);
end;

{ "b18,b19" of the 20 header bytes. }
function HeaderBytes(const pPath: string): string;
begin
  var B: TBytes;
  SetLength(B, 20);  // dl:ok magic-literal@6bbd -- REVIEWED 2026-12-09 DTEST4F: 20 = byte count of the runner header compare
  var F: TFileStream:= TFileStream.Create(pPath, fmOpenRead or fmShareDenyNone);
  try
    F.Read(B[0], 20);  // dl:ok stream-read-result-ignored@fd6a, magic-literal@fd6a -- REVIEWED 2026-12-09 DTEST4F: a short read leaves the buffer zeroed and the later compare fails visibly; 20 as above; REVIEWED 2026-12-09 DTEST4F: 20 = byte count of the runner header compare
  finally
    F.Free;
  end;
  Result:= IntToStr(B[18]) + ',' + IntToStr(B[19]);
end;

function WalState(const pDb: string): string;
begin
  var W: string:= pDb + '-wal';
  if TFile.Exists(W) then Result:= 'len=' + IntToStr(TFile.GetSize(W)) + ' md5=' + Md5Of(W)  // dl:ok ifthen-to-if-expression@beaa -- REVIEWED 2026-12-09 DTEST4F: else-branch differs in side effects; kept in runner shape
  else Result:= 'absent';
end;

procedure ResetDb(const pD: TDb);
begin
  for var Side: string in [pD.Db + '-wal', pD.Db + '-shm'] do
    if TFile.Exists(Side) then TFile.Delete(Side);  // dl:ok stat-gated-destructive@8cab -- REVIEWED 2026-12-09 DTEST4F: scratch -wal/-shm cleanup on a local temp DB, no network stat
  TFile.Copy(pD.Pristine, pD.Db, True);
  if TFile.Exists(pD.Pristine + '-wal') then TFile.Copy(pD.Pristine + '-wal', pD.Db + '-wal', True);
end;

{ One ReaderWaitsForLock call: the verb runs while the EXCLUSIVE-equivalent range is held for LockHoldMs. }
procedure ReaderWaitsForLock(pRec: TC4Rec; const pD: TDb; const pLabel: string; const pVerbArgs: array of string);
begin
  var Exit0: Integer:= -1;
  var Out0: string;
  var Err0: string;
  var Fs: TFileStream:= TFileStream.Create(pD.Db, fmOpenReadWrite or fmShareDenyNone);
  try
    if not LockFile(Fs.Handle, SharedFirst, 0, SharedSize, 0) then RaiseLastOSError;
    var P: TT4fPipe:= TT4fPipe.Create(pD.Eng, pVerbArgs, pD.Work);
    try
      P.CloseStdIn;
      Sleep(LockHoldMs);
      UnlockFile(Fs.Handle, SharedFirst, 0, SharedSize, 0);
      if P.WaitExit(ReaderWaitMs) then Exit0:= P.ExitCode;
      Out0:= P.ReadToEnd(ReaderWaitMs);
      Err0:= P.StdErr;
    finally
      P.Free;
    end;
  finally
    Fs.Free;
  end;
  pRec.Add(pLabel + ' waits out a ' + IntToStr(LockHoldMs) + ' ms lock and exits 0', Exit0 = 0, 'exit=' + IntToStr(Exit0) + ' stderr=' + Err0.Trim);
  pRec.Add(pLabel + ' printed its result', Out0.Trim.Length > 0);
  pRec.Add(pLabel + ' did not report ''database is locked''', not (Out0 + Err0).Contains('database is locked'));
end;

{ One stress worker: Calls sequential sql calls into the slot's cells (the arrays are shared references). }
function MakeWorker(pSlot: Integer; const pD: TDb; pDone: TArray<Boolean>; pBad: TArray<string>): TThread;
begin
  Result:= TThread.CreateAnonymousThread(procedure
    begin
      for var I: Integer:= 0 to Calls - 1 do
        try
          var R: TDLProcResult:= TDLProcess.Run(pD.Eng, ['sql', '--db', pD.Db, '--query', CountSql, '--format', 'json'], pD.Work);
          if (R.ExitCode <> 0) or not Rx(R.Both, '"n"') then pBad[pSlot * Calls + I]:= R.Both;
          pDone[pSlot * Calls + I]:= True;
        except  // dl:ok try-except-swallowed@c9db -- REVIEWED 2026-12-09 DTEST4F: the exception text is recorded in pBad and fails the check
          on E: Exception do pBad[pSlot * Calls + I]:= E.ClassName + ': ' + E.Message;
        end;
    end);
end;
procedure MakeV12(const pDb: string);
begin
  TFile.WriteAllBytes(pDb, nil);
  var C: TFDConnection:= TFDConnection.Create(nil);
  try
    C.DriverName:= 'SQLite';
    C.Params.Values['Database']:= pDb;
    C.Params.Values['JournalMode']:= 'WAL';
    C.LoginPrompt:= False;
    C.Open;
    C.ExecSQL(V12Schema);
    C.Close;
  finally
    C.Free;
  end;
end;

function RawLabel(const pArgs: TArray<string>): string;
begin
  Result:= pArgs[0];
  if Length(pArgs) > 1 then Result:= Result + ' ' + pArgs[1];
end;

function AllIds: TArray<string>;
begin
  Result:= [IdIndex, IdWal, IdAnswers];
  for var L: string in LockLabels do
    Result:= Result + [L + ' waits out a ' + IntToStr(LockHoldMs) + ' ms lock and exits 0', L + ' printed its result', L + ' did not report ''database is locked'''];
  for var L: string in ['sql --db', 'query --name', 'top --db', 'graph --db', 'query hints', 'diff --db', '--selftest-schema --db'] do
    Result:= Result + [L + ' keeps the WAL header', L + ' leaves the DB bytes unchanged', L + ' leaves the -wal unchanged'];
  Result:= Result + [IdStress1, IdStress2, IdStress3, IdV12Made, IdV12Exit, IdV12Gap, IdV12Query, IdV12Sql, IdV12Hdr];
end;

procedure TDLT4fs15ReadonlyConcurrencyGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs15-roconc');
  try
    var D: TDb;
    D.Eng:= TT3.Exe;
    D.Work:= Fx.Work;
    D.Db:= TT4fDb.Guard(Fx.P('ro.sqlite'));
    D.Pristine:= TT4fDb.Guard(Fx.P('pristine.sqlite'));
    Fx.Put('src\Fixture.pas', FixtureText);
    var Idx: TDLProcResult:= TDLProcess.Run(D.Eng, ['index', Fx.P('src'), '--db', D.Db], D.Work);
    FRec.Add(IdIndex, Idx.ExitCode = 0, Idx.Both);
    TFile.Copy(D.Db, D.Pristine);
    if TFile.Exists(D.Db + '-wal') then TFile.Copy(D.Db + '-wal', D.Pristine + '-wal');
    var HdrBase: string:= HeaderBytes(D.Db);
    FRec.Add(IdWal, HdrBase = '2,2', 'header=' + HdrBase);
    var Expected: TDLProcResult:= TDLProcess.Run(D.Eng, ['sql', '--db', D.Db, '--query', CountSql, '--format', 'json'], D.Work);
    FRec.Add(IdAnswers, (Expected.ExitCode = 0) and Rx(Expected.StdOut, '\d'), Expected.StdOut);
    var Md5Base: string:= Md5Of(D.Db);
    var WalBase: string:= WalState(D.Db);

    // 1. a reader WAITS for a held lock instead of failing
    ReaderWaitsForLock(FRec, D, 'sql', ['sql', '--db', D.Db, '--query', CountSql, '--format', 'json']);
    ReaderWaitsForLock(FRec, D, 'query', ['query', '--name', 'TFoo', '--db', D.Db]);
    ReaderWaitsForLock(FRec, D, 'top', ['top', '--db', D.Db, '--limit', '3']);
    ReaderWaitsForLock(FRec, D, 'graph', ['graph', '--db', D.Db]);

    // 2. read verbs leave the bytes, the -wal and the WAL header alone
    var Raw: TArray<TArray<string>>:= [
      ['sql', '--db', D.Db, '--query', CountSql],
      ['query', '--name', 'TFoo', '--db', D.Db],
      ['top', '--db', D.Db, '--limit', '3'],
      ['graph', '--db', D.Db],
      ['query', 'hints', '--db', D.Db],
      ['diff', '--db', D.Db, '--db', D.Db],
      ['--selftest-schema', '--db', D.Db]];
    for var A: TArray<string> in Raw do
    begin
      ResetDb(D);
      TDLProcess.Run(D.Eng, A, D.Work);
      var Lbl: string:= RawLabel(A);
      FRec.Add(Lbl + ' keeps the WAL header', HeaderBytes(D.Db) = HdrBase, 'was=' + HdrBase + ' now=' + HeaderBytes(D.Db));
      FRec.Add(Lbl + ' leaves the DB bytes unchanged', Md5Of(D.Db) = Md5Base);
      FRec.Add(Lbl + ' leaves the -wal unchanged', WalState(D.Db) = WalBase, 'was=' + WalBase + ' now=' + WalState(D.Db));
    end;

    // 3. the reported load: Procs x Calls concurrent sql readers
    ResetDb(D);
    var Done: TArray<Boolean>;
    var BadOut: TArray<string>;
    SetLength(Done, Procs * Calls);
    SetLength(BadOut, Procs * Calls);
    var Tasks: TArray<TThread>;
    SetLength(Tasks, Procs);
    for var T: Integer:= 0 to Procs - 1 do Tasks[T]:= MakeWorker(T, D, Done, BadOut);
    for var Th: TThread in Tasks do Th.FreeOnTerminate:= False;
    for var Th: TThread in Tasks do Th.Start;
    for var Th: TThread in Tasks do
    begin
      Th.WaitFor;
      Th.Free;
    end;
    var Completed: Integer:= 0;
    var Bad: Integer:= 0;
    var FirstBad: string:= '';
    for var K: Integer:= 0 to High(Done) do
    begin
      if Done[K] then Inc(Completed)
      else if (BadOut[K] <> '') and (FirstBad = '') then FirstBad:= 'not completed: ' + BadOut[K];
      if (Done[K] and (BadOut[K] <> '')) then
      begin
        Inc(Bad);
        if FirstBad = '' then FirstBad:= BadOut[K];
      end;
    end;
    FRec.Add(IdStress1, Completed = Procs * Calls, IntToStr(Completed) + ' of ' + IntToStr(Procs * Calls) + ' ' + FirstBad);
    FRec.Add(IdStress2, Bad = 0, 'failed=' + IntToStr(Bad) + ' first=' + FirstBad);
    FRec.Add(IdStress3, Md5Of(D.Db) = Md5Base);

    // 4. a pre-migration DB is REFUSED by a store reader, and NOT migrated
    var V12: string:= TT4fDb.Guard(Fx.P('v12.sqlite'));
    MakeV12(V12);
    FRec.Add(IdV12Made, TFile.Exists(V12));
    var V12Md5: string:= Md5Of(V12);
    var Q: TDLProcResult:= TDLProcess.Run(D.Eng, ['query', '--name', 'TFoo', '--db', V12], D.Work);
    FRec.Add(IdV12Exit, Q.ExitCode <> 0, 'exit=' + IntToStr(Q.ExitCode));
    FRec.Add(IdV12Gap, Rx(Q.Both, 'schema v12 < v\d+'), Q.Both);
    FRec.Add(IdV12Query, Md5Of(V12) = V12Md5);
    TDLProcess.Run(D.Eng, ['sql', '--db', V12, '--query', 'SELECT COUNT(*) FROM files'], D.Work);
    FRec.Add(IdV12Sql, Md5Of(V12) = V12Md5);
    FRec.Add(IdV12Hdr, HeaderBytes(V12) = '2,2', 'header=' + HeaderBytes(V12));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs15ReadonlyConcurrencyGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs15ReadonlyConcurrencyGuardTest.T1S15ReadonlyConcurrencyCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S15ReadonlyConcurrencyCheck', AllIds);
  TDUnitX.RegisterTestFixture(TDLT4fs15ReadonlyConcurrencyGuardTest);

end.
