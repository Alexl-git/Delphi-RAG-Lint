unit DLT.T4fs13.UnwithDiskProof;

/// <summary>Twin of run_unwith_disk_proof.ps1 (1.52.3 UNWITH-DISK): the unwith AFTER proof that the with fixer of `lint --fix` runs never writes the user's source file; the rewrite is proven on a COPY in the run's scratch folder. A directory watcher on the fixture copy counts every write to UwCases.pas while the command runs: (a) a dry run writes nothing and the proof holds, (b) an apply whose proof declines (seam DRAGLINT_UNWITH_TEST_SKIP_PREFIX=Count) writes nothing and names rebind-after, (c) an apply whose proof holds lands the rewrite.</summary>
/// <remarks>Twin of run_unwith_disk_proof.ps1, check for check: 12 labels in the runner's order. The runner's .NET FileSystemWatcher is a ReadDirectoryChangesW watcher on the folder (filter file name, size, last write, creation; a change, delete or rename of UwCases.pas counts as one event, as the runner's Changed / Deleted / Renamed subscriptions do). The runner's -LibraryDb default (library-Win64-D13.sqlite) is passed as ONE scratch copy (TT4fDb.ScratchCopy); a missing library is the runner's SKIP (Assert.Pass). Every project is a fresh copy of tests\fixtures\refactor\unwith indexed with the private engine. Category t4fs13.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_unwith_disk_proof.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs13')]
  TDLT4fs13UnwithDiskProofTest = class
  strict private
    FRec: TC4Rec;
    FSkip: Boolean;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check label.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1UnwithDiskProofCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Winapi.Windows,
  DLT.Paths,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.WorkDir,
  DLT.T4fs12.H2Common;

const
  LibrarySource = 'C:\Projects\.drag-lint\library-Win64-D13.sqlite';  // dl:ok hardcoded-absolute-path@0f09 -- REVIEWED 2026-12-09 DTEST4F: the runner's own -LibraryDb default; only copied (TT4fDb.ScratchCopy), never given to an engine
  SkipVar = 'DRAGLINT_UNWITH_TEST_SKIP_PREFIX';
  HiddenVar = 'UW_HIDDEN';
  CasesFile = 'UwCases.pas';
  DeliverMs = 500;
  WatchBufBytes = 65536;
  ActRemoved = 2;
  ActModified = 3;
  ActRenamedOld = 4;
  ActRenamedNew = 5;
  FilterAll = FILE_NOTIFY_CHANGE_FILE_NAME or FILE_NOTIFY_CHANGE_SIZE or FILE_NOTIFY_CHANGE_LAST_WRITE or $00000040;
  LabADry = '(a) dry run: no write event on the source during the run';
  LabABytes = '(a) dry run: bytes unchanged';
  LabAStamp = '(a) dry run: last-write time unchanged';
  LabAProof = '(a) dry run: the proof held (no declined note)';
  LabAEdit = '(a) dry run: the proposed edit qualifies the members';
  LabBDry = '(b) declined apply: no write event on the source during the run';
  LabBBytes = '(b) declined apply: bytes unchanged';
  LabBStamp = '(b) declined apply: last-write time unchanged';
  LabBCatch = '(b) the proof on the copy still catches the rebind';
  LabCGone = '(c) apply: the with is gone';
  LabCPrefix = '(c) apply: the members carry their prefix';
  LabCWritten = '(c) apply: the source was written';

type
  /// <summary>One FILE_NOTIFY_INFORMATION record of ReadDirectoryChangesW.</summary>
  TNotifyRecord = record
    NextEntryOffset: DWORD;
    Action: DWORD;
    FileNameLength: DWORD;
    FileName: array[0..0] of WideChar;
  end;
  PNotifyRecord = ^TNotifyRecord;

  /// <summary>Counts changes, deletes and renames of one file in one folder (the runner's FileSystemWatcher on UwCases.pas): one overlapped ReadDirectoryChangesW whose kernel-side buffer queues the events until Finish drains them.</summary>
  TFileWatch = class
  strict private
    FDir: THandle;
    FIo: THandle;
    FName: string;
    FCount: Integer;
    FBuf: Pointer;
    FOv: TOverlapped;
    function Arm: Boolean;
    procedure Tally(pBytes: DWORD);
  public
    /// <summary>Opens the folder and arms the first read.</summary>
    /// <param name="pDir">Folder to watch (not recursive).</param>
    /// <param name="pName">File name to count events for.</param>
    constructor Create(const pDir, pName: string);
    /// <summary>Drains the queued events, stops watching and frees the handles.</summary>
    /// <returns>The events counted.</returns>
    function Finish: Integer;
  end;

  /// <summary>The run: engine, scratch library and the folder of the fixture copies.</summary>
  TRun = record
    Exe: string;
    Lib: string;
    Work: string;
  end;

