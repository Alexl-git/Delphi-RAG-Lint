unit DLT.T4fs6.McpClosedPipeGuard;

/// <summary>Twin of run_mcp_closed_pipe_guard.ps1 (INBOX-139 #5, second half): when the MCP client goes away, `serve` must not die raising out of
/// Run from its own error handler (SendRaw / Flush on a closed stdout). It answers into the void, sees stdin end and exits on its own. A: control,
/// stdout read: initialize and tools/list answered (2 replies). B: stdout CLOSED by the client before any reply, then requests and stdin EOF: the
/// server exits by itself within 30 s, with exit 0 (not 3, the closed-pipe FATAL) and no FATAL on stderr.</summary>
/// <remarks>4 tests, 1:1 with the runner's Check lines. Live stdio over TT4fPipe against the private engine on a scratch fixture DB; per-read
/// timeouts, the child is killed in a finally. Category t4fs6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_mcp_closed_pipe_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs6')]
  TDLT4fs6McpClosedPipeGuardTest = class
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
    procedure T1McpClosedPipeGuardCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T4f.Common,
  DLT.T4fs2.Common,
  DLT.T4fs4.Common,
  DLT.T4fs6.Common;

const
  ID_A = 'A control: initialize + tools/list answered with stdout open';
  ID_B1 = 'B: the server exits on its own within 30 s';
  ID_B2 = 'B: exit code 0, not the closed-pipe FATAL 3';
  ID_B3 = 'B: no FATAL on stderr';
  WAIT_MS = 30000;
  MIN_REPLIES = 2;
  REQS: array[0..3] of string = (
    '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2024-11-05","capabilities":{},"clientInfo":{"name":"guard","version":"1"}}}',
    '{"jsonrpc":"2.0","id":2,"method":"tools/list","params":{}}',
    '{"jsonrpc":"2.0","id":3,"method":"tools/call","params":{"name":"find_symbol","arguments":{"name":"DoA"}}}',
    '{"jsonrpc":"2.0","id":4,"method":"tools/call","params":{"name":"no_such_tool","arguments":{}}}');
  SRC_A = 'unit uA;'#10#10'interface'#10#10'procedure DoA;'#10#10'implementation'#10#10'procedure DoA;'#10'begin'#10'end;'#10#10'end.'#10;

procedure TDLT4fs6McpClosedPipeGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs6cp');
  TS4.SetEnv('DRAGLINT_CONTEXT_DEFAULTS', Fx.P('no-defaults.json'));
  try
    Fx.Put('src\uA.pas', SRC_A);
    var Db: string:= TT4fDb.Guard(Fx.P('a.sqlite'));
    TS2.Index(Fx, Fx.P('src'), Db);
    var P: TT4fPipe:= TT4fPipe.Create(TS2.Exe, ['serve', '--db', Db], Fx.Work);
    try
      P.SendLine(REQS[0]);
      P.SendLine(REQS[1]);
      P.CloseStdIn;
      var Out: string:= P.ReadToEnd(WAIT_MS);
      P.WaitExit(WAIT_MS);
      var Replies: Integer:= TS6.Count(Out, '"jsonrpc"');
      FRec.Add(ID_A, Replies >= MIN_REPLIES, 'replies=' + IntToStr(Replies));
    finally
      P.Kill;
      P.Free;
    end;
    var B: TT4fPipe:= TT4fPipe.Create(TS2.Exe, ['serve', '--db', Db], Fx.Work);
    try
      B.CloseStdOut;  // the client is gone: every reply now hits a closed pipe
      for var R: string in REQS do
        B.SendLine(R);
      B.CloseStdIn;
      var Exited: Boolean:= B.WaitExit(WAIT_MS);
      FRec.Add(ID_B1, Exited);
      FRec.Add(ID_B2, Exited and (B.ExitCode = 0), 'exit=' + (if Exited then IntToStr(B.ExitCode) else 'killed'));
      FRec.Add(ID_B3, not B.StdErr.Contains('FATAL'), B.StdErr);
    finally
      B.Kill;
      B.Free;
    end;
  finally
    TS4.SetEnv('DRAGLINT_CONTEXT_DEFAULTS', '');
    Fx.Free;
  end;
end;

procedure TDLT4fs6McpClosedPipeGuardTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLT4fs6McpClosedPipeGuardTest.T1McpClosedPipeGuardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1McpClosedPipeGuardCheck', [ID_A, ID_B1, ID_B2, ID_B3]);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4fs6McpClosedPipeGuardTest);

end.
