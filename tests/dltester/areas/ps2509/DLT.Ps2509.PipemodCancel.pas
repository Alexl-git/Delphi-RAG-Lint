unit DLT.Ps2509.PipemodCancel;

/// <summary>Twin of run_v167_PIPEMOD_cancel.ps1 (1.67 lane TAILS167B, row B5): cancelling a running `drag-lint data export` (SPEC-PIPEMOD 3.7), by a real Ctrl+Break and by `drag-lint stop-now --db &lt;out dir&gt;`.</summary>
/// <remarks>Same 15 checks as the runner, one test each, the runner's labels: H-REF.1 (the uninterrupted reference, the positive control of both groups), H-CTRL.1-5 (a real Ctrl+Break into the export's own process group: E_CANCELLED, exit 2, journal ends CANCELLED, no module left, `data resume` = the uninterrupted export byte for byte), H-HUNG.1 (a control pipe that never answers is skipped after the 5 s reply timeout), H-STOP.1-8 (stop-now reaches the job: exit 4, journal CANCELLED, no module left, resume = reference; SAFETY CONTROL: stop-now naming another folder touches nothing). The Ctrl+Break needs a console on the DLTester process, as the runner needed one on its pwsh; without one H-CTRL.1 is red ("sent=False"). Inputs and SKIP as DLT.Ps2509.PmKit. Category ps2509.</remarks>

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.Ps2509.PmKit;

type
  /// <summary>run_v167_PIPEMOD_cancel.ps1 twin.</summary>
  [TestFixture]
  [Category('ps2509')]
  TDLPs2509PipemodCancelTest = class
  strict private
    FRec: TC4Rec;
    FKit: TPmKit;
    FConn: string;
    FConnSlow: string;
    FRefDir: string;
    class function Args(const pConn, pOut: string): TArray<string>;
    function SameAsRef(const pOut: string): Boolean;
    procedure GroupRef;
    procedure GroupCtrl;
    procedure GroupHung;
    procedure GroupStop;
  public
    /// <summary>Runs the whole script once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the kit and the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TPs2509PipemodCancelCheck(const pId: string);
  end;

implementation

uses
  System.IOUtils,
  System.Classes,
  Winapi.Windows,
  DLT.Process;

const
  C_ID: array[0..14] of string = (
    'H-REF.1', 'H-CTRL.1', 'H-CTRL.2', 'H-CTRL.3', 'H-CTRL.4', 'H-CTRL.5', 'H-HUNG.1',
    'H-STOP.1', 'H-STOP.2', 'H-STOP.3', 'H-STOP.4', 'H-STOP.5', 'H-STOP.6', 'H-STOP.7', 'H-STOP.8');
  TABLES = 'ALLTYPES,NOKEY';
  EXIT_CANCELLED = 2;
  EXIT_STOOD_DOWN = 4;
  BATCHES_BEFORE_CANCEL = 3;
  WAIT_EXIT_MS = 60000;
  SETTLE_MS = 500;
  STOP_SETTLE_MS = 700;
  HUNG_REPLY_MS = 5000;
  HUNG_LIMIT_MS = 35000;
  HUNG_RUN_MS = 40000;
  PIPE_BUFFER = 4096;
  MIN_CSV_FILES = 2;
  SID_BUFFER = 512;

function ConvertSidText(pSid: PSID; var pText: PWideChar): BOOL; stdcall; external 'advapi32.dll' name 'ConvertSidToStringSidW';

/// <summary>The string form of the current user's SID (the pipe name carries it).</summary>
function UserSid: string;
begin
  Result:= '';
  var Token: THandle:= 0;
  if not OpenProcessToken(GetCurrentProcess, TOKEN_QUERY, Token) then Exit;
  try
    var Buf: array[0..SID_BUFFER - 1] of Byte;
    var Len: DWORD:= 0;
    if GetTokenInformation(Token, TokenUser, @Buf, SizeOf(Buf), Len) then
    begin
      var Text: PWideChar:= nil;
      if ConvertSidText(PTokenUser(@Buf).User.Sid, Text) then
      begin
        Result:= Text;
        LocalFree(HLOCAL(Text));
      end;
    end;
  finally
    CloseHandle(Token);
  end;
end;

