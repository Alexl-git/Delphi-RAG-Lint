unit DLT.T4fs12.LibraryReadiness;

/// <summary>Twin of run_library_readiness.ps1 (library-first resolve, lane lf-ready): the indexer probes the platform library BEFORE the walk and says whether it is READY. One library fixture and six states made by editing COPIES of it: ready (positive control: READY line, library opened, sites bind), missing, rebuilding, stale extractor, old schema and never-completed (each prints "NOT READY -- reason", continues with exit 0, prints "library: PENDING", opens nothing, binds nothing); --require-library on a not-ready library exits 2 with an ERROR and walks nothing; --wait-library 1 with DRAGLINT_LIBRARY_POLL_MS=1000 polls at least twice and, once the library copy is made ready mid-wait, opens it and binds.</summary>
/// <remarks>Twin of run_library_readiness.ps1, check for check: 38 labels (the five not-ready states are the runner's loop: 5 labels each, multiplicity 5 per pattern). Hermetic engine copy with its own drag-lint.json on scratch folders; the library state edits (schema_meta) go through FireDAC on the scratch copy only. The --wait-library run is a live child (TT4fPipe) so the library copy can be completed while it polls. Category t4fs12.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_library_readiness.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs12')]
  TDLT4fs12LibraryReadinessTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check label.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1LibraryReadinessCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  System.Classes,
  System.StrUtils,
  Winapi.Windows,
  DLT.T3s1.Common,
  DLT.WorkDir,
  DLT.T4f.Common,
  DLT.T4fs12.H2Common;

type
  TCase = record
    Mode: string;
    Why: string;
  end;

const
  LabFixture = 'library fixture indexed';
  LabReadyExit = 'ready: exit 0 and project DB written';
  LabReadyLine = 'ready: "library: ... READY" printed before the walk';
  LabReadyOpen = 'ready: the library is opened';
  LabReadyBind = 'ready: sites bind (external_target filled)';
  LabReadyNoPend = 'ready: no PENDING line';
  LabReqExit2 = '--require-library, not ready: exit 2';
  LabReqError = '--require-library, not ready: ERROR names the reason';
  LabReqNothing = '--require-library, not ready: nothing walked (no files indexed)';
  LabReqReady = '--require-library, ready: exit 0';
  LabWaitPoll = '--wait-library: polled at least twice';
  LabWaitOpen = '--wait-library: library ready after the wait -> opened';
  LabWaitBind = '--wait-library: sites bind';
  SfxContinues = ': run continues (exit 0, project DB written)';
  SfxNotReady = ': NOT READY with the reason';
  SfxPending = ': says it is marked pending / PENDING summary';
  SfxNotOpened = ': the library is NOT opened';
  SfxNothing = ': nothing bound';
  ExtCount = 'select count(*) from refs where external_target is not null and external_target <> ''''  ';
  DetailLen = 300;
  ModeRebuilding = 0;
  ModeStale = 1;
  ModeSchema = 2;
  ModeNever = 3;
  PollMs = '1000';
  PollVar = 'DRAGLINT_LIBRARY_POLL_MS';
  WaitLineMs = 900000;
  PollGraceMs = 3000;
  WaitExitMs = 120000;
  ReadLineStepMs = 200;
  Cases: array[0..4] of TCase = (
    (Mode: 'missing'; Why: 'no library index file'),
    (Mode: 'rebuilding'; Why: 'rebuild in progress'),
    (Mode: 'stale'; Why: 'stale-extractor'),
    (Mode: 'schema'; Why: 'schema v'),
    (Mode: 'never'; Why: 'no completed walk'));

procedure SetLibMode(const pDb, pMode: string);
begin
  case IndexText(pMode, ['rebuilding', 'stale', 'schema', 'never']) of
    ModeRebuilding: TH12.Exec(pDb, 'insert or replace into schema_meta(key,value) values(''rebuild_in_progress'',''1'')');
    ModeStale:
      begin
        var Limbs: TArray<string>:= TH12.Scalar(pDb, 'select value from schema_meta where key=''indexer_fingerprint''').Split([';']);
        Limbs[0]:= 'v=0.0.1';
        TH12.ExecValue(pDb, 'update schema_meta set value=:v where key=''indexer_fingerprint''', string.Join(';', Limbs));
      end;
    ModeSchema: TH12.Exec(pDb, 'update schema_meta set value=''1'' where key=''schema_version''');
    ModeNever: TH12.Exec(pDb, 'delete from schema_meta where key in (''indexer_fingerprint'',''indexed_at_unix'')');
  end;
