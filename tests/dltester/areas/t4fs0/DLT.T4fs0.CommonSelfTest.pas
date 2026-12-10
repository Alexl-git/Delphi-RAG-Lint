unit DLT.T4fs0.CommonSelfTest;

/// <summary>Self-tests of DLT.T4f.Common (DTEST4F slice 0, 1.68/1.69): LSP framing and parsing, JSON-lines parsing, the real-DB guard,
/// the one-at-a-time scratch DB copy, and a scripted lsp / serve session plus a live piped serve / lsp session against the engine under
/// test on a tiny scratch fixture.</summary>
/// <remarks>Every engine call is spawned (DLTESTER_ENGINE_EXE); the fixture lives in a TC4Fx scratch folder deleted with the fixture.
/// Category t4fs0.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>DLT.T4f.Common self-tests.</summary>
  [TestFixture]  // dl:ok high-response@56ef -- REVIEWED 2026-12-06 DTEST4F: one class per OS resource (process + pipes + job); splitting it would scatter one handle lifecycle
  [Category('t4fs0')]
  TDLT4fs0CommonSelfTest = class
  strict private
    FFx: TC4Fx;
  public
    /// <summary>Makes the scratch fixture (one unit, indexed).</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch fixture.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Frame counts UTF-8 bytes, not characters.</summary>
    [Test] procedure FrameCountsUtf8Bytes;
    /// <summary>ParseFramed reads two frames with noise between them and keeps them in order.</summary>
    [Test] procedure ParseFramedTwoFrames;
    /// <summary>ParseLines keeps every JSON-object line and drops the rest.</summary>
    [Test] procedure ParseLinesObjectsOnly;
    /// <summary>The guard refuses _D-RAG and the platform library root and passes a scratch path.</summary>
    [Test] procedure GuardKnowsRealDbs;
    /// <summary>ScratchCopy copies the bytes (and the -wal) and leaves the source unchanged; a missing source gives ''.</summary>
    [Test] procedure ScratchCopyCopies;
    /// <summary>A scripted lsp session answers initialize (capabilities), the scripted request and shutdown.</summary>
    [Test] procedure LspSessionAnswers;
    /// <summary>A scripted serve session answers initialize and tools/list (a tools array).</summary>
    [Test] procedure McpSessionAnswers;
    /// <summary>A live serve pipe: a reply per line sent, exit 0 after stdin EOF.</summary>
    [Test] procedure PipeServeLive;
    /// <summary>A live lsp pipe: the initialize frame is answered with id 1 before stdin closes.</summary>
    [Test] procedure PipeLspLive;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.DateUtils,
  System.JSON,
  DLT.Paths,
  DLT.T4f.Common;

const
  UNIT_A = 'unit uA;'#13#10#13#10'interface'#13#10#13#10'procedure DoA;'#13#10#13#10'implementation'#13#10#13#10 +
    'procedure DoA;'#13#10'begin'#13#10'end;'#13#10#13#10'end.'#13#10;
  MCP_INIT = '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2024-11-05","capabilities":{},' +
    '"clientInfo":{"name":"guard","version":"1"}}}';
  MCP_LIST = '{"jsonrpc":"2.0","id":2,"method":"tools/list","params":{}}';
  E_ACUTE: string = #$00E9;
  WAIT_MS = 30000;
  ID_LIST = 2;
  BYTES_OF_E_ACUTE_JSON = 10;  // the 9-char JSON object holding one e-acute: that char takes 2 UTF-8 bytes

procedure TDLT4fs0CommonSelfTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('t4fs0');
  FFx.Put('src\uA.pas', UNIT_A);
  var R: TC4Res:= FFx.Index(FFx.P('src'), FFx.Db);
  if R.Code <> 0 then raise EInOutError.Create('t4fs0: fixture index failed: ' + R.Out);
end;

procedure TDLT4fs0CommonSelfTest.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

