unit DLT.T4e3.PipemodCore;

/// <summary>Twin of tests\pipemod\run_pipemod_core.ps1 (1.67 lane PIPEMOD-CORE, SPEC-PIPEMOD section 10): the shared-unit tests PipeModTests built and run for Win64 AND Win32, and the fake data module dl-data-fake built for both bitnesses and driven OUT OF PROCESS over stdio (protocol dl-data 1) with its two positive controls.</summary>
/// <remarks>24 checks -> 24 tests, in the runner's order: per platform the build of PipeModTests, the build of dl-data-fake (both through the dcc gate DLT.T4e.Dcc, the old exes deleted first so a failed build cannot leave a previous exe to be run) and the run of PipeModTests (exit 0, SUMMARY fail=0, at least 147 checks); then per platform nine out-of-process checks (frames only, hello kind/protocol/bitness, 7 tables and the row counts, the 5 MiB + 70000-byte blobs as 7 B frames of at most 1 MiB, the canary password in no byte of stdout / stderr, --caps --json equal to the hello, the module exits by itself with stdin kept open, the stdout_noise and leak_password positive controls). The module is started with CreateProcess: stdin is an anonymous pipe (kept open for the exit-by-itself check), stdout and stderr go to scratch files read back as bytes. The scratch folder is deleted with the fixture. Category t4e3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_pipemod_core.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e3')]
  TDLT4e3PipemodCoreTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole runner once and records its checks.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T4e3PipemodCoreCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.JSON,
  System.Generics.Collections,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Process,
  DLT.Paths,
  DLT.T4e3.Common;

const
  CPlats: array[0..1] of string = ('Win64', 'Win32');
  CExpectedPass = 147;
  CMiB = 1_048_576;
  CMagicD = $44;
  CMagicL = $4C;
  CRowsUnicode = '6';
  CRowsBigBlob = '5';
  CFrameHeader = 8;
  CPipeBuf = 65536;
  CModuleWaitMs = 120000;
  CKeepOpenWaitMs = 10000;
  CRunTimeoutMs = 600000;
  CHexLen = 8;
  CBlobFrames = 7;
  CTables = 7;
  COutOfProcessChecks = 9;
  CErrRx = '\[dcc\w*\] Error|: error |Fatal: ';

type
  /// <summary>One frame of a module's stdout.</summary>
  TFrame = record
    Typ: Char;
    Len: Cardinal;
    Msg: TJSONObject;
  end;

  /// <summary>What a module run left: exit code (-1 = still running at the wait limit), stdout bytes, stderr text.</summary>
  TModRun = record
    Code: Integer;
    Out: TBytes;
    Err: string;
  end;

function CheckIds: TArray<string>;
begin
  Result:= nil;
  for var P: string in CPlats do
    Result:= Result + ['build PipeModTests ' + P, 'build dl-data-fake ' + P, 'PipeModTests ' + P + ' (checks, at least ' + CExpectedPass.ToString + ', 0 failed)'];
  for var P: string in CPlats do
    Result:= Result + [P + ' out-of-process: exit 0, stdout is frames only', P + ' out-of-process: hello kind fake, protocol 1, bitness',
      P + ' out-of-process: 7 tables, UNICODE 6 rows, BIGBLOB 5 rows', P + ' out-of-process: the 5 MiB + 70000-byte blobs travel as 7 B frames of at most 1 MiB',
      P + ' out-of-process: the password is in no byte of stdout or stderr', P + ' --caps --json equals the hello (kind, protocol, bitness, caps)',
      P + ' closed with stdin still open: the module exits by itself (exit 0 within 10 s)', P + ' POSITIVE CONTROL stdout_noise is detected as not-a-frame',
      P + ' POSITIVE CONTROL leak_password puts the canary on stderr'];
end;

