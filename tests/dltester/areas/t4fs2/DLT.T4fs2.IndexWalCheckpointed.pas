unit DLT.T4fs2.IndexWalCheckpointed;

/// <summary>Twin of run_index_wal_checkpointed.ps1 (5e4d6c6 follow-up): a COMPLETED index run leaves a database that is self-contained in the
/// .sqlite file without its -wal / -shm sidecars. A resident `index --project App.dpr --watch` run is held open on a scratch project
/// (two members plus a loose unit); once it carries 3 files and a scan_type the .sqlite is copied ALONE -- the copy must carry
/// scan_type=project and the indexed rows, and a FOLDER index into it is still refused (and not reported as unstamped). CONTROL A: the live DB
/// still refuses a folder and is not widened; CONTROL B: a one-shot run's copy refuses too.</summary>
/// <remarks>One test per Check line of the runner (9). The scratch project is a TC4Fx folder with its own proj\_D-RAG\App.sqlite (not a
/// real index location); the resident engine is a TT4fPipe child (job-object killed at the end, also on failure). Every other engine call is
/// spawned. Category t4fs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_index_wal_checkpointed.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs2')]
  TDLT4fs2IndexWalCheckpointedTest = class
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
    procedure T1IndexWalCheckpointedCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  System.Diagnostics,
  DLT.Process,
  DLT.T4f.Common,
  DLT.T4fs2.Common;

const
  MEMBER_A = '''
    unit uMemberA;
    interface
    procedure MemberAThing;
    implementation
    procedure MemberAThing;
    begin
    end;
    end.
    ''';
  MEMBER_B = '''
    unit uMemberB;
    interface
    procedure MemberBThing;
    implementation
    procedure MemberBThing;
    begin
    end;
    end.
    ''';
  LOOSE = '''
    unit uLooseNotAMember;
    interface
    procedure LooseThing;
    implementation
    procedure LooseThing;
    begin
    end;
    end.
    ''';
  APP_DPR = '''
    program App;
    uses
      uMemberA in 'uMemberA.pas',
      uMemberB in 'uMemberB.pas';
    begin
    end.
    ''';
  WAIT_SEC = 120;
  POLL_MS = 400;
  MEMBERS = 3;
  ID_READY = 'the resident run completed and stamped (read WITH sidecars)';

function ScanTypeOf(pFx: TC4Fx; const pDb: string): string;
begin
  var J: string:= TS2.Txt(pFx, ['sql', '--query', 'SELECT value FROM schema_meta WHERE key=''scan_type''', '--db', TT4fDb.Guard(pDb), '--json']);
  var M: TMatch:= TRegEx.Match(J, '"rows"\s*:\s*\[\s*\[\s*"([^"]*)"');
  Result:= (if M.Success then M.Groups[1].Value else '');
end;

function FileCountOf(pFx: TC4Fx; const pDb: string): Integer;
begin
  var J: string:= TS2.Txt(pFx, ['sql', '--query', 'SELECT COUNT(*) AS n FROM files', '--db', TT4fDb.Guard(pDb), '--json']);
  var M: TMatch:= TRegEx.Match(J, '"rows"\s*:\s*\[\s*\[\s*(\d+)');
  Result:= (if M.Success then StrToInt(M.Groups[1].Value) else -1);
end;

procedure PutProject(pFx: TC4Fx; const pDir: string);
begin
  pFx.Put(pDir + '\uMemberA.pas', MEMBER_A);
  pFx.Put(pDir + '\uMemberB.pas', MEMBER_B);
  pFx.Put(pDir + '\uLooseNotAMember.pas', LOOSE);
  pFx.Put(pDir + '\App.dpr', APP_DPR);
  TDirectory.CreateDirectory(pFx.P(pDir + '\_D-RAG'));
end;

