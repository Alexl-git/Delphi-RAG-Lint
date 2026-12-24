unit DLT.V250lspstderr25.Fixes;

/// <summary>LSPSTDERR25: the plugin's language-server client (TDragLintLspClient.Start) gave the engine one pipe for
/// stdout AND stderr, so any stderr note ("N of M indexed file(s) changed ...", manifest notes) landed inside the
/// Content-Length framed JSON-RPC stream and desynchronised the reader. Now stderr has its own pipe and a drainer
/// thread that forwards each line to the plugin log (and TDragLintLspClient.OnStderrLine).</summary>
/// <remarks>The stub server is DLTester1.exe itself: this unit's initialization answers `lsp` when the environment
/// variable DLT_V250_LSPSTUB is set (mode err = stderr notes between and inside the frames, quiet = none) and ends
/// the process before DUnitX starts. Category v250lspstderr25.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Stdout stays JSON-RPC only; stderr goes to the log.</summary>
  [TestFixture]
  [Category('v250lspstderr25')]
  TDLV250LspStderrTest = class
  public
    /// <summary>A server that writes stderr notes between two frames and inside one: both responses still parse.</summary>
    [Test] procedure StderrNotesDoNotBreakTheFraming;
    /// <summary>Control: a server with no stderr output is answered as before and the line hook stays silent.</summary>
    [Test] procedure QuietServerIsUnchanged;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.JSON,
  Winapi.Windows,
  DragLint.Plugin.LspClient;

const
  STUB_ENV     = 'DLT_V250_LSPSTUB';
  MODE_ERR     = 'err';
  MODE_QUIET   = 'quiet';
  REQUEST_MS   = 8000;
  STOP_LIMIT_MS = 3000;
  LINES_WAIT_MS = 5000;
  HALVES       = 2;
  POLL_MS      = 20;
  EXPECT_LINES  = 6;
  CRLF2        = #13#10#13#10;
  LENGTH_TAG   = 'Content-Length:';
  LENGTH_DIGITS = 12;
  NOTE_BETWEEN = 'stub-note: 1 of 2 indexed file(s) changed since this index was built';
  NOTE_INSIDE  = 'stub-note: written inside a frame';
  NOTE_AFTER   = 'stub-note: after the frame';

{ ---- the stub server (child process) ---- }

procedure WriteRaw(pHandle: THandle; const pText: AnsiString);
var
  Done: DWORD;
begin
  if (pText <> '') and not WriteFile(pHandle, pText[1], Length(pText), Done, nil) then RaiseLastOSError;
end;

function ReadStdinFrame(pIn: THandle; out pBody: AnsiString): Boolean;
var
  Head: AnsiString;
  Ch  : AnsiChar;
  Got : DWORD;
  Len : Integer;
begin
  Result:= False;
  pBody:= '';
  Head:= '';
  while (Length(Head) < Length(CRLF2)) or (Copy(Head, Length(Head) - Length(CRLF2) + 1, Length(CRLF2)) <> CRLF2) do
  begin
    if not ReadFile(pIn, Ch, 1, Got, nil) or (Got = 0) then Exit;
    Head:= Head + Ch;  // dl:ok concat-in-loop@5316 -- REVIEWED 2026-12-23 LSPSTDERR25: stub header is at most 40 bytes, test-only child process
  end;
  Len:= StrToIntDef(Trim(string(Copy(Head, Pos(LENGTH_TAG, string(Head)) + Length(LENGTH_TAG), LENGTH_DIGITS))), 0);
  SetLength(pBody, Len);
  for var I: Integer:= 1 to Len do
  begin
    if not ReadFile(pIn, Ch, 1, Got, nil) or (Got = 0) then Exit;
    pBody[I]:= Ch;
  end;
  Result:= True;
end;

procedure StubReply(pOut, pErr: THandle; const pMode: string; pId: Integer; const pMethod: string);
var
  Body: AnsiString;
  Cut : Integer;
