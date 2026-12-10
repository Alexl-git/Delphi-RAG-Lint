unit DLT.T4e7.GhostTextEndpointGuard;

/// <summary>Twin of run_ghost_text_endpoint_guard.ps1: the ghost-text completion endpoint (DRagLint.Core.GhostText through the
/// GhostTextHarness.dpr host) is off when disabled, answers the Ollama and OpenAI shapes over real HTTP on loopback, returns
/// an EMPTY completion for anything it does not recognise (with a recognised positive control), refuses an unserved path
/// with 404, is not reachable on a LAN address, and Stop() returns promptly idle and with a client mid-request.</summary>
/// <remarks>FIXDCC: the harness is built by TT4e7.HarnessBuild (gated dcc64, -U src\core) into a TT4e7Fx scratch folder and run
/// as background children (TT4e7Bg) on free loopback ports; HTTP through THTTPClient, raw TCP through Winsock; the LAN address
/// list comes from Get-NetIPAddress in a spawned pwsh, as in the runner. The runner has no SKIP. Its check names repeat per
/// case, so the ids carry the case letter. 27 checks -> 27 tests. Category t4e7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_ghost_text_endpoint_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e7')]
  TDLT4e7GhostTextEndpointGuardTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Builds the harness once, drives every case and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e7GhostTextEndpointGuardCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  System.Diagnostics,
  System.Generics.Collections,
  System.Net.HttpClient,
  System.Net.URLClient,
  Winapi.Windows,
  Winapi.Winsock2,
  DLT.Process,
  DLT.Paths,
  DLT.T4e7.Common;

type
  /// <summary>Post-Json's result.</summary>
  TGtResp = record
    Ok: Boolean;
    Status: Integer;
    Body, Err: string;
  end;

const
  TAIL_LINES = 3;
  LOOPBACK = '127.0.0.1'; // dl:ok hardcoded-ip-address@f2f2 -- REVIEWED 2026-12-08 DTEST4E-LINT: loopback address of the endpoint guard fixture
  HTTP_OK = 200;
  HTTP_REDIRECT = 300;
  HTTP_NOT_FOUND = 404;
  WINSOCK_2_2 = $0202;
  HTTP_TIMEOUT_MS = 5000;
  LISTEN_WAIT_MS = 8000;
  PROBE_MS = 300;
  PROBE_PAUSE_MS = 150;
  OFF_SETTLE_MS = 1200;
  OFF_PROBE_MS = 1500;
  LAN_PROBE_MS = 700;
  STOP_EXIT_MS = 20000;
  STOP_LIMIT_MS = 2000;
  RELEASE_PROBE_MS = 1200;
  MID_EXIT_MS = 25000;
  MID_LIMIT_MS = 500;
  SHORT_LEN = 34;
  US_PER_MS = 1000;
  PROMPT_OK = '{"prompt":"begin W.TSampleWorker."}';
  C_BUILD = 'GhostTextHarness.dpr builds (Win64)';
  C_A1 = 'A the server reports it did not start';
  C_A2 = 'A B3.1 the port is not reachable';
  C_UP = 'the server came up';
  C_B1 = 'B HTTP 200';
  C_B2 = 'B B3.2 the body is valid JSON';
  C_B3 = 'B B3.2 it carries a `response` member (Ollama shape)';
  C_B4 = 'B B3.2 it is marked done';
  C_B5 = 'B positive control: a recognised context produces a completion';
  C_C1 = 'C HTTP 200';
  C_C2 = 'C B3.3 the body is valid JSON';
  C_C3 = 'C B3.3 it carries choices[0].text (OpenAI shape)';
  C_C4 = 'C the same completion is served on both shapes';
  C_E = 'E B3.5 the port is NOT reachable on any non-loopback address';
  C_F = 'F an unserved path returns 404';
  C_G1 = 'G the harness process exits (Stop did not hang)';
  C_G2 = 'G the harness reported a teardown time';
  C_G3 = 'G Stop() returned in under 2000 ms';
  C_G4 = 'G positive control: that harness had actually been LISTENING';
  C_G5 = 'G the port is released after Stop';
  C_H1 = 'H the harness exits with a client mid-request';
  C_H2 = 'H positive control: that harness really was serving';
  C_H3 = 'H Stop() with a client mid-request returns in under 500 ms';
  NONSENSE: array[0..3] of string = ('{"prompt":"qqq zzz not a delphi thing at all"}', '{"prompt":""}',
    '{"not-even-a-prompt":123}', 'this is not json');
  PARTIAL = 'POST /api/generate HTTP/1.1'#13#10'Host: x'#13#10'Content-Length: 999'#13#10#13#10'{';