constructor TFileWatch.Create(const pDir, pName: string);
begin
  inherited Create;
  FName:= pName;
  GetMem(FBuf, WatchBufBytes);
  FDir:= CreateFile(PChar(pDir), FILE_LIST_DIRECTORY, FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE, nil, OPEN_EXISTING,
    FILE_FLAG_BACKUP_SEMANTICS or FILE_FLAG_OVERLAPPED, 0);
  if FDir = INVALID_HANDLE_VALUE then
    RaiseLastOSError;
  FIo:= CreateEvent(nil, True, False, nil);
  if not Arm then
    RaiseLastOSError;
end;

function TFileWatch.Arm: Boolean;
begin
  FillChar(FOv, SizeOf(FOv), 0);
  FOv.hEvent:= FIo;
  ResetEvent(FIo);  // dl:ok ignored-must-use-result@5be0 -- REVIEWED 2026-12-09 DTEST4F: cleanup Win32 call; a failure is not actionable
  Result:= ReadDirectoryChangesW(FDir, FBuf, WatchBufBytes, False, FilterAll, nil, @FOv, nil);
end;

procedure TFileWatch.Tally(pBytes: DWORD);
begin
  var Off: DWORD:= 0;
  while Off < pBytes do
  begin
    var R: PNotifyRecord:= PNotifyRecord(PByte(FBuf) + Off);
    var Name: string;
    SetString(Name, PWideChar(@R^.FileName), R^.FileNameLength div SizeOf(WideChar));
    if SameText(Name, FName) and ((R^.Action = ActRemoved) or (R^.Action = ActModified) or (R^.Action = ActRenamedOld) or (R^.Action = ActRenamedNew)) then
      Inc(FCount);
    if R^.NextEntryOffset = 0 then
      Break;
    Inc(Off, R^.NextEntryOffset);
  end;
end;

function TFileWatch.Finish: Integer;
var
  Bytes: DWORD;
begin
  while GetOverlappedResult(FDir, FOv, Bytes, False) do
  begin
    Tally(Bytes);
    if not Arm then
      Break;
  end;
  CancelIo(FDir);
  Result:= FCount;
  CloseHandle(FDir);
  CloseHandle(FIo);
  FreeMem(FBuf);
end;
/// <summary>The file's last-write time as FILETIME ticks (100 ns), read from the attributes only.</summary>
function LastWriteTicks(const pPath: string): Int64;
begin
  var D: TWin32FileAttributeData;
  if not GetFileAttributesEx(PChar(pPath), GetFileExInfoStandard, @D) then
    Exit(-1);
  Result:= (Int64(D.ftLastWriteTime.dwHighDateTime) shl 32) or D.ftLastWriteTime.dwLowDateTime;  // dl:ok magic-literal@c75b -- REVIEWED 2026-12-09 DTEST4F: literal copied from the runner check or fixture
end;

function SameBytes(const pA, pB: TBytes): Boolean;
begin
  Result:= (Length(pA) = Length(pB)) and CompareMem(pA, pB, Length(pA));
end;

/// <summary>The runners' New-Copy: a fresh copy of the fixture, indexed with the private engine.</summary>
function NewCopy(const pRun: TRun; const pName: string): string;
begin
  Result:= TPath.Combine(pRun.Work, pName);
  TDirectory.Copy(TDLPaths.Repo('tests\fixtures\refactor\unwith'), Result);
  SetEnvironmentVariable(HiddenVar, nil);
  var Code: Integer;
  TH12.Both(pRun.Exe, ['index', '--project', TPath.Combine(Result, 'UwDemo.dproj'), '--db', TT4fDb.Guard(TPath.Combine(Result, 'uw.sqlite'))], pRun.Work, Code);
  if Code <> 0 then
    raise EInOutError.Create('index failed in ' + Result);
end;

/// <summary>The runners' With-Line: the 0-based line index of the silent-rebind site (the 1-based line of the with).</summary>
function WithLine(const pDir: string): Integer;
begin
  var Src: TArray<string>:= TH12.Lines(TFile.ReadAllText(TPath.Combine(pDir, CasesFile)));
  for var I: Integer:= 0 to High(Src) do
    if TH12.Match(Src[I], 'silent-rebind ''') then
      Exit(I);
  raise EArgumentException.Create('silent-rebind site not found in the fixture');
end;