begin
  Body:= AnsiString(Format('{"jsonrpc":"2.0","id":%d,"result":{"echo":"%s"}}', [pId, pMethod]));
  Cut:= Length(Body) div HALVES;
  if SameText(pMode, MODE_ERR) then WriteRaw(pErr, AnsiString(NOTE_BETWEEN + #13#10));
  WriteRaw(pOut, AnsiString(Format('Content-Length: %d', [Length(Body)])) + CRLF2 + Copy(Body, 1, Cut));
  if SameText(pMode, MODE_ERR) then WriteRaw(pErr, AnsiString(NOTE_INSIDE + #13#10));
  WriteRaw(pOut, Copy(Body, Cut + 1, Length(Body)));
  if SameText(pMode, MODE_ERR) then WriteRaw(pErr, AnsiString(NOTE_AFTER + #13#10));
end;

function StubMain: Boolean;
var
  Mode : string;
  Body : AnsiString;
  Msg  : TJSONValue;
  HIn  : THandle;
  HOut : THandle;
  HErr : THandle;
begin
  Mode:= GetEnvironmentVariable(STUB_ENV);
  Result:= (Mode <> '') and SameText(ParamStr(1), 'lsp');
  if not Result then Exit;
  HIn := GetStdHandle(STD_INPUT_HANDLE);
  HOut:= GetStdHandle(STD_OUTPUT_HANDLE);
  HErr:= GetStdHandle(STD_ERROR_HANDLE);
  while ReadStdinFrame(HIn, Body) do
  begin
    Msg:= TJSONObject.ParseJSONValue(string(Body));
    try
      if (Msg is TJSONObject) and Assigned(TJSONObject(Msg).GetValue('id')) then
        StubReply(HOut, HErr, Mode, TJSONObject(Msg).GetValue<Integer>('id'), TJSONObject(Msg).GetValue<string>('method', ''));
    finally
      Msg.Free;
    end;
  end;
end;

{ ---- the tests ---- }

type
  TRun = record
    Echo1: string;
    Echo2: string;
    Lines       : TArray<string>;
    StopMs      : UInt64;
  end;

function EchoOf(pClient: TDragLintLspClient; const pMethod: string): string;
var
  Reply: TJSONValue;
begin
  Result:= '<nil>';
  Reply:= pClient.Request(pMethod, nil, REQUEST_MS);
  if not Assigned(Reply) then Exit;
  try
    Result:= Reply.GetValue<string>('result.echo', '<no echo>');
  finally
    Reply.Free;
  end;
end;

function RunStub(const pMode: string): TRun;
var
  C   : TDragLintLspClient;
  Seen: TArray<string>;
  Lock: TObject;
  T0  : UInt64;
begin
  Seen:= nil;
  Lock:= TObject.Create;
  SetEnvironmentVariable(STUB_ENV, PChar(pMode));
  C:= TDragLintLspClient.Create;
  C.OnStderrLine:=
    procedure(pLine: string)
    begin
      TMonitor.Enter(Lock);
      try
        Seen:= Seen + [pLine];
      finally
        TMonitor.Exit(Lock);
      end;
    end;
  try
    if not C.Start(ParamStr(0)) then raise EInvalidOpException.Create('stub did not start: ' + C.LastError);
    Result.Echo1:= EchoOf(C, 'first');
    Result.Echo2:= EchoOf(C, 'second');
    T0:= GetTickCount64;
    while (Length(Seen) < EXPECT_LINES) and (GetTickCount64 - T0 < LINES_WAIT_MS) and SameText(pMode, MODE_ERR) do Sleep(POLL_MS);
    T0:= GetTickCount64;
    C.Stop;
    Result.StopMs:= GetTickCount64 - T0;
  finally
    C.Free;
    SetEnvironmentVariable(STUB_ENV, nil);
  end;
  TMonitor.Enter(Lock);
  try
    Result.Lines:= Copy(Seen);
  finally
    TMonitor.Exit(Lock);
    Lock.Free;
  end;
end;

procedure TDLV250LspStderrTest.StderrNotesDoNotBreakTheFraming;
begin
  var R: TRun:= RunStub(MODE_ERR);
  Assert.AreEqual('first', R.Echo1, 'the first response parses although stderr notes surround and split it');
  Assert.AreEqual('second', R.Echo2, 'the second response parses');
  Assert.AreEqual<Integer>(EXPECT_LINES, Length(R.Lines), 'three stderr notes per request reach the line hook');
  Assert.AreEqual(NOTE_BETWEEN, R.Lines[0]);
  Assert.AreEqual(NOTE_INSIDE, R.Lines[1]);
  Assert.AreEqual(NOTE_AFTER, R.Lines[2], 'each line whole, in order, trimmed');
  Assert.IsTrue(R.StopMs < STOP_LIMIT_MS, 'Stop returns promptly with the stderr drainer running: ' + R.StopMs.ToString);
end;

procedure TDLV250LspStderrTest.QuietServerIsUnchanged;
begin
  var R: TRun:= RunStub(MODE_QUIET);
  Assert.AreEqual('first', R.Echo1, 'control: no stderr, first response');
  Assert.AreEqual('second', R.Echo2, 'control: no stderr, second response');
  Assert.AreEqual<Integer>(0, Length(R.Lines), 'control: a quiet server tells the line hook nothing');
  Assert.IsTrue(R.StopMs < STOP_LIMIT_MS, 'control: Stop prompt: ' + R.StopMs.ToString);
end;

initialization
  if StubMain then
    ExitProcess(0);  // dl:ok halt-in-library@dcf8 -- REVIEWED 2026-12-23 LSPSTDERR25: child-process switch: DLTester1.exe re-launched as the stub language server ends here before DUnitX starts; never reached in a test run
  TDUnitX.RegisterTestFixture(TDLV250LspStderrTest);

end.