/// <summary>One control message as a frame: DLJ, a zero byte, the payload length (uint32 LE), the UTF-8 payload.</summary>
function NewFrame(const pJson: string): TBytes;
begin
  var Payload: TBytes:= TEncoding.UTF8.GetBytes(pJson);
  SetLength(Result, CFrameHeader + Length(Payload));
  Result[0]:= CMagicD;
  Result[1]:= CMagicL;
  Result[2]:= Ord('J');
  Result[3]:= 0;
  PCardinal(@Result[4])^:= Cardinal(Length(Payload));
  if Length(Payload) > 0 then
    Move(Payload[0], Result[CFrameHeader], Length(Payload));
end;

/// <summary>Writes a file as bytes (CreateFile for a child's std handle, inheritable).</summary>
function OpenInheritable(const pPath: string): THandle;
begin
  var Sa: TSecurityAttributes;
  Sa.nLength:= SizeOf(Sa);
  Sa.lpSecurityDescriptor:= nil;
  Sa.bInheritHandle:= True;
  Result:= CreateFile(PChar(pPath), GENERIC_WRITE, FILE_SHARE_READ, @Sa, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, 0);
  Win32Check(Result <> INVALID_HANDLE_VALUE);
end;

/// <summary>Runs a module with the control messages on stdin (ids 1.. are appended as the runner does). pKeepOpen: stdin stays open after the messages and the module must exit on its own within 10 s.</summary>
function RunModule(const pExe, pWork: string; const pMessages: array of string; const pFaults: string; pKeepOpen: Boolean): TModRun;
begin
  Result.Code:= -1;
  var OutPath: string:= TPath.Combine(pWork, 'mod-out.bin');
  var ErrPath: string:= TPath.Combine(pWork, 'mod-err.txt');
  var Sa: TSecurityAttributes;
  Sa.nLength:= SizeOf(Sa);
  Sa.lpSecurityDescriptor:= nil;
  Sa.bInheritHandle:= True;
  var InR, InW: THandle;
  Win32Check(CreatePipe(InR, InW, @Sa, CPipeBuf));
  SetHandleInformation(InW, HANDLE_FLAG_INHERIT, 0);
  var OutH: THandle:= OpenInheritable(OutPath);
  var ErrH: THandle:= OpenInheritable(ErrPath);
  var Si: TStartupInfo;
  ZeroMemory(@Si, SizeOf(Si));
  Si.cb:= SizeOf(Si);
  Si.dwFlags:= STARTF_USESTDHANDLES;
  Si.hStdInput:= InR;
  Si.hStdOutput:= OutH;
  Si.hStdError:= ErrH;
  var Pi: TProcessInformation;
  var Cmd: string:= TDLProcess.QuoteArg(pExe);
  if pFaults <> '' then
    SetEnvironmentVariable('DL_DATA_FAKE_FAULTS', PChar(pFaults));
  var Ok: Boolean;
  try
    Ok:= CreateProcess(PChar(pExe), PChar(Cmd), nil, nil, True, CREATE_NO_WINDOW, nil, nil, Si, Pi);
  finally
    if pFaults <> '' then
      SetEnvironmentVariable('DL_DATA_FAKE_FAULTS', nil);
  end;
  CloseHandle(InR);
  CloseHandle(OutH);
  CloseHandle(ErrH);
  if not Ok then
  begin
    CloseHandle(InW);
    raise EInvalidOpException.Create('CreateProcess failed for ' + pExe + ': ' + SysErrorMessage(GetLastError));
  end;
  TDLProcess.NoteSpawn;
  try
    var Id: Integer:= 0;
    for var M: string in pMessages do
    begin
      Inc(Id);
      var F: TBytes:= NewFrame(M.Substring(0, M.Length - 1) + ',"id":' + Id.ToString + '}');
      var Wrote: DWORD;
      Win32Check(WriteFile(InW, F[0], Length(F), Wrote, nil));
    end;
    if pKeepOpen then
    begin
      if WaitForSingleObject(Pi.hProcess, CKeepOpenWaitMs) = WAIT_OBJECT_0 then
      begin
        var Ec: DWORD;
        GetExitCodeProcess(Pi.hProcess, Ec);
        Result.Code:= Integer(Ec);
      end
      else
        TerminateProcess(Pi.hProcess, 1);
      CloseHandle(InW);
      InW:= 0;
    end
    else
    begin
      CloseHandle(InW);
      InW:= 0;
      if WaitForSingleObject(Pi.hProcess, CModuleWaitMs) <> WAIT_OBJECT_0 then
      begin
        TerminateProcess(Pi.hProcess, 1);
        raise EInvalidOpException.Create('module ' + pExe + ' did not exit in 120 s');
      end;
      var Ec: DWORD;
      GetExitCodeProcess(Pi.hProcess, Ec);
      Result.Code:= Integer(Ec);
    end;
    WaitForSingleObject(Pi.hProcess, CModuleWaitMs);
  finally
    if InW <> 0 then
      CloseHandle(InW);
    CloseHandle(Pi.hThread);
    CloseHandle(Pi.hProcess);
  end;
  Result.Out:= TFile.ReadAllBytes(OutPath);
  Result.Err:= TEncoding.UTF8.GetString(TFile.ReadAllBytes(ErrPath));
