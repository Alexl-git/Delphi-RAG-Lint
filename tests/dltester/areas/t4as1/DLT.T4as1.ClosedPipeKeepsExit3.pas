unit DLT.T4as1.ClosedPipeKeepsExit3;

/// <summary>Twin of run_closed_pipe_keeps_exit3.ps1 (owner ruling 2026-10-30, outside PR #4): a reader that closes the engine's stdout early gets a NONZERO exit (3) for `rules` and `--help`, so a truncated run is never read as a clean one; controls: reading to the end exits 0 with a long list, a missing --db still exits 2.</summary>
/// <remarks>Same 4 checks as the runner. The reader is a raw CreateProcess with anonymous pipes: it reads 64 bytes of stdout and closes its end (TDLProcess always drains to the end, which would hide the broken pipe). The engine is the lane engine, no environment change. Category t4as1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_closed_pipe_keeps_exit3.ps1 twin.</summary>
  [TestFixture]
  [Category('t4as1')]
  TDLT4as1ClosedPipeKeepsExit3Test = class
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
    procedure T1ClosedPipeCheck(const pId: string);
  end;

  /// <summary>What a run left whose stdout was read in part.</summary>
  TReader = record
    /// <summary>The exit code; -1 when the program did not start or did not end.</summary>
    Code: Integer;
    /// <summary>Its stderr.</summary>
    Err: string;
    /// <summary>The bytes of stdout that were read.</summary>
    Outp: string;
  end;

/// <summary>Starts the exe with piped stdout/stderr, reads pTake bytes of stdout (all when negative), closes stdout, waits and returns the exit code.</summary>
/// <param name="pExe">The program.</param>
/// <param name="pArgs">Its arguments.</param>
/// <param name="pTake">The bytes to read.</param>
/// <param name="pStdOut">A handle that takes the place of the pipe; 0 = the pipe.</param>
/// <returns>Exit code and texts.</returns>
function RunReader(const pExe: string; const pArgs: array of string; pTake: Integer; pStdOut: THandle = 0): TReader;

implementation

uses
  System.SysUtils,
  Winapi.Windows,
  DLT.Process,
  DLT.T4as1.Common;

const
  TakeChars = 64;
  WaitMs = 60000;
  MinLongList = 8192;
  PipeBuf = 65536;

