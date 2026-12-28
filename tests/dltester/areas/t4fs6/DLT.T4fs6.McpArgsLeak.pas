unit DLT.T4fs6.McpArgsLeak;

/// <summary>Twin of run_mcp_args_leak.ps1 (1.39.1): a tools/call whose `arguments` is NOT an object must not leak. TMCPServer.DispatchToolsCall made a
/// fresh empty TJSONObject for a missing or non-object `arguments` but freed it only for the MISSING case, so "arguments": "x" leaked one object
/// per call. One `serve` process; a warm-up batch, then two equal batches (CONTROL: "arguments": {}; ASSERT: "arguments": "x"), each followed by
/// every reply read and a read of the process's private bytes. The growth over the ASSERT batch must stay under 8 MB like the control's.</summary>
/// <remarks>4 tests, 1:1 with the runner's Check lines. Live stdio over TT4fPipe in chunks (requests written, replies drained, so neither pipe
/// fills); the child's private bytes come from GetProcessMemoryInfo on the PID found by parent (this tester process) and image name. Batch size
/// N = 150000 as the runner's default. Category t4fs6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_mcp_args_leak.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs6')]
  TDLT4fs6McpArgsLeakTest = class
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
    procedure T1McpArgsLeakCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  Winapi.Windows,
  Winapi.PsAPI,
  DLT.T4f.Common,
  DLT.T4fs2.Common,
  DLT.T4fs4.Common;

const
  ID_WARM = 'warm-up: every call answered';
  ID_ANS = 'every call answered';
  ID_CTRL = 'CONTROL: 150000 calls with arguments {} grow private bytes < 8 MB';
  ID_ASSERT = 'ASSERT: 150000 calls with arguments "x" grow private bytes < 8 MB (no per-call leak)';
  N_CALLS = 150000;
  N_WARM = 20000;
  CHUNK = 500; { with 16 the 20000 hand-overs took 21 minutes on a full machine, the calls themselves seconds }
  PIPE_BYTES = 1024 * 1024; { holds a chunk and its replies, so neither side waits for the other }
  REPLY_WAIT_MS = 60000;
  GROW_LIMIT_MB = 8;
  MB = 1024 * 1024;
  EXIT_MS = 30000;
  FIND_MS = 10000;
  SRC = 'unit uA;'#10#10'interface'#10#10'procedure DoA;'#10#10'implementation'#10#10'procedure DoA;'#10'begin'#10'end;'#10#10'end.'#10;

type
  TBatchResult = record
    Replies: Integer;
    Target: Integer;
    Private_: Int64;
  end;

/// <summary>PrivateUsage of a process in bytes (0 when it cannot be opened).</summary>
function PrivateBytes(pPid: Cardinal): Int64;
begin
  Result:= 0;
  var H: THandle:= OpenProcess(PROCESS_QUERY_INFORMATION or PROCESS_VM_READ, False, pPid);
  if H = 0 then
    Exit;
  try
    var C: PROCESS_MEMORY_COUNTERS_EX;
    C.cb:= SizeOf(C);
    if GetProcessMemoryInfo(H, @C, SizeOf(C)) then
      Result:= Int64(C.PrivateUsage);
  finally
    CloseHandle(H);
  end;
end;

/// <summary>The runners' Batch (pStalled: set when a reply missed REPLY_WAIT_MS; this and every later batch then stop at once): pCount tools/call lines with the given arguments JSON; every reply (a line with "id") is read before the next chunk.</summary>
function Batch(pPipe: TT4fPipe; pPid: Cardinal; var pNextId: Integer; pCount: Integer; const pArgsJson: string; var pReplies: Integer; var pStalled: Boolean): TBatchResult;
begin
  Result.Target:= pReplies + pCount;
  var SB: TStringBuilder:= TStringBuilder.Create;
  try
    var Sent: Integer:= 0;
    while (Sent < pCount) and not pStalled do
    begin
      SB.Clear;
      var K: Integer:= 0;
      while (K < CHUNK) and (Sent + K < pCount) do
      begin
        SB.Append('{"jsonrpc":"2.0","id":').Append(pNextId).Append(',"method":"tools/call","params":{"name":"no_such_tool","arguments":').Append(pArgsJson).Append('}}'#13#10);
        Inc(pNextId);
        Inc(K);
      end;
      pPipe.Send(SB.ToString);
      Inc(Sent, K);
      for var R: Integer:= 1 to K do
      begin
        var Line: string;
        if not pPipe.ReadLine(REPLY_WAIT_MS, Line) then
        begin
          pStalled:= True; { TWINTIMEOUT 1.71: no reply: stop sending; the old Break left only the inner loop and 9375 chunks x 60 s followed }
          Break;
        end;
        if Line.Contains('"id"') then
          Inc(pReplies);
      end;
    end;
  finally
    SB.Free;
  end;
  Result.Replies:= pReplies;
  Result.Private_:= PrivateBytes(pPid);
end;

procedure TDLT4fs6McpArgsLeakTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs6al');
  TS4.SetEnv('DRAGLINT_CONTEXT_DEFAULTS', Fx.P('no-defaults.json'));
  try
    Fx.Put('src\uA.pas', SRC);
    var Db: string:= TT4fDb.Guard(Fx.P('calls.sqlite'));
    TS2.Index(Fx, Fx.P('src'), Db);
    var P: TT4fPipe:= TT4fPipe.Create(TS2.Exe, ['serve', '--db', Db], Fx.Work, PIPE_BYTES);
    try
      var Pid: Cardinal:= TS4Proc.ChildOf(GetCurrentProcessId, ExtractFileName(TS2.Exe), FIND_MS);
      var NextId: Integer:= 1;
      var Replies: Integer:= 0;
      var Stalled: Boolean:= False;
      var W: TBatchResult:= Batch(P, Pid, NextId, N_WARM, '{}', Replies, Stalled);
      FRec.Add(ID_WARM, W.Replies >= W.Target, Format('replies=%d/%d', [W.Replies, W.Target]));
      var A: TBatchResult:= Batch(P, Pid, NextId, N_CALLS, '{}', Replies, Stalled);
      var B: TBatchResult:= Batch(P, Pid, NextId, N_CALLS, '"x"', Replies, Stalled);
      FRec.Add(ID_ANS, B.Replies >= B.Target, Format('replies=%d/%d', [B.Replies, B.Target]));
      var GrowA: Double:= (A.Private_ - W.Private_) / MB;
      var GrowB: Double:= (B.Private_ - A.Private_) / MB;
      FRec.Add(ID_CTRL, (Pid <> 0) and not Stalled and (GrowA < GROW_LIMIT_MB), Format('+%.1f MB (pid %d)', [GrowA, Pid], TFormatSettings.Invariant));
      FRec.Add(ID_ASSERT, (Pid <> 0) and not Stalled and (GrowB < GROW_LIMIT_MB), Format('+%.1f MB', [GrowB], TFormatSettings.Invariant));
      P.CloseStdIn;
      if not P.WaitExit(EXIT_MS) then
        P.Kill;
    finally
      P.Free;
    end;
  finally
    TS4.SetEnv('DRAGLINT_CONTEXT_DEFAULTS', '');
    Fx.Free;
  end;
end;

procedure TDLT4fs6McpArgsLeakTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLT4fs6McpArgsLeakTest.T1McpArgsLeakCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1McpArgsLeakCheck', [ID_WARM, ID_ANS, ID_CTRL, ID_ASSERT]);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4fs6McpArgsLeakTest);

end.