procedure TDLT4fs0CommonSelfTest.FrameCountsUtf8Bytes;
begin
  var F: string:= TT4fRpc.Frame('{"a":"' + E_ACUTE + '"}');
  Assert.StartsWith('Content-Length: ' + IntToStr(BYTES_OF_E_ACUTE_JSON) + #13#10#13#10, F);
end;

procedure TDLT4fs0CommonSelfTest.ParseFramedTwoFrames;
begin
  var R: TT4fRpcResult:= TT4fRpcResult.Create;
  try
    TT4fRpc.ParseFramed('noise ' + TT4fRpc.Frame('{"jsonrpc":"2.0","id":1,"result":{"x":"' + E_ACUTE + '"}}') + 'more' +
      TT4fRpc.Frame('{"jsonrpc":"2.0","id":2,"result":null}'), R);
    Assert.AreEqual<Integer>(2, Length(R.Messages));
    Assert.IsNotNull(R.ResultOf(1));
    Assert.AreEqual<string>(E_ACUTE, TJSONObject(R.ResultOf(1)).GetValue<string>('x'));
    Assert.IsTrue(R.IsNullResult(ID_LIST));
  finally
    R.Free;
  end;
end;

procedure TDLT4fs0CommonSelfTest.ParseLinesObjectsOnly;
begin
  var R: TT4fRpcResult:= TT4fRpcResult.Create;
  try
    TT4fRpc.ParseLines('{"jsonrpc":"2.0","id":1,"result":{}}'#13#10'log line'#13#10'{"jsonrpc":"2.0","method":"n","params":{}}'#10, R);
    Assert.AreEqual<Integer>(2, Length(R.Messages));
    Assert.AreEqual(1, R.ReplyCount);
    Assert.AreEqual<Integer>(1, Length(R.Notifications('n')));
  finally
    R.Free;
  end;
end;

procedure TDLT4fs0CommonSelfTest.GuardKnowsRealDbs;
begin
  Assert.IsTrue(TT4fDb.IsReal('C:\Projects\M2022\_D-RAG\Micronite.sqlite'));  // dl:ok hardcoded-absolute-path@41c7 -- REVIEWED 2026-12-06 DTEST4F: a real index path the guard must recognise or refuse; the path is never opened or written
  Assert.IsTrue(TT4fDb.IsReal('c:\projects\.drag-lint\library-Win64-D13.sqlite'));  // dl:ok hardcoded-absolute-path@55fb -- REVIEWED 2026-12-06 DTEST4F: a real index path the guard must recognise or refuse; the path is never opened or written
  Assert.IsFalse(TT4fDb.IsReal(FFx.Db));
  var Refused: Boolean:= False;
  try
    TT4fDb.Guard('C:\Projects\YADF\_D-RAG\YADF.sqlite');  // dl:ok hardcoded-absolute-path@51d2 -- REVIEWED 2026-12-06 DTEST4F: a real index path the guard must recognise or refuse; the path is never opened or written
  except
    on EArgumentException do Refused:= True;
  end;
  Assert.IsTrue(Refused, 'Guard let a real DB through');
end;

procedure TDLT4fs0CommonSelfTest.ScratchCopyCopies;
begin
  FFx.Put('cp\src.sqlite', 'not really a db');
  FFx.Put('cp\src.sqlite-wal', 'wal');
  TDirectory.CreateDirectory(FFx.P('cp\out'));
  var Before: TDateTime:= TFile.GetLastWriteTime(FFx.P('cp\src.sqlite'));
  var C: string:= TT4fDb.ScratchCopy(FFx.P('cp\src.sqlite'), FFx.P('cp\out'));
  Assert.AreEqual<string>(FFx.P('cp\out\src.sqlite'), C);
  Assert.AreEqual<string>('not really a db', TFile.ReadAllText(C));
  Assert.IsTrue(TFile.Exists(C + '-wal'));
  Assert.IsTrue(SameDateTime(Before, TFile.GetLastWriteTime(FFx.P('cp\src.sqlite'))), 'source mtime changed');
  Assert.AreEqual<string>('', TT4fDb.ScratchCopy(FFx.P('cp\missing.sqlite'), FFx.P('cp\out')));
end;

procedure TDLT4fs0CommonSelfTest.LspSessionAnswers;
begin
  var R: TT4fRpcResult:= TT4fRpc.LspSession(TDLPaths.EngineExe, FFx.P(''), FFx.Db,
    [TT4fLspReq.Req('workspace/symbol', '{"query":"DoA"}')], []);
  try
    Assert.IsFalse(R.Proc.TimedOut, 'timed out');
    Assert.IsTrue(R.ResultOf(T4F_LSP_ID_INIT) is TJSONObject, 'initialize: ' + R.Proc.StdOut);
    Assert.IsNotNull(TJSONObject(R.ResultOf(T4F_LSP_ID_INIT)).GetValue('capabilities'), 'capabilities');
    Assert.IsNotNull(R.Response(T4F_LSP_ID_FIRST), 'workspace/symbol answered');
    Assert.IsNotNull(R.Response(T4F_LSP_ID_SHUTDOWN), 'shutdown answered');
  finally
    R.Free;
  end;
end;

procedure TDLT4fs0CommonSelfTest.McpSessionAnswers;
begin
  var R: TT4fRpcResult:= TT4fRpc.McpSession(TDLPaths.EngineExe, FFx.P(''), FFx.Db, [MCP_INIT, MCP_LIST], []);
  try
    Assert.IsFalse(R.Proc.TimedOut, 'timed out');
    Assert.IsTrue(R.ReplyCount >= 2, 'replies: ' + R.Proc.StdOut);
    var L: TJSONValue:= R.ResultOf(ID_LIST);
    Assert.IsTrue((L is TJSONObject) and (TJSONObject(L).GetValue('tools') is TJSONArray), 'tools array');
  finally
    R.Free;
  end;
end;

procedure TDLT4fs0CommonSelfTest.PipeServeLive;
var
  Line: string;
begin
  var P: TT4fPipe:= TT4fPipe.Create(TDLPaths.EngineExe, ['serve', '--db', FFx.Db], FFx.P(''));
  try
    Assert.IsTrue(P.SendLine(MCP_INIT));
    Assert.IsTrue(P.ReadLine(WAIT_MS, Line), 'no reply line');
    Assert.Contains(Line, '"id":1');
    P.CloseStdIn;
    Assert.IsTrue(P.WaitExit(WAIT_MS), 'serve did not exit after stdin EOF');
    Assert.AreEqual(0, P.ExitCode);
  finally
    P.Free;
  end;
end;

procedure TDLT4fs0CommonSelfTest.PipeLspLive;
begin
  var P: TT4fPipe:= TT4fPipe.Create(TDLPaths.EngineExe, ['lsp', '--db', FFx.Db], FFx.P(''));
  try
    Assert.IsTrue(P.Send(TT4fRpc.Frame(TT4fRpc.Msg(T4F_LSP_ID_INIT, 'initialize',
      '{"processId":null,"rootUri":null,"capabilities":{}}'))));
    var O: TJSONObject:= P.ReadFrame(WAIT_MS);
    try
      Assert.IsNotNull(O, 'no initialize frame');
      Assert.AreEqual(T4F_LSP_ID_INIT, O.GetValue<Integer>('id'));
    finally
      O.Free;
    end;
    P.CloseStdIn;
    Assert.IsTrue(P.WaitExit(WAIT_MS), 'lsp did not exit after stdin EOF');
  finally
    P.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT4fs0CommonSelfTest);

end.