function Last(const pWords: TArray<string>): string;
begin
  Result:= if Length(pWords) = 0 then '' else pWords[High(pWords)];
end;

function Has(const pWords: TArray<string>; const pWord: string): Boolean;
begin
  Result:= False;
  for var W: string in pWords do
  begin
    if W = pWord then Exit(True);  // dl:ok string-equality-comparison@0b1c -- REVIEWED 2026-12-23 PS25-09: exact case-significant compare of a protocol / journal / JSON token or an empty check; SameText would accept a wrong-case token
  end;
end;

class function TDLPs2509PipemodCancelTest.Args(const pConn, pOut: string): TArray<string>;
begin
  Result:= ['data', 'export', '--kind', 'fake', '--conn-file', pConn, '--table', TABLES, '--output', pOut, '--batch-rows', '5', '--apply'];
end;

function TDLPs2509PipemodCancelTest.SameAsRef(const pOut: string): Boolean;
begin
  Result:= False;
  var Files: TArray<string>:= TDirectory.GetFiles(FRefDir, '*.csv');
  if (Length(Files) < MIN_CSV_FILES) or (Length(TDirectory.GetFiles(pOut, '*.csv')) <> Length(Files)) then Exit;
  for var F: string in Files do
  begin
    if B64Of(F) <> B64Of(TPath.Combine(pOut, ExtractFileName(F))) then Exit;
  end;
  Result:= True;
end;

procedure TDLPs2509PipemodCancelTest.GroupRef;
begin
  FRefDir:= TPath.Combine(FKit.Scratch, 'o-ref');
  var R: TDLProcResult:= FKit.Run(Args(FConn, FRefDir));
  var Words: TArray<string>:= FKit.JournalWords(FRefDir);
  FRec.Add('H-REF.1', (R.ExitCode = 0) and (Last(Words) = 'EXPORTED') and not Has(Words, 'CANCELLED') and (Length(TDirectory.GetFiles(FRefDir, '*.csv')) >= MIN_CSV_FILES),  // dl:ok string-equality-comparison@da8a -- REVIEWED 2026-12-23 PS25-09: exact case-significant compare of a protocol / journal / JSON token or an empty check; SameText would accept a wrong-case token
    'code=' + IntToStr(R.ExitCode) + ' words=' + string.Join(',', Words) + ' err=' + R.StdErr);
end;

procedure TDLPs2509PipemodCancelTest.GroupCtrl;
begin
  var OutCtrl: string:= TPath.Combine(FKit.Scratch, 'o-ctrl');
  var Run: TDLAsyncProcess:= FKit.Start(Args(FConnSlow, OutCtrl), True);
  try
    FKit.WaitBatches(OutCtrl, Run, BATCHES_BEFORE_CANCEL);
    var Pids: TArray<Cardinal>:= FKit.ModulePids(OutCtrl);
    var Sent: Boolean:= Run.CtrlBreak;
    var Exited: Boolean:= Run.WaitFor(WAIT_EXIT_MS);
    var Err: string:= Run.StdErrSoFar;
    var Code: Integer:= Run.ExitCode;
    if not Exited then
    begin
      Run.Kill;
    end;
    var Words: TArray<string>:= FKit.JournalWords(OutCtrl);
    FRec.Add('H-CTRL.1', Sent and Exited and (Code = EXIT_CANCELLED) and Err.Contains('E_CANCELLED'), 'sent=' + BoolToStr(Sent, True) + ' exited=' + BoolToStr(Exited, True) + ' code=' + IntToStr(Code) + ' err=' + Err);  // dl:ok string-equality-comparison@1499 -- REVIEWED 2026-12-23 PS25-09: exact case-significant compare of a protocol / journal / JSON token or an empty check; SameText would accept a wrong-case token
    FRec.Add('H-CTRL.2', (Last(Words) = 'CANCELLED') and Has(Words, 'BATCH') and not Has(Words, 'EXPORTED'), 'words=' + string.Join(',', Words));  // dl:ok string-equality-comparison@64eb -- REVIEWED 2026-12-23 PS25-09: exact case-significant compare of a protocol / journal / JSON token or an empty check; SameText would accept a wrong-case token
    Sleep(SETTLE_MS);
    var Up: TArray<Cardinal>:= Alive(Pids);
    FRec.Add('H-CTRL.3', (Length(Pids) = 2) and (Length(Up) = 0), 'pids=' + PidList(Pids) + ' alive=' + PidList(Up));
    var R: TDLProcResult:= FKit.Run(['data', 'resume', '--job-dir', OutCtrl, '--conn-file', FConn]);
    FRec.Add('H-CTRL.4', (R.ExitCode = 0) and (Last(FKit.JournalWords(OutCtrl)) = 'EXPORTED'), 'code=' + IntToStr(R.ExitCode) + ' err=' + R.StdErr);  // dl:ok string-equality-comparison@2b0b -- REVIEWED 2026-12-23 PS25-09: exact case-significant compare of a protocol / journal / JSON token or an empty check; SameText would accept a wrong-case token
    FRec.Add('H-CTRL.5', SameAsRef(OutCtrl), '');
  finally
    Run.Free;
  end;
