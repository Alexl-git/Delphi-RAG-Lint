unit DLT.T210c19.GhostNoInplaceWrite;

/// <summary>Twin of run_ghost_no_inplace_write.ps1 (owner ruling 2026-09-08: unattended rewrites of a file modified in the editor are forbidden):
/// `ghost-check` with an overlay manifest must NEVER write the real unit. A directory watcher on the fixture folder counts every write event of
/// GhostU.pas while the verb runs: the default writes nothing (events, bytes, FILETIME, no _D-RAG ghost journal), and `--in-place` (the positive
/// control) is still seen writing and still restores the bytes; the default is quieter on disk than --in-place.</summary>
/// <remarks>Check for check with the runner: 8 checks in the runner's order. The runner's .NET FileSystemWatcher (Changed + Created, LastWrite / Size /
/// CreationTime / Attributes) is a ReadDirectoryChangesW watcher on the folder (filter file name GhostU.pas; an added, modified, removed or renamed entry
/// counts as one event). Needs no working compiler (the overlay is applied before the compiler runs). The fixture is a scratch folder (TC4Fx); the engine
/// runs with it as working directory. Category t210c19.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_ghost_no_inplace_write.ps1 twin (8 checks).</summary>
  [TestFixture]
  [Category('t210c19')]
  TDLT210c19GhostNoInplaceWriteTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs both cases once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check label.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T210c19GhostNoInplaceWriteCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Hash,
  Winapi.Windows,
  DLT.T3s1.Common;

const
  UNIT_FILE = 'GhostU.pas';
  DRAIN_MS = 400;
  WATCH_BUF_BYTES = 65536;
  ACT_ADDED = 1;
  ACT_REMOVED = 2;
  ACT_MODIFIED = 3;
  ACT_RENAMED_OLD = 4;
  ACT_RENAMED_NEW = 5;
  FILTER_ALL = FILE_NOTIFY_CHANGE_FILE_NAME or FILE_NOTIFY_CHANGE_SIZE or FILE_NOTIFY_CHANGE_LAST_WRITE or FILE_NOTIFY_CHANGE_ATTRIBUTES or
    FILE_NOTIFY_CHANGE_CREATION;
  L_DIRTY = 'the buffer differs from the file on disk';
  L_C1_EVENTS = 'the real .pas saw ZERO file-system change events during the run';
  L_C1_BYTES = 'its bytes are unchanged';
  L_C1_FT = 'its FILETIME is unchanged to the exact 100ns tick';
  L_C1_JOURNAL = 'no _D-RAG ghost journal or backup was written beside the project';
  L_C2_SEEN = 'the watcher DOES observe writes under --in-place';
  L_C2_BYTES = '--in-place still restores the bytes afterwards (6036261 is not regressed)';
  L_DIFFER = 'default is quieter on disk than --in-place';

type
  /// <summary>One FILE_NOTIFY_INFORMATION record of ReadDirectoryChangesW.</summary>
  TNotifyRecord = record
    NextEntryOffset: DWORD;
    Action: DWORD;
    FileNameLength: DWORD;
    FileName: array[0..0] of WideChar;
  end;
  PNotifyRecord = ^TNotifyRecord;

  /// <summary>Counts add / modify / remove / rename events of one file in one folder (the runner's FileSystemWatcher): one overlapped
  /// ReadDirectoryChangesW whose kernel-side buffer queues the events until Finish drains them.</summary>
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

  /// <summary>SHA-256, FILETIME ticks and length of a file.</summary>
  TStamp = record
    Sha: string;
    Ft: Int64;
    Len: Int64;
  end;

  /// <summary>Result of one watched ghost-check run.</summary>
  TWatched = record
    Events: Integer;
    Before: TStamp;
    After: TStamp;
  end;

constructor TFileWatch.Create(const pDir, pName: string);
begin
  inherited Create;
  FName:= pName;
  GetMem(FBuf, WATCH_BUF_BYTES);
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
  ResetEvent(FIo);  // dl:ok ignored-must-use-result@5be0 -- REVIEWED 2026-12-20 CONV19: cleanup Win32 call; a failure is not actionable
  Result:= ReadDirectoryChangesW(FDir, FBuf, WATCH_BUF_BYTES, False, FILTER_ALL, nil, @FOv, nil);
end;

procedure TFileWatch.Tally(pBytes: DWORD);
begin
  var Off: DWORD:= 0;
  while Off < pBytes do
  begin
    var R: PNotifyRecord:= PNotifyRecord(PByte(FBuf) + Off);
    var Name: string;
    SetString(Name, PWideChar(@R^.FileName), R^.FileNameLength div SizeOf(WideChar));
    if SameText(Name, FName) and (R^.Action in [ACT_ADDED, ACT_REMOVED, ACT_MODIFIED, ACT_RENAMED_OLD, ACT_RENAMED_NEW]) then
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