function RunReader(const pExe: string; const pArgs: array of string; pTake: Integer; pStdOut: THandle): TReader;
begin
  Result.Code:= -1;
  var Sa: TSecurityAttributes;
  Sa.nLength:= SizeOf(Sa);
  Sa.lpSecurityDescriptor:= nil;
  Sa.bInheritHandle:= True;
  var OutR, OutW, ErrR, ErrW: THandle;
  Win32Check(CreatePipe(OutR, OutW, @Sa, PipeBuf));
  Win32Check(CreatePipe(ErrR, ErrW, @Sa, PipeBuf));
  SetHandleInformation(OutR, HANDLE_FLAG_INHERIT, 0);
  SetHandleInformation(ErrR, HANDLE_FLAG_INHERIT, 0);
  var Cmd: string:= TDLProcess.QuoteArg(pExe);
  for var A: string in pArgs do
    Cmd:= Cmd + ' ' + TDLProcess.QuoteArg(A);
  var Si: TStartupInfo;
  ZeroMemory(@Si, SizeOf(Si));
  Si.cb:= SizeOf(Si);
  Si.dwFlags:= STARTF_USESTDHANDLES;
  Si.hStdOutput:= if pStdOut <> 0 then pStdOut else OutW;
  Si.hStdError:= ErrW;
  Si.hStdInput:= GetStdHandle(STD_INPUT_HANDLE);
  var Pi: TProcessInformation;
  var Ok: Boolean:= CreateProcess(PChar(pExe), PChar(Cmd), nil, nil, True, CREATE_NO_WINDOW, nil, nil, Si, Pi);
  CloseHandle(OutW);
  CloseHandle(ErrW);
  if not Ok then
  begin
    CloseHandle(OutR);
    CloseHandle(ErrR);
    Result.Err:= 'CreateProcess failed: ' + SysErrorMessage(GetLastError);
    Exit;
  end;
  TDLProcess.NoteSpawn;
  try
    var Buf: TBytes:= nil;
    SetLength(Buf, PipeBuf);
    var Got: DWORD:= 0;
    var Total: Integer:= 0;
    var Want: Integer:= (if pTake < 0 then MaxInt else pTake);
    while Total < Want do
    begin
      var Chunk: DWORD:= (if pTake < 0 then PipeBuf else DWORD(pTake - Total));
      if not ReadFile(OutR, Buf[0], Chunk, Got, nil) or (Got = 0) then
        Break;
      Result.Outp:= Result.Outp + TEncoding.ASCII.GetString(Buf, 0, Got);
      Inc(Total, Got);
    end;
    CloseHandle(OutR);
    OutR:= 0;
    if WaitForSingleObject(Pi.hProcess, WaitMs) <> WAIT_OBJECT_0 then
    begin
      TerminateProcess(Pi.hProcess, 1);
      Result.Err:= 'TIMEOUT';
      Exit;
    end;
    var Ec: DWORD:= 0;
    GetExitCodeProcess(Pi.hProcess, Ec);
    Result.Code:= Integer(Ec);
    var Avail: DWORD:= 0;
    if PeekNamedPipe(ErrR, nil, 0, nil, @Avail, nil) and (Avail > 0) then  // dl:ok collapsible-if@0a56 -- REVIEWED 2026-12-06 DTEST4A: the nested if mirrors the runner step by step; collapsing would blur the check it transcribes
      if ReadFile(ErrR, Buf[0], Avail, Got, nil) then
        Result.Err:= TEncoding.ASCII.GetString(Buf, 0, Got);
  finally
    if OutR <> 0 then
      CloseHandle(OutR);
    CloseHandle(ErrR);
    CloseHandle(Pi.hThread);
    CloseHandle(Pi.hProcess);
  end;
end;

procedure TDLT4as1ClosedPipeKeepsExit3Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Exe: string:= TT4.Exe;
  var Full: TReader:= RunReader(Exe, ['rules'], -1);
  var R: TReader:= RunReader(Exe, ['rules'], TakeChars);
  FRec.Add('1. rules: exit 3 (a truncated run is not a clean one)', R.Code = 3, 'exit=' + IntToStr(R.Code) + ' stderr=' + R.Err.Trim);  // dl:ok magic-literal@4f96 -- REVIEWED 2026-12-06 DTEST4A: expected fixture line number or literal copied from the runner check
  var H: TReader:= RunReader(Exe, ['--help'], TakeChars);
  FRec.Add('2. --help: exit 3', H.Code = 3, 'exit=' + IntToStr(H.Code) + ' stderr=' + H.Err.Trim);  // dl:ok magic-literal@8016 -- REVIEWED 2026-12-06 DTEST4A: expected fixture line number or literal copied from the runner check
  FRec.Add('3. CONTROL: read to the end, rules exits 0 with a long list', (Full.Code = 0) and (Length(Full.Outp) > MinLongList), 'exit=' + IntToStr(Full.Code) + ' chars=' + IntToStr(Length(Full.Outp)));
  var Fx: TC4Fx:= TC4Fx.Create('t4as1closedpipe');
  try
    var M: TReader:= RunReader(Exe, ['query', '--name', 'X', '--db', Fx.P('nodb.sqlite')], -1);
    FRec.Add('4. CONTROL: a missing --db still exits 2', M.Code = 2, 'exit=' + IntToStr(M.Code));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4as1ClosedPipeKeepsExit3Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4as1ClosedPipeKeepsExit3Test.T1ClosedPipeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ClosedPipeCheck', ['1. rules: exit 3 (a truncated run is not a clean one)', '2. --help: exit 3', '3. CONTROL: read to the end, rules exits 0 with a long list',
    '4. CONTROL: a missing --db still exits 2']);
  TDUnitX.RegisterTestFixture(TDLT4as1ClosedPipeKeepsExit3Test);

end.