end;

procedure TDLPs2509PipemodCancelTest.GroupHung;
begin
  var Leaf: string:= '\\.\pipe\drag-lint-ctl-' + UserSid + '-s';
  var Session: DWORD:= 0;
  ProcessIdToSessionId(GetCurrentProcessId, Session);
  Leaf:= Leaf + IntToStr(Session) + '-p' + IntToStr(GetCurrentProcessId);
  var Pipe: THandle:= CreateNamedPipe(PChar(Leaf), PIPE_ACCESS_DUPLEX or FILE_FLAG_OVERLAPPED, PIPE_TYPE_BYTE or PIPE_WAIT, 1, PIPE_BUFFER, PIPE_BUFFER, 0, nil);  // dl:ok named-pipe-default-security@6c5f -- REVIEWED 2026-12-23 PS25-09: test fixture, a fake engine control pipe open for ~10 s for the same user, as the runner NamedPipeServerStream
  if Pipe = INVALID_HANDLE_VALUE then  // dl:ok string-equality-comparison@3379 -- REVIEWED 2026-12-23 PS25-09: exact case-significant compare of a protocol / journal / JSON token or an empty check; SameText would accept a wrong-case token
  begin
    FRec.Add('H-HUNG.1', False, 'cannot create the control pipe ' + Leaf + ': ' + SysErrorMessage(GetLastError));
    Exit;
  end;
  var Ov: TOverlapped:= Default(TOverlapped);
  Ov.hEvent:= CreateEvent(nil, True, False, nil);
  try
    ConnectNamedPipe(Pipe, @Ov);
    var Started: UInt64:= GetTickCount64;
    var R: TDLProcResult:= FKit.Run(['stop-now', '--db', TPath.Combine(FKit.Scratch, 'not-this-job'), '--wait', '5'], HUNG_RUN_MS);
    var Ms: UInt64:= GetTickCount64 - Started;
    var Accepted: Boolean:= WaitForSingleObject(Ov.hEvent, 0) = WAIT_OBJECT_0;  // dl:ok string-equality-comparison@534e -- REVIEWED 2026-12-23 PS25-09: exact case-significant compare of a protocol / journal / JSON token or an empty check; SameText would accept a wrong-case token
    FRec.Add('H-HUNG.1', (R.ExitCode = 0) and Accepted and Rx(R.StdErr, 'p' + IntToStr(GetCurrentProcessId) + ': no status reply \(no reply within ' + IntToStr(HUNG_REPLY_MS) + ' ms') and (Ms < HUNG_LIMIT_MS),
      'code=' + IntToStr(R.ExitCode) + ' ms=' + UIntToStr(Ms) + ' accepted=' + BoolToStr(Accepted, True) + ' err=' + R.StdErr);
  finally
    CloseHandle(Ov.hEvent);
    CloseHandle(Pipe);
  end;
end;