/// <summary>The runner's Get-Stamp: SHA-256, FILETIME (100 ns, exact) and length.</summary>
function GetStamp(const pPath: string): TStamp;
begin
  Result.Sha:= THashSHA2.GetHashStringFromFile(pPath, SHA256);
  var D: TWin32FileAttributeData;
  if GetFileAttributesEx(PChar(pPath), GetFileExInfoStandard, @D) then
  begin
    Result.Ft:= (Int64(D.ftLastWriteTime.dwHighDateTime) shl 32) or D.ftLastWriteTime.dwLowDateTime;  // dl:ok magic-literal@c75b -- REVIEWED 2026-12-20 CONV19: 32-bit shift of the FILETIME halves
    Result.Len:= (Int64(D.nFileSizeHigh) shl 32) or D.nFileSizeLow;  // dl:ok magic-literal@c75b -- REVIEWED 2026-12-20 CONV19: 32-bit shift of the size halves
  end
  else
  begin
    Result.Ft:= -1;
    Result.Len:= -1;
  end;
end;

/// <summary>The runner's Invoke-Watched: runs ghost-check under a watcher armed on the real unit.</summary>
/// <param name="pFx">Fixture folder.</param>
/// <param name="pExtra">Extra ghost-check arguments.</param>
/// <returns>The events seen and the stamps before and after.</returns>
function InvokeWatched(pFx: TC4Fx; const pExtra: array of string): TWatched;
begin
  Result.Before:= GetStamp(pFx.P(UNIT_FILE));
  var W: TFileWatch:= TFileWatch.Create(pFx.P(''), UNIT_FILE);
  try
    var Args: TArray<string>:= ['ghost-check', pFx.P('GhostP.dproj'), '--overlays', pFx.P('overlays.txt'), '--platform', 'win64', '--format', 'json'];
    for var A: string in pExtra do
      Args:= Args + [A];
    TT3.Go(pFx, Args);
    Sleep(DRAIN_MS);
  finally
    Result.Events:= W.Finish;
    W.Free;
  end;
  Result.After:= GetStamp(pFx.P(UNIT_FILE));
end;

procedure TDLT210c19GhostNoInplaceWriteTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('c19ghostw');
  try
    var UnitSrc: string:= 'unit GhostU;'#13#10#13#10'interface'#13#10#13#10'procedure Go;'#13#10#13#10'implementation'#13#10#13#10 +
      'procedure Go;'#13#10'begin'#13#10'end;'#13#10#13#10'end.';
    Fx.Put(UNIT_FILE, UnitSrc + #13#10);
    Fx.Put('GhostU.buffer.pas', StringReplace(UnitSrc, 'procedure Go;'#13#10'begin', 'procedure Go;'#13#10'begin'#13#10'  // edited in the editor, never saved', []) + #13#10);
    Fx.Put('GhostP.dpr', 'program GhostP;'#13#10#13#10'uses'#13#10'  GhostU in ''GhostU.pas'';'#13#10#13#10'begin'#13#10'end.'#13#10);
    Fx.Put('GhostP.dproj', '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#13#10 +
      '  <PropertyGroup><MainSource>GhostP.dpr</MainSource><DCC_DcuOutput>.\$(Platform)\$(Config)\DCU</DCC_DcuOutput></PropertyGroup>'#13#10 +
      '  <ItemGroup><DCCReference Include="GhostU.pas"/></ItemGroup>'#13#10'</Project>'#13#10);
    Fx.Put('overlays.txt', Fx.P(UNIT_FILE) + #9 + Fx.P('GhostU.buffer.pas') + #13#10);

    FRec.Add(L_DIRTY, THashSHA2.GetHashStringFromFile(Fx.P(UNIT_FILE), SHA256) <> THashSHA2.GetHashStringFromFile(Fx.P('GhostU.buffer.pas'), SHA256));

    // CASE 1 -- the DEFAULT must never touch the real file
    var Def: TWatched:= InvokeWatched(Fx, []);
    FRec.Add(L_C1_EVENTS, Def.Events = 0, Def.Events.ToString + ' event(s) -- the engine wrote the file you are editing');
    FRec.Add(L_C1_BYTES, Def.After.Sha = Def.Before.Sha);
    FRec.Add(L_C1_FT, Def.After.Ft = Def.Before.Ft, 'before=' + Def.Before.Ft.ToString + ' after=' + Def.After.Ft.ToString);
    FRec.Add(L_C1_JOURNAL, (not TFile.Exists(Fx.P('_D-RAG\GhostU.pas.ghost-orig'))) and (not TFile.Exists(Fx.P('_D-RAG\GhostU.pas.ghost-journal'))));

    // CASE 2 -- POSITIVE CONTROL: --in-place must still be SEEN writing
    var Inp: TWatched:= InvokeWatched(Fx, ['--in-place']);
    FRec.Add(L_C2_SEEN, Inp.Events > 0, Inp.Events.ToString + ' event(s) -- if this is 0 the watcher is blind and case 1 proved nothing');
    FRec.Add(L_C2_BYTES, Inp.After.Sha = Inp.Before.Sha);
    FRec.Add(L_DIFFER, Def.Events < Inp.Events, 'default=' + Def.Events.ToString + ' in-place=' + Inp.Events.ToString);
  finally
    Fx.Free;
  end;
end;

procedure TDLT210c19GhostNoInplaceWriteTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT210c19GhostNoInplaceWriteTest.T210c19GhostNoInplaceWriteCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T210c19GhostNoInplaceWriteCheck', [L_DIRTY, L_C1_EVENTS, L_C1_BYTES, L_C1_FT, L_C1_JOURNAL, L_C2_SEEN, L_C2_BYTES, L_DIFFER]);
  TDUnitX.RegisterTestFixture(TDLT210c19GhostNoInplaceWriteTest);

end.
