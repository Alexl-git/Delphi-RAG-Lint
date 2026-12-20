unit DLT.V171ephemtemp.Sweep;

/// <summary>The LSP's ephemeral hover stores (drag-lint-lsp-ephem-&lt;pid&gt;-&lt;seq&gt;.sqlite in %TEMP%) left by a
/// drag-lint process that no longer runs are deleted when the next LSP server starts
/// (DRagLint.LSP.Server.SweepStaleEphemeralStores, called by TLSPServer.Create).</summary>
/// <remarks>Lane EPHEMTEMP (1.71). Before the fix the hard exits -- the --parent-pid watchdog's TerminateProcess,
/// the proxy stand-down's ExitProcess, a killed engine -- never reach DropEphemeralStore, and nothing ever removed
/// what they left: four such files from 2026-12-03 / 12-07 sat in the owner's %TEMP%. White-box checks call the
/// sweep on a private folder; the black-box check starts the engine's `lsp` and reads %TEMP% (DLTester points
/// TEMP of every child at its run folder). Category v171ephemtemp.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>SweepStaleEphemeralStores: dead owner deleted, live / own / reused-pid / foreign names decided right;
  /// `lsp` start-up sweeps.</summary>
  [TestFixture]
  [Category('v171ephemtemp')]
  TDLV171EphemSweepTest = class
  public
    /// <summary>The .sqlite, -wal and -shm of an exited owner are deleted and counted.</summary>
    [Test] procedure DeadOwnerFilesAreDeleted;
    /// <summary>The files of a running owner and of this process are kept.</summary>
    [Test] procedure LiveAndOwnFilesAreKept;
    /// <summary>A running process created AFTER the file holds a reused pid: the file is deleted.</summary>
    [Test] procedure ReusedPidFileIsDeleted;
    /// <summary>Names that are not exactly an ephemeral store are kept, whatever pid they carry.</summary>
    [Test] procedure ForeignNamesAreKept;
    /// <summary>Starting `drag-lint lsp` removes a dead owner's store from %TEMP%.</summary>
    [Test] procedure LspStartSweepsTemp;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Winapi.Windows,
  DLT.Paths,
  DLT.Process,
  DLT.Temp,
  DRagLint.LSP.Server;

const
  CFixture = 'v171ephemtemp';
  CTimeoutMs = 60000;
  CLongAgoUtc = 36892.0; { 2001-01-01: older than any process running now }
  CStoreSuffixes: array[0..2] of string = ('', '-wal', '-shm');

type
  /// <summary>A child engine process started for its pid: suspended (alive) or run to its end (dead, handle kept so the
  /// pid cannot be reused while the test looks).</summary>
  TPidHolder = record
    Pid: Cardinal;
    Handle: THandle;
    class function Start(pRunToEnd: Boolean): TPidHolder; static;
    procedure Release;
  end;

class function TPidHolder.Start(pRunToEnd: Boolean): TPidHolder;
var
  Si: TStartupInfo;
  Pi: TProcessInformation;
  Exe, Cmd: string;
begin
  FillChar(Si, SizeOf(Si), 0);
  Si.cb:= SizeOf(Si);
  { the engine itself: --version ends at once; suspended it is a live pid that does nothing }
  Exe:= TDLPaths.EngineExe;
  Cmd:= '"' + Exe + '" --version';
  UniqueString(Cmd);
  if not CreateProcess(PChar(Exe), PChar(Cmd), nil, nil, False, CREATE_NO_WINDOW or (if pRunToEnd then 0 else CREATE_SUSPENDED),
    nil, nil, Si, Pi) then RaiseLastOSError;
  CloseHandle(Pi.hThread);
  if pRunToEnd then WaitForSingleObject(Pi.hProcess, CTimeoutMs);
  Result.Pid:= Pi.dwProcessId;
  Result.Handle:= Pi.hProcess;
end;

procedure TPidHolder.Release;
begin
  TerminateProcess(Handle, 0);
  CloseHandle(Handle);
end;

function StoreName(pPid: Cardinal; const pSuffix: string): string;
begin
  Result:= Format('drag-lint-lsp-ephem-%d-1.sqlite%s', [pPid, pSuffix]);
end;

procedure WriteStore(const pDir: string; pPid: Cardinal);
begin
  for var S: string in CStoreSuffixes do TFile.WriteAllText(TPath.Combine(pDir, StoreName(pPid, S)), 'x');
end;

function CountStore(const pDir: string; pPid: Cardinal): Integer;
begin
  Result:= 0;
  for var S: string in CStoreSuffixes do
    if TFile.Exists(TPath.Combine(pDir, StoreName(pPid, S))) then Inc(Result);
end;