end;

/// <summary>Splits stdout into frames; pNoise = a byte sequence that is not a frame. The caller frees every Msg.</summary>
function SplitFrames(const pBytes: TBytes; out pNoise: Boolean): TArray<TFrame>;
begin
  Result:= nil;
  pNoise:= False;
  var Pos: Integer:= 0;
  while Pos < Length(pBytes) do
  begin
    if (Length(pBytes) - Pos < CFrameHeader) or (pBytes[Pos] <> CMagicD) or (pBytes[Pos + 1] <> CMagicL) then
    begin
      pNoise:= True;
      Break;
    end;
    var F: TFrame;
    F.Typ:= Chr(pBytes[Pos + 2]);
    F.Len:= PCardinal(@pBytes[Pos + 4])^;
    F.Msg:= nil;
    if Int64(Pos) + CFrameHeader + F.Len > Length(pBytes) then
    begin
      pNoise:= True;
      Break;
    end;
    if F.Typ = 'J' then
      F.Msg:= TJSONObject.ParseJSONValue(TEncoding.UTF8.GetString(pBytes, Pos + CFrameHeader, Integer(F.Len))) as TJSONObject;
    Result:= Result + [F];
    Inc(Pos, CFrameHeader + Integer(F.Len));
  end;
end;

procedure FreeFrames(var pFrames: TArray<TFrame>);
begin
  for var F: TFrame in pFrames do
    F.Msg.Free;
  pFrames:= nil;
end;

/// <summary>The string value of a member of a frame message ('' when absent).</summary>
function Member(pMsg: TJSONObject; const pName: string): string;
begin
  Result:= '';
  if pMsg <> nil then
  begin
    var V: TJSONValue:= pMsg.FindValue(pName);
    if V <> nil then
      Result:= V.Value;
  end;
end;

/// <summary>The first frame whose message has t = pType (nil when none).</summary>
function FirstOfType(const pFrames: TArray<TFrame>; const pType: string): TJSONObject;
begin
  Result:= nil;
  for var F: TFrame in pFrames do
    if (F.Msg <> nil) and (Member(F.Msg, 't') = pType) then
      Exit(F.Msg);
end;

/// <summary>The caps array of a hello / caps object joined by commas.</summary>
function CapsOf(pMsg: TJSONObject): string;
begin
  Result:= '';
  if pMsg = nil then
    Exit;
  var A: TJSONValue:= pMsg.FindValue('caps');
  if A is TJSONArray then
    for var I: Integer:= 0 to TJSONArray(A).Count - 1 do
      Result:= Result + (if I > 0 then ',' else '') + TJSONArray(A).Items[I].Value;