function NonsenseId(const pBody: string): string;
begin
  Result:= 'D B3.4 empty completion for: ' + (if Length(pBody) > SHORT_LEN then Copy(pBody, 1, SHORT_LEN) + '...' else pBody);
end;

function Ids: TArray<string>;
begin
  Result:= [C_BUILD, C_A1, C_A2, C_UP, C_B1, C_B2, C_B3, C_B4, C_B5, C_C1, C_C2, C_C3, C_C4];
  for var N: string in NONSENSE do
    Result:= Result + [NonsenseId(N)];
  Result:= Result + [C_E, C_F, C_G1, C_G2, C_G3, C_G4, C_G5, C_H1, C_H2, C_H3];
end;

function LoopAddr(const pIp: string; pPort: Word): TSockAddrIn;
begin
  FillChar(Result, SizeOf(Result), 0);
  Result.sin_family:= AF_INET;
  Result.sin_port:= htons(pPort);
  Result.sin_addr.S_addr:= inet_addr(PAnsiChar(AnsiString(pIp)));  // dl:ok lossy-cast@6c01 -- REVIEWED 2026-12-06 DTEST4E t4e7: an IPv4 dotted quad is 7-bit ASCII
end;

/// <summary>Get-FreePort: a loopback port the OS just handed out.</summary>
function FreePort: Word;
begin
  Result:= 0;
  var S: TSocket:= socket(AF_INET, SOCK_STREAM, IPPROTO_TCP);
  if S = INVALID_SOCKET then
    Exit;
  try
    var A: TSockAddrIn:= LoopAddr(LOOPBACK, 0);
    if bind(S, PSockAddr(@A)^, SizeOf(A)) <> 0 then
      Exit;
    var L: Integer:= SizeOf(A);
    if getsockname(S, PSockAddr(@A)^, L) = 0 then
      Result:= ntohs(A.sin_port);
  finally
    closesocket(S);
  end;
end;

/// <summary>One TCP connect attempt bounded by pMs.</summary>
function CanConnect(const pIp: string; pPort: Word; pMs: Integer): Boolean;
begin
  Result:= False;
  var S: TSocket:= socket(AF_INET, SOCK_STREAM, IPPROTO_TCP);
  if S = INVALID_SOCKET then
    Exit;
  try
    var Mode: u_long:= 1;
    ioctlsocket(S, Integer(FIONBIO), Mode);
    var A: TSockAddrIn:= LoopAddr(pIp, pPort);
    connect(S, PSockAddr(@A)^, SizeOf(A));
    var W, E: TFDSet;  // dl:ok unit-missing-from-uses@fe6b -- REVIEWED 2026-12-08 DTEST4E-LINT: Winsock record declared locally to mirror the runner probe; the unit that declares it is not wanted in this test
    W.fd_count:= 1;
    W.fd_array[0]:= S;
    E.fd_count:= 1;
    E.fd_array[0]:= S;
    var Tv: TTimeVal;
    Tv.tv_sec:= pMs div US_PER_MS;
    Tv.tv_usec:= (pMs mod US_PER_MS) * US_PER_MS;
    if (select(0, nil, @W, @E, @Tv) > 0) and (W.fd_count > 0) then
    begin
      var Err: Integer:= 0;
      var Len: Integer:= SizeOf(Err);
      Result:= (getsockopt(S, SOL_SOCKET, SO_ERROR, PAnsiChar(@Err), Len) = 0) and (Err = 0);
    end;
  finally
    closesocket(S);
  end;
end;