procedure TDLV171EphemSweepTest.DeadOwnerFilesAreDeleted;
begin
  var Dir: string:= TDLTemp.NewTestDir(CFixture, 'dead');
  var Dead: TPidHolder:= TPidHolder.Start(True);
  try
    WriteStore(Dir, Dead.Pid);
    var N: Integer:= SweepStaleEphemeralStores(Dir);
    Assert.AreEqual(0, CountStore(Dir, Dead.Pid), 'files of the exited owner left behind');
    Assert.AreEqual(Length(CStoreSuffixes), N, 'deleted count');
  finally
    Dead.Release;
  end;
end;

procedure TDLV171EphemSweepTest.LiveAndOwnFilesAreKept;
begin
  var Dir: string:= TDLTemp.NewTestDir(CFixture, 'live');
  var Live: TPidHolder:= TPidHolder.Start(False);
  try
    WriteStore(Dir, Live.Pid);
    WriteStore(Dir, GetCurrentProcessId);
    Assert.AreEqual(0, SweepStaleEphemeralStores(Dir), 'deleted count');
    Assert.AreEqual(Length(CStoreSuffixes), CountStore(Dir, Live.Pid), 'live owner');
    Assert.AreEqual(Length(CStoreSuffixes), CountStore(Dir, GetCurrentProcessId), 'this process');
  finally
    Live.Release;
  end;
end;

procedure TDLV171EphemSweepTest.ReusedPidFileIsDeleted;
begin
  var Dir: string:= TDLTemp.NewTestDir(CFixture, 'reused');
  var Live: TPidHolder:= TPidHolder.Start(False);
  try
    WriteStore(Dir, Live.Pid);
    for var S: string in CStoreSuffixes do
      TFile.SetCreationTimeUtc(TPath.Combine(Dir, StoreName(Live.Pid, S)), CLongAgoUtc);
    SweepStaleEphemeralStores(Dir);
    Assert.AreEqual(0, CountStore(Dir, Live.Pid), 'a file older than the process holding its pid is stale');
  finally
    Live.Release;
  end;
end;

procedure TDLV171EphemSweepTest.ForeignNamesAreKept;
begin
  var Dir: string:= TDLTemp.NewTestDir(CFixture, 'foreign');
  var Dead: TPidHolder:= TPidHolder.Start(True);
  try
    var Names: TArray<string>:= [
      Format('drag-lint-lsp-ephem-%d.sqlite', [Dead.Pid]),
      Format('drag-lint-lsp-ephem-%d-1.sqlite.bak', [Dead.Pid]),
      Format('drag-lint-lsp-ephem-x%d-1.sqlite', [Dead.Pid]),
      Format('drag-lint-lsp-reindex-%d-1.log', [Dead.Pid]),
      'drag-lint-lsp-ephem-0-1.sqlite'];
    for var Nm: string in Names do TFile.WriteAllText(TPath.Combine(Dir, Nm), 'x');
    Assert.AreEqual(0, SweepStaleEphemeralStores(Dir), 'deleted count');
    for var Nm: string in Names do Assert.IsTrue(TFile.Exists(TPath.Combine(Dir, Nm)), Nm + ' was deleted');
    { positive control: the same dead pid in a real store name IS swept }
    WriteStore(Dir, Dead.Pid);
    Assert.AreEqual(Length(CStoreSuffixes), SweepStaleEphemeralStores(Dir), 'control: a real store name of the dead pid');
  finally
    Dead.Release;
  end;
end;

procedure TDLV171EphemSweepTest.LspStartSweepsTemp;
begin
  var Work: string:= TDLTemp.NewTestDir(CFixture, 'lspstart');
  var Tmp: string:= TPath.Combine(TDLTemp.Run.Root, 'tmp');  { the TEMP every child of this run inherits }
  var Dead: TPidHolder:= TPidHolder.Start(True);
  try
    WriteStore(Tmp, Dead.Pid);
    var InF: string:= TPath.Combine(Work, 'in.txt');
    var Body: string:= '{"jsonrpc":"2.0","method":"exit"}';
    TFile.WriteAllText(InF, Format('Content-Length: %d'#13#10#13#10'%s', [Length(Body), Body]), TEncoding.ASCII);
    var R: TDLProcResult:= TDLProcess.RunStdIn(TDLPaths.EngineExe, ['lsp', '--db', TPath.Combine(Work, 'none.sqlite')],
      InF, Work, CTimeoutMs);
    var Left: Integer:= CountStore(Tmp, Dead.Pid);
    for var S: string in CStoreSuffixes do
      System.SysUtils.DeleteFile(TPath.Combine(Tmp, StoreName(Dead.Pid, S)));  { tidy before the assert; the result is not the test }
    Assert.AreEqual(0, Left, 'lsp start-up left a dead owner''s store in ' + Tmp + ' (exit ' + IntToStr(R.ExitCode) +
      ') stderr: ' + R.StdErr);
  finally
    Dead.Release;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV171EphemSweepTest);

end.