procedure TDLT4fs2IndexWalCheckpointedTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs2wal');
  try
    PutProject(Fx, 'proj');
    var Proj: string:= Fx.P('proj');
    var Db: string:= TT4fDb.Guard(Fx.P('proj\_D-RAG\App.sqlite'));
    var Watcher: TT4fPipe:= TT4fPipe.Create(TS2.Exe, ['index', '--project', Fx.P('proj\App.dpr'), '--db', Db, '--watch', '--interval', '600'], Fx.Work);
    try
      var Ready: Boolean:= False;
      var Sw: TStopwatch:= TStopwatch.StartNew;
      while Sw.Elapsed.TotalSeconds < WAIT_SEC do
      begin
        if (FileCountOf(Fx, Db) = MEMBERS) and (ScanTypeOf(Fx, Db) <> '') then
        begin
          Ready:= True;
          Break;
        end;
        Sleep(POLL_MS);
      end;
      FRec.Add(ID_READY, Ready, 'the watcher never reached 3 files + scan_type in 120 s -- the fixture did not run, so nothing below is evidence');
      if Ready then
      begin
        var LiveN: Integer:= FileCountOf(Fx, Db);
        var LiveSt: string:= ScanTypeOf(Fx, Db);
        var Live: TDLProcResult:= TS2.Go(Fx, ['index', Proj, '--db', Db]);
        FRec.Add('CONTROL A: the LIVE database (sidecars present) still refuses a folder',
          (Live.ExitCode <> 0) and TS2.Rx(Live.Both, 'refusing to index a FOLDER'), 'exit=' + IntToStr(Live.ExitCode));
        FRec.Add('CONTROL A: and the live scope was not widened', FileCountOf(Fx, Db) = LiveN, 'was ' + IntToStr(LiveN) + ', now ' + IntToStr(FileCountOf(Fx, Db)));
        TDirectory.CreateDirectory(Fx.P('copy'));
        var Copy: string:= Fx.P('copy\App.sqlite');
        TFile.Copy(Db, Copy, True);
        FRec.Add('the copy really is sidecar-free (fixture integrity)', not FileExists(Copy + '-wal'), 'a -wal came along, so this is not the copy the defect is about');
        var StCopy: string:= ScanTypeOf(Fx, Copy);
        FRec.Add('the .sqlite-only copy carries scan_type=project', StCopy = 'project', 'got ''' + StCopy + ''' (live said ''' + LiveSt + ''')');
        var NCopy: Integer:= FileCountOf(Fx, Copy);
        FRec.Add('the .sqlite-only copy carries the indexed rows', NCopy = LiveN, 'copy=' + IntToStr(NCopy) + ' live=' + IntToStr(LiveN));
        var CopyRun: TDLProcResult:= TS2.Go(Fx, ['index', Proj, '--db', Copy]);
        FRec.Add('a FOLDER into the copied project DB is still refused', CopyRun.ExitCode <> 0, 'exit=' + IntToStr(CopyRun.ExitCode));
        FRec.Add('and it did NOT report the database as unstamped', not TS2.Rx(CopyRun.Both, 'records no scan_type'));
      end;
    finally
      Watcher.Free;
    end;
    // ---- CONTROL B
    PutProject(Fx, 'oneshot');
    var OsDb: string:= TT4fDb.Guard(Fx.P('oneshot\_D-RAG\App.sqlite'));
    TS2.Go(Fx, ['index', '--project', Fx.P('oneshot\App.dpr'), '--db', OsDb]);
    TDirectory.CreateDirectory(Fx.P('oneshot-copy'));
    var OsCopy: string:= Fx.P('oneshot-copy\App.sqlite');
    TFile.Copy(OsDb, OsCopy, True);
    var Os: TDLProcResult:= TS2.Go(Fx, ['index', Fx.P('oneshot'), '--db', OsCopy]);
    FRec.Add('CONTROL B: a ONE-SHOT run''s .sqlite-only copy also still refuses', (Os.ExitCode <> 0) and TS2.Rx(Os.Both, 'refusing to index a FOLDER'),
      'exit=' + IntToStr(Os.ExitCode));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs2IndexWalCheckpointedTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLT4fs2IndexWalCheckpointedTest.T1IndexWalCheckpointedCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1IndexWalCheckpointedCheck', [
    ID_READY, 'CONTROL A: the LIVE database (sidecars present) still refuses a folder', 'CONTROL A: and the live scope was not widened',
    'the copy really is sidecar-free (fixture integrity)', 'the .sqlite-only copy carries scan_type=project', 'the .sqlite-only copy carries the indexed rows',
    'a FOLDER into the copied project DB is still refused', 'and it did NOT report the database as unstamped',
    'CONTROL B: a ONE-SHOT run''s .sqlite-only copy also still refuses']);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4fs2IndexWalCheckpointedTest);

end.