/// <summary>The runners' Invoke-Watched: runs the with fix under a watcher.</summary>
/// <param name="pEvents">Receives the number of write events on UwCases.pas.</param>
/// <returns>The merged engine output.</returns>
function InvokeWatched(const pRun: TRun; const pDir: string; pLine: Integer; pApply: Boolean; out pEvents: Integer): string;  // dl:ok boolean-flag-parameter@1a1b -- REVIEWED 2026-12-09 DTEST4F: mirrors the runner -Apply switch
begin
  var W: TFileWatch:= TFileWatch.Create(pDir, CasesFile);
  try
    var Args: TArray<string>:= ['lint', '--in', TPath.Combine(pDir, CasesFile), '--db', TT4fDb.Guard(TPath.Combine(pDir, 'uw.sqlite')), '--library-db', pRun.Lib,
      '--enable', 'with-statement', '--fix', '--fix-line', pLine.ToString, '--no-compile-gate'];
    if pApply then
      Args:= Args + ['--apply'];
    var Code: Integer;
    Result:= string.Join(#10, TH12.Lines(TH12.Both(pRun.Exe, Args, pRun.Work, Code)));
    Sleep(DeliverMs);
  finally
    pEvents:= W.Finish;
    W.Free;
  end;
end;

procedure RunChecks(pRec: TC4Rec; const pRun: TRun);
begin
  var Events: Integer;
  // (a) dry run: the proof runs, holds, and never touches the file
  var D: string:= NewCopy(pRun, 'dry');
  var L: Integer:= WithLine(D);
  var Src: string:= TPath.Combine(D, CasesFile);
  var Before: TBytes:= TFile.ReadAllBytes(Src);
  var Stamp: Int64:= LastWriteTicks(Src);
  var R: string:= InvokeWatched(pRun, D, L, False, Events);
  pRec.Add(LabADry, Events = 0, 'events=' + Events.ToString + ' || ' + R);
  pRec.Add(LabABytes, SameBytes(TFile.ReadAllBytes(Src), Before), '');
  pRec.Add(LabAStamp, LastWriteTicks(Src) = Stamp, '');
  pRec.Add(LabAProof, not TH12.Match(R, 'declined'), R);
  pRec.Add(LabAEdit, TH12.Match(R, 'M\.Count \+ M\.Value'), R);

  // (b) apply, the proof declines: nothing is ever written
  D:= NewCopy(pRun, 'decline');
  L:= WithLine(D);
  Src:= TPath.Combine(D, CasesFile);
  Before:= TFile.ReadAllBytes(Src);
  Stamp:= LastWriteTicks(Src);
  SetEnvironmentVariable(SkipVar, 'Count');
  try
    R:= InvokeWatched(pRun, D, L, True, Events);
  finally
    SetEnvironmentVariable(SkipVar, nil);
  end;
  pRec.Add(LabBDry, Events = 0, 'events=' + Events.ToString + ' || ' + R);
  pRec.Add(LabBBytes, SameBytes(TFile.ReadAllBytes(Src), Before), '');
  pRec.Add(LabBStamp, LastWriteTicks(Src) = Stamp, '');
  pRec.Add(LabBCatch, TH12.Match(R, 'declined') and TH12.Match(R, 'rebind-after') and TH12.Match(R, 'Count: '), R);

  // (c) positive control: the proven rewrite is applied
  D:= NewCopy(pRun, 'apply');
  L:= WithLine(D);
  Src:= TPath.Combine(D, CasesFile);
  R:= InvokeWatched(pRun, D, L, True, Events);
  var Lines: TArray<string>:= TH12.Lines(TFile.ReadAllText(Src));
  pRec.Add(LabCGone, not TH12.Match(Lines[L - 1], '^\s*with M do'), Lines[L - 1] + ' || ' + R);
  pRec.Add(LabCPrefix, TH12.Match(TFile.ReadAllText(Src), 'M\.Count \+ M\.Value'), R);
  pRec.Add(LabCWritten, Events > 0, 'events=' + Events.ToString);
end;

procedure TDLT4fs13UnwithDiskProofTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Root: string:= TDLWorkDir.New('t4fs13-unwith');
  try
    var Run: TRun;
    Run.Work:= TPath.Combine(Root, 'work');
    TDirectory.CreateDirectory(Run.Work);
    TDirectory.CreateDirectory(TPath.Combine(Root, 'lib'));
    Run.Lib:= TT4fDb.ScratchCopy(LibrarySource, TPath.Combine(Root, 'lib'));
    FSkip:= Run.Lib = '';
    if FSkip then
      Exit;
    Run.Exe:= TH12.NewEngine(TT3.Exe, TPath.Combine(Root, 'eng'), '');
    try
      RunChecks(FRec, Run);
    finally
      SetEnvironmentVariable(SkipVar, nil);
      SetEnvironmentVariable(HiddenVar, nil);
    end;
  finally
    TDLWorkDir.Drop(Root);
  end;
end;

procedure TDLT4fs13UnwithDiskProofTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs13UnwithDiskProofTest.T1UnwithDiskProofCheck(const pId: string);
begin
  if FSkip then
    Assert.Pass('SKIP: no platform library (' + LibrarySource + ')');
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1UnwithDiskProofCheck', [LabADry, LabABytes, LabAStamp, LabAProof, LabAEdit, LabBDry, LabBBytes, LabBStamp, LabBCatch, LabCGone, LabCPrefix, LabCWritten]);
  TDUnitX.RegisterTestFixture(TDLT4fs13UnwithDiskProofTest);

end.