end;

/// <summary>Builds one test exe or the fake module with the repo bat (gated), the old exe deleted first; records the check.</summary>
procedure BuildOne(pSeq: TT4e3Seq; const pBatRel, pPlat, pOldExe: string);
begin
  System.SysUtils.DeleteFile(pOldExe);
  TT4e3.BuildSoft(pSeq, pBatRel, [pPlat], CErrRx);
end;

procedure RunUnitTests(pSeq: TT4e3Seq; const pPlat, pWork: string);
begin
  var Exe: string:= TDLPaths.Repo('tests\pipemod\bin\' + pPlat + '\PipeModTests.exe');
  if not TFile.Exists(Exe) then
  begin
    pSeq.Add(False, 'PipeModTests ' + pPlat + ' exe exists: ' + Exe);
    Exit;
  end;
  var R: TDLProcResult:= TDLProcess.Run(Exe, [], pWork, CRunTimeoutMs);
  var Sum: string:= TT4e3.LastLine(R.Both, '^SUMMARY pass=(\d+) fail=(\d+)');
  var Mt: TMatch:= TRegEx.Match(Sum, 'pass=(\d+) fail=(\d+)');
  var Ran: Integer:= (if Mt.Success then StrToInt(Mt.Groups[1].Value) else 0);
  pSeq.Add((R.ExitCode = 0) and Mt.Success and TT4e3.Rx(Sum, 'fail=0\b') and (Ran >= CExpectedPass), Sum + ' exit=' + R.ExitCode.ToString);
end;

procedure OutOfProcess(pSeq: TT4e3Seq; const pPlat, pWork, pCanary: string);
begin
  var Fake: string:= TDLPaths.Repo('src\tools\data-modules\fake\' + pPlat + '\Debug\dl-data-fake.exe');
  if not TFile.Exists(Fake) then
  begin
    for var Idx: Integer:= 1 to COutOfProcessChecks do  // the nine out-of-process checks of this platform
      pSeq.Add(False, 'dl-data-fake ' + pPlat + ' exe exists: ' + Fake);
    Exit;
  end;
  var Bits: string:= (if pPlat = 'Win64' then '64' else '32');
  var R: TModRun:= RunModule(Fake, pWork, [
    '{"t":"hello","protocol":1,"host_version":"runner","max_frame":16777216}',
    '{"t":"open","mode":"read","conn":{"password":"' + pCanary + '"},"job":{"id":"runner"}}',
    '{"t":"list-tables"}', '{"t":"read","table":"UNICODE","order_by":["ID"]}', '{"t":"read","table":"BIGBLOB","order_by":["ID"]}', '{"t":"close"}'], '', False);
  var Noise: Boolean;
  var Frames: TArray<TFrame>:= SplitFrames(R.Out, Noise);
  try
    var Hello: TJSONObject:= FirstOfType(Frames, 'hello');
    var Ends: TArray<TJSONObject>:= nil;
    var Blobs: Integer:= 0;
    var BigBlobs: Integer:= 0;
    for var F: TFrame in Frames do
    begin
      if (F.Msg <> nil) and (Member(F.Msg, 't') = 'read-end') then
        Ends:= Ends + [F.Msg];
      if F.Typ = 'B' then
      begin
        Inc(Blobs);
        if F.Len > CMiB then
          Inc(BigBlobs);
      end;
    end;
    pSeq.Add((R.Code = 0) and not Noise, 'exit=' + R.Code.ToString + ' noise=' + BoolToStr(Noise, True));
    pSeq.Add((Hello <> nil) and (Member(Hello, 'kind') = 'fake') and (Member(Hello, 'protocol') = '1') and (Member(Hello, 'bitness') = Bits));
    var Tables: Integer:= 0;
    var TablesMsg: TJSONObject:= FirstOfType(Frames, 'tables');
    if (TablesMsg <> nil) and (TablesMsg.FindValue('tables') is TJSONArray) then
      Tables:= TJSONArray(TablesMsg.FindValue('tables')).Count;
    pSeq.Add((Tables = CTables) and (Length(Ends) = 2) and (Member(Ends[0], 'rows') = CRowsUnicode) and (Member(Ends[1], 'rows') = CRowsBigBlob), 'tables=' + Tables.ToString);
    pSeq.Add((Blobs = CBlobFrames) and (BigBlobs = 0), 'B=' + Blobs.ToString);
    var OutText: string:= TEncoding.ASCII.GetString(R.Out);
    pSeq.Add(not OutText.Contains(pCanary) and not R.Err.Contains(pCanary));
    var Caps: TDLProcResult:= TDLProcess.Run(Fake, ['--caps', '--json'], pWork, CRunTimeoutMs);
    var CapsJson: TJSONObject:= TJSONObject.ParseJSONValue(Caps.StdOut) as TJSONObject;
    try
      var SameCaps: Boolean:= (Hello <> nil) and (CapsJson <> nil);
      if SameCaps then
        SameCaps:= (Member(CapsJson, 'kind') = Member(Hello, 'kind')) and (Member(CapsJson, 'protocol') = Member(Hello, 'protocol')) and (Member(CapsJson, 'bitness') = Member(Hello, 'bitness'));
      pSeq.Add(SameCaps and (CapsOf(CapsJson) = CapsOf(Hello)), Caps.StdOut);
    finally
      CapsJson.Free;
    end;
  finally
    FreeFrames(Frames);
  end;
  var K: TModRun:= RunModule(Fake, pWork, ['{"t":"hello","protocol":1}', '{"t":"close"}'], '', True);
  pSeq.Add(K.Code = 0, 'exit=' + K.Code.ToString);
  // positive controls
  var N: TModRun:= RunModule(Fake, pWork, ['{"t":"hello","protocol":1}', '{"t":"close"}'], '{"stdout_noise":true}', False);
  var NNoise: Boolean;
  var NFrames: TArray<TFrame>:= SplitFrames(N.Out, NNoise);
  FreeFrames(NFrames);
  pSeq.Add(NNoise);
  var L: TModRun:= RunModule(Fake, pWork, ['{"t":"hello","protocol":1}',
    '{"t":"open","mode":"read","conn":{"password":"' + pCanary + '","leak_password":true}}', '{"t":"close"}'], '', False);
  pSeq.Add(L.Err.Contains(pCanary));
end;

procedure Run(pSeq: TT4e3Seq; const pWork: string);
begin
  var Canary: string:= 'Canary-Pw-' + LowerCase(TGUID.NewGuid.ToString.Replace('{', '').Replace('-', '')).Substring(0, CHexLen);
  for var P: string in CPlats do
  begin
    BuildOne(pSeq, 'tests\pipemod\build_pipemod_tests.bat', P, TDLPaths.Repo('tests\pipemod\bin\' + P + '\PipeModTests.exe'));
    BuildOne(pSeq, 'src\tools\data-modules\fake\build_fake.bat', P, TDLPaths.Repo('src\tools\data-modules\fake\' + P + '\Debug\dl-data-fake.exe'));
    RunUnitTests(pSeq, P, pWork);
  end;
  for var P: string in CPlats do
    OutOfProcess(pSeq, P, pWork, Canary);
end;

procedure TDLT4e3PipemodCoreTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4e3pipemodcore');
  var Seq: TT4e3Seq:= TT4e3Seq.Create(FRec, CheckIds);
  try
    Run(Seq, Fx.Work);
  finally
    Seq.Free;
    Fx.Free;
  end;
end;

procedure TDLT4e3PipemodCoreTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e3PipemodCoreTest.T4e3PipemodCoreCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4e3PipemodCoreCheck', CheckIds);
  TDUnitX.RegisterTestFixture(TDLT4e3PipemodCoreTest);

end.