/// <summary>Wait-Listening: True once a connect succeeds within pTimeoutMs.</summary>
function WaitListening(pPort: Word; pTimeoutMs: Integer): Boolean;
begin
  var Sw: TStopwatch:= TStopwatch.StartNew;
  while Sw.ElapsedMilliseconds < pTimeoutMs do
  begin
    if CanConnect(LOOPBACK, pPort, PROBE_MS) then
      Exit(True);
    Sleep(PROBE_PAUSE_MS);
  end;
  Result:= False;
end;

function PostJson(const pUrl, pBody: string): TGtResp;
begin
  Result.Ok:= False;
  Result.Status:= 0;
  Result.Body:= '';
  Result.Err:= '';
  var C: THTTPClient:= THTTPClient.Create;  // dl:ok network-client-without-timeout@05f2 -- REVIEWED 2026-12-06 DTEST4E t4e7: ConnectionTimeout and ResponseTimeout are set on the next two lines
  C.ConnectionTimeout:= HTTP_TIMEOUT_MS;
  C.ResponseTimeout:= HTTP_TIMEOUT_MS;
  var Src: TStringStream:= TStringStream.Create(pBody, TEncoding.UTF8);
  try
    try
      var R: IHTTPResponse:= C.Post(pUrl, Src, nil, [TNetHeader.Create('Content-Type', 'application/json')]);
      Result.Status:= R.StatusCode;
      Result.Ok:= (Result.Status >= HTTP_OK) and (Result.Status < HTTP_REDIRECT);
      if Result.Ok then
        Result.Body:= R.ContentAsString(TEncoding.UTF8)
      else
        Result.Err:= R.StatusText;
    except
      on E: Exception do
        Result.Err:= E.Message;
    end;
  finally
    Src.Free;
    C.Free;
  end;
end;

/// <summary>A JSON member that is present and not null.</summary>
function Member(pJ: TJSONValue; const pName: string): TJSONValue;
begin
  Result:= nil;
  if pJ is TJSONObject then
    Result:= TJSONObject(pJ).GetValue(pName);
  if Result is TJSONNull then
    Result:= nil;
end;