procedure TDLPs2509PipemodCancelTest.GroupStop;
begin
  var OutStop: string:= TPath.Combine(FKit.Scratch, 'o-stop');
  var Run: TDLAsyncProcess:= FKit.Start(Args(FConnSlow, OutStop), False);
  try
    FKit.WaitBatches(OutStop, Run, BATCHES_BEFORE_CANCEL);
    var Pids: TArray<Cardinal>:= FKit.ModulePids(OutStop);
    var R: TDLProcResult:= FKit.Run(['stop-now', '--db', TPath.Combine(FKit.Scratch, 'not-this-job'), '--wait', '30']);
    Sleep(STOP_SETTLE_MS);
    FRec.Add('H-STOP.1', (R.ExitCode = 0) and Rx(R.StdOut, 'holds the named database') and Run.Running, 'code=' + IntToStr(R.ExitCode) + ' out=' + R.StdOut + ' exited=' + BoolToStr(not Run.Running, True));
    R:= FKit.Run(['stop-now', '--db', OutStop, '--wait', '30']);
    var Exited: Boolean:= Run.WaitFor(WAIT_EXIT_MS);
    var Err: string:= Run.StdErrSoFar;
    var Code: Integer:= Run.ExitCode;
    if not Exited then
    begin
      Run.Kill;
    end;
    var Words: TArray<string>:= FKit.JournalWords(OutStop);
    FRec.Add('H-STOP.2', (R.ExitCode = 0) and Rx(R.StdOut, '\bdata\b') and Rx(R.StdOut, 'exiting'), 'code=' + IntToStr(R.ExitCode) + ' out=' + R.StdOut + ' err=' + R.StdErr);
    FRec.Add('H-STOP.3', Exited and (Code = EXIT_STOOD_DOWN), 'exited=' + BoolToStr(Exited, True) + ' code=' + IntToStr(Code) + ' err=' + Err);  // dl:ok string-equality-comparison@9aa5 -- REVIEWED 2026-12-23 PS25-09: exact case-significant compare of a protocol / journal / JSON token or an empty check; SameText would accept a wrong-case token
    FRec.Add('H-STOP.4', (Last(Words) = 'CANCELLED') and Has(Words, 'BATCH') and not Has(Words, 'EXPORTED'), 'words=' + string.Join(',', Words));  // dl:ok string-equality-comparison@6b88 -- REVIEWED 2026-12-23 PS25-09: exact case-significant compare of a protocol / journal / JSON token or an empty check; SameText would accept a wrong-case token
    Sleep(SETTLE_MS);
    var Up: TArray<Cardinal>:= Alive(Pids);
    FRec.Add('H-STOP.5', (Length(Pids) = 2) and (Length(Up) = 0), 'pids=' + PidList(Pids) + ' alive=' + PidList(Up));
    R:= FKit.Run(['data', 'resume', '--job-dir', OutStop, '--conn-file', FConn]);
    FRec.Add('H-STOP.6', (R.ExitCode = 0) and (Last(FKit.JournalWords(OutStop)) = 'EXPORTED'), 'code=' + IntToStr(R.ExitCode) + ' err=' + R.StdErr);  // dl:ok string-equality-comparison@797a -- REVIEWED 2026-12-23 PS25-09: exact case-significant compare of a protocol / journal / JSON token or an empty check; SameText would accept a wrong-case token
    FRec.Add('H-STOP.7', SameAsRef(OutStop), '');
    R:= FKit.Run(['stop-now', '--db', OutStop, '--wait', '5']);
    FRec.Add('H-STOP.8', (R.ExitCode = 0) and Rx(R.StdOut, 'holds the named database'), 'code=' + IntToStr(R.ExitCode) + ' out=' + R.StdOut);
  finally
    Run.Free;
  end;
end;

procedure TDLPs2509PipemodCancelTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FKit:= TPmKit.Create('ps2509cancel');
  if FKit.Missing <> '' then
  begin
    SkipAll(FRec, C_ID, 'needs an engine and the fake + csv modules; missing:' + FKit.Missing);
    Exit;
  end;
  FConn:= FKit.WriteConn('conn.json', '{}');
  { slow_ms is per row: 55 rows ~ 35 s, so the job outlives two stop-now runs (each pays 2 s per busy foreign engine pipe) }
  FConnSlow:= FKit.WriteConn('conn-slow.json', '{"slow_ms":600}');
  GroupRef;
  GroupCtrl;
  GroupHung;
  GroupStop;
end;

procedure TDLPs2509PipemodCancelTest.TearDownFixture;
begin
  FKit.Free;
  FRec.Free;
end;

procedure TDLPs2509PipemodCancelTest.TPs2509PipemodCancelCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TPs2509PipemodCancelCheck', C_ID);
  TDUnitX.RegisterTestFixture(TDLPs2509PipemodCancelTest);

end.