end;
procedure TDLT4fs12LibraryReadinessTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var L: TH12Layout:= TH12.XtLayout('t4fs12-libready');
  try
    var Exe: string:= TH12.NewEngine(TT3.Exe, L.Eng, '');
    var O: string:= L.Out.Replace('\', '/');
    TH12.Ascii(TPath.Combine(L.Eng, 'drag-lint.json'),
      '{'#10'  "settings": { "defaultPlatform": "Win64", "maxJobs": 1 },'#10 +
      '  "indexes": { "outDir": "' + O + '", "sections": ['#10 +
      '    { "name": "Library", "db": "library-{platform}.sqlite", "source": "registry-libraries", "platforms": ["Win64"] },'#10 +
      '    { "name": "ProjOn", "db": "projon.sqlite", "include": ["' + L.App.Replace('\', '/') + '/App.dpr"], "libraryResolve": true }'#10 +
      '  ] }'#10'}'#10);
    var LibDb: string:= TPath.Combine(L.Out, 'library-Win64.sqlite');
    var Good: string:= TPath.Combine(L.Root, 'library-good.sqlite');
    var ProjDb: string:= TPath.Combine(L.Out, 'projon.sqlite');
    var Dpr: string:= TPath.Combine(L.App, 'App.dpr');
    var Code: Integer;
    var Txt: string;

    var Fresh: TProc<string>:=
      procedure(pMode: string)
      begin
        for var F: string in [LibDb, LibDb + '-wal', LibDb + '-shm', ProjDb, ProjDb + '-wal', ProjDb + '-shm'] do
          System.SysUtils.DeleteFile(F);
        if pMode <> 'missing' then
          TFile.Copy(Good, LibDb, True);
        if (pMode = 'rebuilding') or (pMode = 'stale') or (pMode = 'schema') or (pMode = 'never') then
          SetLibMode(LibDb, pMode);
      end;

    TH12.Both(Exe, ['index', L.Lib, '--db', Good, '--platform', 'Win64'], L.Cwd, Code);
    FRec.Add(LabFixture, TFile.Exists(Good) and (Code = 0));

    Fresh('ready');
    Txt:= TH12.Both(Exe, ['index', '--project', Dpr], L.Cwd, Code);
    FRec.Add(LabReadyExit, (Code = 0) and TFile.Exists(ProjDb), Copy(Txt, 1, DetailLen));
    FRec.Add(LabReadyLine, TH12.Match(Txt, 'library: .*library-Win64\.sqlite \(Win64\) READY'), Copy(Txt, 1, DetailLen));
    FRec.Add(LabReadyOpen, TH12.Match(Txt, '\+ library-db .*library-Win64\.sqlite'), Copy(Txt, 1, DetailLen));
    FRec.Add(LabReadyBind, TH12.Num(Exe, ProjDb, ExtCount, L.Cwd) > 0);
    FRec.Add(LabReadyNoPend, not TH12.Match(Txt, 'library: PENDING'), Copy(Txt, 1, DetailLen));

    for var C: TCase in Cases do
    begin
      Fresh(C.Mode);
      Txt:= TH12.Both(Exe, ['index', '--project', Dpr], L.Cwd, Code);
      FRec.Add(C.Mode + SfxContinues, (Code = 0) and TFile.Exists(ProjDb), Copy(Txt, 1, DetailLen));
      FRec.Add(C.Mode + SfxNotReady, TH12.Match(Txt, 'NOT READY -- ' + TRegEx.Escape(C.Why)), Copy(Txt, 1, DetailLen));
      FRec.Add(C.Mode + SfxPending, TH12.Match(Txt, 'marked pending') and TH12.Match(Txt, 'library: PENDING'), Copy(Txt, 1, DetailLen));
      FRec.Add(C.Mode + SfxNotOpened, not TH12.Match(Txt, '\+ library-db'), Copy(Txt, 1, DetailLen));
      FRec.Add(C.Mode + SfxNothing, TH12.Num(Exe, ProjDb, ExtCount, L.Cwd) = 0);
    end;

    Fresh('rebuilding');
    Txt:= TH12.Both(Exe, ['index', '--project', Dpr, '--require-library'], L.Cwd, Code);
    FRec.Add(LabReqExit2, Code = 2, Copy(Txt, 1, DetailLen));
    FRec.Add(LabReqError, TH12.Match(Txt, 'ERROR: library: .*NOT READY -- rebuild in progress'), Copy(Txt, 1, DetailLen));
    FRec.Add(LabReqNothing, (not TFile.Exists(ProjDb)) or (TH12.Num(Exe, ProjDb, 'select count(*) from files', L.Cwd) = 0));
    Fresh('ready');
    Txt:= TH12.Both(Exe, ['index', '--project', Dpr, '--require-library'], L.Cwd, Code);
    FRec.Add(LabReqReady, Code = 0, Copy(Txt, 1, DetailLen));

    Fresh('rebuilding');
    SetEnvironmentVariable(PollVar, PollMs);
    try
      var Pipe: TT4fPipe:= TT4fPipe.Create(Exe, ['index', '--project', Dpr, '--wait-library', '1'], L.Cwd);
      try
        var Seen: string:= '';
        var Line: string;
        var Deadline: UInt64:= TThread.GetTickCount64 + WaitLineMs;
        while (not TH12.Match(Seen, 'library: waiting')) and (TThread.GetTickCount64 < Deadline) do
          if Pipe.ReadLine(ReadLineStepMs, Line) then
            Seen:= Seen + Line + #10
          else if Pipe.WaitExit(0) then
            Break;
        Sleep(PollGraceMs);
        TFile.Copy(Good, LibDb, True);
        Pipe.WaitExit(WaitExitMs);
        Txt:= Seen + Pipe.ReadToEnd(WaitExitMs);
      finally
        Pipe.Free;
      end;
    finally
      SetEnvironmentVariable(PollVar, nil);
    end;
    FRec.Add(LabWaitPoll, TH12.Cnt(Txt, 'library: waiting') >= 2, Copy(Txt, 1, DetailLen));
    FRec.Add(LabWaitOpen, TH12.Match(Txt, '\+ library-db .*library-Win64\.sqlite'), Copy(Txt, 1, DetailLen));
    FRec.Add(LabWaitBind, TH12.Num(Exe, ProjDb, ExtCount, L.Cwd) > 0);
  finally
    TDLWorkDir.Drop(L.Root);
  end;
end;

procedure TDLT4fs12LibraryReadinessTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs12LibraryReadinessTest.T1LibraryReadinessCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

function ReadinessIds: TArray<string>;
begin
  Result:= [LabFixture, LabReadyExit, LabReadyLine, LabReadyOpen, LabReadyBind, LabReadyNoPend];
  for var C: TCase in Cases do
    Result:= Result + [C.Mode + SfxContinues, C.Mode + SfxNotReady, C.Mode + SfxPending, C.Mode + SfxNotOpened, C.Mode + SfxNothing];
  Result:= Result + [LabReqExit2, LabReqError, LabReqNothing, LabReqReady, LabWaitPoll, LabWaitOpen, LabWaitBind];
end;

initialization
  TC4Registry.Add('T1LibraryReadinessCheck', ReadinessIds);
  TDUnitX.RegisterTestFixture(TDLT4fs12LibraryReadinessTest);

end.