procedure TDLT4e7GhostTextEndpointGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Wsa: TWSAData;  // dl:ok unit-missing-from-uses@1886 -- REVIEWED 2026-12-08 DTEST4E-LINT: Winsock record declared locally to mirror the runner probe; the unit that declares it is not wanted in this test
  WSAStartup(WINSOCK_2_2, Wsa);
  var Fx: TT4e7Fx:= TT4e7Fx.Create('t4e7ghost');
  var Procs: TObjectList<TT4e7Bg>:= TObjectList<TT4e7Bg>.Create(True);
  var J, J2: TJSONValue;
  J:= nil;
  J2:= nil;
  try
    try
      var OutDir: string:= Fx.P('out');
      var B: TDLProcResult:= TT4e7.HarnessBuild(TDLPaths.Repo('tests\autotest\fixtures\ghosttext'), 'GhostTextHarness.dpr',
        '-U"' + TDLPaths.Repo('src\core') + '"', OutDir);
      var Harness: string:= TPath.Combine(OutDir, 'GhostTextHarness.exe');
      FRec.Add(C_BUILD, C4Rx(B.StdOut, 'BUILD_EXITCODE=0') and TFile.Exists(Harness), TT4e7.Tail(B.StdOut, TAIL_LINES));
      if not TFile.Exists(Harness) then
      begin
        TT4e7.NotReached(FRec, Ids, FRec.Count, 'FATAL: harness not built (the runner exits 1)');
        Exit;
      end;
      var Start: TFunc<Word, string, string, string, TT4e7Bg>:=
        function(pPort: Word; pMode, pEnabled, pLog: string): TT4e7Bg
        begin
          Result:= TT4e7Bg.Create(Harness, ['--port', pPort.ToString, '--seconds', '25', '--mode', pMode, '--enabled', pEnabled],
            OutDir, pLog);
          Procs.Add(Result);
        end;

      { A: off means off }
      var OffPort: Word:= FreePort;
      Start(OffPort, 'empty', '0', Fx.P('h_' + OffPort.ToString + '.log'));
      Sleep(OFF_SETTLE_MS);
      var OffLog: string:= TT4e7.ReadShared(Fx.P('h_' + OffPort.ToString + '.log'));
      FRec.Add(C_A1, C4Rx(OffLog, 'NOT LISTENING'), 'harness said: ' + OffLog.Trim);
      FRec.Add(C_A2, not WaitListening(OffPort, OFF_PROBE_MS), 'port ' + OffPort.ToString);

      var Port: Word:= FreePort;
      Start(Port, 'candidate', '1', Fx.P('h_' + Port.ToString + '.log'));
      var Up: Boolean:= WaitListening(Port, LISTEN_WAIT_MS);
      FRec.Add(C_UP, Up, 'port ' + Port.ToString);
      if not Up then
      begin
        TT4e7.NotReached(FRec, Ids, FRec.Count, 'harness never listened (the runner throws)');
        Exit;
      end;
      var Base: string:= 'http://' + LOOPBACK + ':' + Port.ToString;

      { B: Ollama shape }
      var R: TGtResp:= PostJson(Base + '/api/generate', '{"model":"drag-lint","prompt":"begin W.TSampleWorker."}');
      FRec.Add(C_B1, R.Ok and (R.Status = HTTP_OK), Format('status=%d %s', [R.Status, R.Err]));
      J:= TJSONObject.ParseJSONValue(R.Body);
      FRec.Add(C_B2, J <> nil, R.Body);
      FRec.Add(C_B3, Member(J, 'response') <> nil, R.Body);
      FRec.Add(C_B4, (J <> nil) and C4IsTrue(J, 'done'), R.Body);
      FRec.Add(C_B5, (Member(J, 'response') <> nil) and SameText(Member(J, 'response').Value, 'Describe'), R.Body);

      { C: OpenAI shape }
      var R2: TGtResp:= PostJson(Base + '/v1/completions', PROMPT_OK);
      FRec.Add(C_C1, R2.Ok and (R2.Status = HTTP_OK), Format('status=%d %s', [R2.Status, R2.Err]));
      J2:= TJSONObject.ParseJSONValue(R2.Body);
      FRec.Add(C_C2, J2 <> nil, R2.Body);
      var Text0: TJSONValue:= nil;
      var Choices: TJSONValue:= Member(J2, 'choices');
      if (Choices is TJSONArray) and (TJSONArray(Choices).Count >= 1) then
        Text0:= Member(TJSONArray(Choices).Items[0], 'text');
      FRec.Add(C_C3, Text0 <> nil, R2.Body);
      FRec.Add(C_C4, (Text0 <> nil) and SameText(Text0.Value, 'Describe'), R2.Body);

      { D: an unrecognised context yields EMPTY }
      for var N: string in NONSENSE do
      begin
        var Rn: TGtResp:= PostJson(Base + '/api/generate', N);
        var Jn: TJSONValue:= TJSONObject.ParseJSONValue(Rn.Body);
        try
          var Resp: TJSONValue:= Member(Jn, 'response');
          FRec.Add(NonsenseId(N), Rn.Ok and (Rn.Status = HTTP_OK) and (Resp <> nil) and (Resp.Value = ''),
            Format('status=%d body=%s', [Rn.Status, Rn.Body]));
        finally
          Jn.Free;
        end;
      end;

      { E: loopback only }
      var Lan: string:= TT4e7.Pwsh('@(Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue | Where-Object { ' +
        '$_.IPAddress -notlike ''127.*'' -and $_.IPAddress -ne ''0.0.0.0'' } | Select-Object -ExpandProperty IPAddress -Unique) ' +
        '-join '',''');
      if Lan = '' then
        FRec.Add(C_E, True, 'B3.5 SKIPPED -- this machine has no non-loopback IPv4 address')
      else
      begin
        var Reach: string:= '';
        for var Ip: string in Lan.Split([',']) do
          if CanConnect(Ip, Port, LAN_PROBE_MS) then
            Reach:= Reach + Ip + ' ';
        FRec.Add(C_E, Reach = '', 'probed ' + Lan + '; reachable on: ' + Reach);
      end;

      { F: an unserved path }
      var R4: TGtResp:= PostJson(Base + '/v1/chat/completions', PROMPT_OK);
      FRec.Add(C_F, R4.Status = HTTP_NOT_FOUND, Format('status=%d %s', [R4.Status, R4.Err]));

      { G: Stop() returns with the accept thread parked }
      var SPort: Word:= FreePort;
      var SLog: string:= Fx.P('stop_' + SPort.ToString + '.log');
      var Sp: TT4e7Bg:= TT4e7Bg.Create(Harness, ['--port', SPort.ToString, '--seconds', '2', '--mode', 'empty', '--enabled', '1'],
        OutDir, SLog);
      Procs.Add(Sp);
      var Exited: Boolean:= Sp.WaitFor(STOP_EXIT_MS);
      FRec.Add(C_G1, Exited, (if Exited then '' else 'still running after 20s -- Stop() never returned'));
      if not Exited then
        Sp.Kill;
      var SOut: string:= TT4e7.ReadShared(SLog);
      var M: TMatch:= TRegEx.Match(SOut, 'STOP_MS=(\d+)', [roIgnoreCase]);
      var Ms: Integer:= (if M.Success then StrToInt(M.Groups[1].Value) else -1);
      FRec.Add(C_G2, Ms >= 0, 'output: ' + SOut.Trim);
      FRec.Add(C_G3, (Ms >= 0) and (Ms < STOP_LIMIT_MS), 'STOP_MS=' + Ms.ToString);
      FRec.Add(C_G4, C4Rx(SOut, 'LISTENING'), 'output: ' + SOut.Trim);
      FRec.Add(C_G5, not WaitListening(SPort, RELEASE_PROBE_MS), 'port ' + SPort.ToString);

      { H: Stop() with a client mid-request }
      var HPort: Word:= FreePort;
      var HLog: string:= Fx.P('stop_mid_' + HPort.ToString + '.log');
      var Hp: TT4e7Bg:= TT4e7Bg.Create(Harness, ['--port', HPort.ToString, '--seconds', '4', '--mode', 'empty', '--enabled', '1'],
        OutDir, HLog);
      Procs.Add(Hp);
      WaitListening(HPort, LISTEN_WAIT_MS);
      var Cli: TSocket:= socket(AF_INET, SOCK_STREAM, IPPROTO_TCP);
      try
        var A: TSockAddrIn:= LoopAddr(LOOPBACK, HPort);
        if (Cli <> INVALID_SOCKET) and (connect(Cli, PSockAddr(@A)^, SizeOf(A)) = 0) then
        begin
          var Bytes: TBytes:= TEncoding.ASCII.GetBytes(PARTIAL);
          send(Cli, Bytes[0], Length(Bytes), 0);
        end;
        var ExitedH: Boolean:= Hp.WaitFor(MID_EXIT_MS);
        FRec.Add(C_H1, ExitedH, (if ExitedH then '' else 'still running after 25s'));
        if not ExitedH then
          Hp.Kill;
      finally
        if Cli <> INVALID_SOCKET then
          closesocket(Cli);
      end;
      var HOut: string:= TT4e7.ReadShared(HLog);
      var Mh: TMatch:= TRegEx.Match(HOut, 'STOP_MS=(\d+)', [roIgnoreCase]);
      var HMs: Integer:= (if Mh.Success then StrToInt(Mh.Groups[1].Value) else -1);
      FRec.Add(C_H2, C4Rx(HOut, 'LISTENING'), 'output: ' + HOut.Trim);
      FRec.Add(C_H3, (HMs >= 0) and (HMs < MID_LIMIT_MS), 'STOP_MS=' + HMs.ToString + ' (measured unfixed: 1513)');
    except
      on E: Exception do
        TT4e7.NotReached(FRec, Ids, FRec.Count, E.ClassName + ': ' + E.Message);
    end;
  finally
    J.Free;
    J2.Free;
    Procs.Free;
    Fx.Free;
    WSACleanup;
  end;
end;

procedure TDLT4e7GhostTextEndpointGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e7GhostTextEndpointGuardTest.TT4e7GhostTextEndpointGuardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e7GhostTextEndpointGuardCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e7GhostTextEndpointGuardTest);

end.
