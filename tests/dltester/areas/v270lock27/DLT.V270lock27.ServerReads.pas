unit DLT.V270lock27.ServerReads;

/// <summary>2.7 LOCK27: files held by another program in the processes that live long. Every request of the LSP server and of the MCP
/// server has its own retries; a file that was not read is named -- in the answer (MCP), as a window/showMessage once per file
/// and request (LSP) -- and is never a diagnostic.</summary>
/// <remarks>The lock is taken by the test itself. Category v270lock27.</remarks>

interface

uses
  System.JSON,
  DUnitX.TestFramework,
  DLT.T4f.Common;

type
  /// <summary>One indexed unit, one server process per test.</summary>
  [TestFixture]
  [Category('v270lock27')]
  TDLV270ServerReadsTest = class
  strict private
    FDir : string;
    FDb  : string;
    FUnit: string;
    function DocParams: string;
    function StartLsp(const pExtra: array of string): TT4fPipe;
  public
    /// <summary>Writes and indexes the unit.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>40 short locks one after another in one LSP process: every request, the last one too, waits for its file.</summary>
    [Test] procedure Lsp_FortyShortLocks;
    /// <summary>A held file: one message per request, none after the release, and the file is then read.</summary>
    [Test] procedure Lsp_HeldFileIsOneMessage;
    /// <summary>didSave with the file held: a message, no unreadable-files diagnostic; with --full-rules too.</summary>
    [Test] procedure Lsp_HeldFileIsNoDiagnostic;
    /// <summary>didSave with drag-lint-lint.json held: a message names it, nothing is published, the server lives on.</summary>
    [Test] procedure Lsp_HeldSettings;
    /// <summary>lsp --proxy --merge-diagnostics: didSave with the file held gives the client one message and no diagnostic.</summary>
    [Test] procedure Proxy_HeldFileIsAMessage;
    /// <summary>lint over a folder names the held file in its answer; the next call reads it.</summary>
    [Test] procedure Mcp_LintNamesTheFile;
    /// <summary>40 short locks in one MCP process.</summary>
    [Test] procedure Mcp_FortyShortLocks;
    /// <summary>rename_symbol needs the file: isError, the file and the reason, no plan.</summary>
    [Test] procedure Mcp_RenameRefuses;
    /// <summary>drag-lint-lint.json held: saving ends at the read (ESettingsUnreadable), so it never writes a file it has not read.</summary>
    [Test] procedure SaveKeepsAnUnreadableSettingsFile;
    /// <summary>A process without commands (no hook) has its retries back after a pause.</summary>
    [Test] procedure Idle_GivesTheRetriesBack;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.SysUtils,
  DLT.Engine,
  DLT.LspProxy,
  DLT.Paths,
  DLT.WorkDir,
  DRagLint.Core.Encoding,
  DRagLint.Lint.Config,
  DRagLint.Lint.ConfigWriter;

type
  { Holds a file without sharing from its creation until pForMs after Start. }
  THolder = class(TThread)
  strict private
    FLock: TFileStream;
    FForMs: Integer;
    FLockedAt: UInt64;
    FHeldMs: UInt64;
  protected
    procedure Execute; override;
  public
    constructor Create(const pPath: string; pForMs: Integer);
    destructor Destroy; override;
    { How long the file really was held; valid after WaitFor. Longer than asked when the thread was starved. }
    property HeldMs: UInt64 read FHeldMs;
  end;

const
  LOCKS     = 40;    { more than the 30 waits of one request }
  HOLD_MS   = 150;   { one or two waits of 100 ms }
  { A read makes 5 tries with 100 ms between them: a hold that really ended sooner than those 400 ms has to be waited out.
    A hold that lasted longer says nothing about the server. }
  WAITED_MS = 400;
  SPENT_TRIES = 20;  { how often a read that started too late is asked again }
  REPLY_MS  = 60000;
  IDLE_MS   = 10500; { the pause that gives the retries back is 10 s }
  SETTINGS  = 'drag-lint-lint.json';
  NOTICE    = 'unreadable-files';
  SKIPPED   = 'drag-lint: SKIP ';
  FOLDING   = 'textDocument/foldingRange';
  UNIT_TEXT =
    'unit UOne;'#13#10'interface'#13#10'function AddUp(pA, pB: Integer): Integer;'#13#10'implementation'#13#10 +
    'function AddUp(pA, pB: Integer): Integer;'#13#10'var X: Integer;'#13#10'begin'#13#10 +
    '  X := pA;'#13#10'  X := X;'#13#10'  Result := X + pB;'#13#10'end;'#13#10'end.'#13#10;

{ Sends one request and returns its reply; what came before it is collected. }
function Ask(pPipe: TT4fPipe; pId: Integer; const pMethod, pParams: string; out pMessages, pDiagnostics: string): TJSONObject;
begin
  pMessages:= '';
  pDiagnostics:= '';
  pPipe.Send(TT4fRpc.Frame(TT4fRpc.Msg(pId, pMethod, pParams)));
  repeat
    Result:= pPipe.ReadFrame(REPLY_MS);
    Assert.IsNotNull(Result, pMethod + ': no reply; stderr: ' + pPipe.StdErr);
    if Result.GetValue<Integer>('id', -1) = pId then Exit;
    var LMethod: string:= Result.GetValue<string>('method', '');
    if LMethod = 'window/showMessage' then pMessages:= pMessages + Result.GetValue<string>('params.message', '') + #10;
    if LMethod = 'textDocument/publishDiagnostics' then pDiagnostics:= pDiagnostics + Result.ToJSON + #10;
    Result.Free;
  until False;
end;

function TDLV270ServerReadsTest.DocParams: string;
begin
  Result:= '{"textDocument":{"uri":' + TT4fRpc.JStr(TT4fRpc.FileUri(FUnit)) + '}}';
end;

function TDLV270ServerReadsTest.StartLsp(const pExtra: array of string): TT4fPipe;
begin
  var LArgs: TArray<string>:= ['lsp', '--db', FDb];
  for var LA: string in pExtra do LArgs:= LArgs + [LA];
  Result:= TT4fPipe.Create(TDLPaths.EngineExe, LArgs, FDir);
  var LMessages, LDiags: string;
  Ask(Result, 1, 'initialize', '{"processId":null,"rootUri":null,"capabilities":{}}', LMessages, LDiags).Free;
end;

procedure TDLV270ServerReadsTest.SetupFixture;
begin
  FDir:= TDLWorkDir.New('v270lock27srv');
  TDirectory.CreateDirectory(TPath.Combine(FDir, 'src'));
  FUnit:= TPath.Combine(FDir, 'src\UOne.pas');
  TFile.WriteAllText(FUnit, UNIT_TEXT, TEncoding.ASCII);
  FDb:= TPath.Combine(FDir, 'one.sqlite');
  var R: TDLRunResult:= TDLEngine.Run(['index', TPath.Combine(FDir, 'src'), '--db', FDb], FDir);
  Assert.IsTrue(TFile.Exists(FDb), 'index: ' + R.StdErr);
end;

procedure TDLV270ServerReadsTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FDir);
end;

constructor THolder.Create(const pPath: string; pForMs: Integer);
begin
  inherited Create(True);
  FForMs:= pForMs;
  FLock:= TFileStream.Create(pPath, fmOpenRead or fmShareExclusive);
  FLockedAt:= TThread.GetTickCount64;
end;

destructor THolder.Destroy;
begin
  inherited; { waits for Execute }
  FLock.Free;
end;

procedure THolder.Execute;  // dl:ok exception-escapes-thread@9106 -- REVIEWED 2026-12-25 INT27: Sleep and the close of a read-only stream do not raise
begin
  Sleep(FForMs);
  FreeAndNil(FLock);
  FHeldMs:= TThread.GetTickCount64 - FLockedAt;
end;

{ pWork runs while another thread holds pPath without sharing for pForMs; the result is how long it was really held. }
function HoldFor(const pPath: string; pForMs: Integer; const pWork: TProc): UInt64;
begin
  var LHolder: THolder:= THolder.Create(pPath, pForMs);
  try
    LHolder.Start;
    pWork();
    LHolder.WaitFor;
    Result:= LHolder.HeldMs;
  finally
    LHolder.Free;
  end;
end;

{ LOCKS short holds of pPath, each with one call of pWaited (pId counts the calls; False = the server did not wait, pWhy).
  A failed call counts against the server only when the hold was short enough to be waited out; otherwise that lock is made
  again, at most SPENT_TRIES times in all. }
procedure FortyHolds(const pPath: string; const pWaited: TFunc<Integer, string>);
begin
  var LLate: Integer:= 0;
  var LDone: Integer:= 0;
  var LCall: Integer:= 0;
  while LDone < LOCKS do
  begin
    Inc(LCall);
    var LWhy: string:= '';
    var LHeld: UInt64:= HoldFor(pPath, HOLD_MS, procedure begin LWhy:= pWaited(LCall); end);
    if (LWhy <> '') and (LHeld >= WAITED_MS) then
    begin
      Inc(LLate);
      Assert.IsTrue(LLate <= SPENT_TRIES, Format('the lock thread of the test was late %d times, last hold %d ms: no answer', [LLate, LHeld]));
      Continue;
    end;
    Assert.AreEqual('', LWhy, Format('lock %d was not waited for (held %d ms)', [LDone + 1, LHeld]));
    Inc(LDone);
  end;
end;

{ How often pPart occurs in pText. }
function Times(const pPart, pText: string): Integer;
begin
  Result:= Length(pText.Split([pPart])) - 1;
end;

procedure TDLV270ServerReadsTest.Lsp_FortyShortLocks;
begin
  var LPipe: TT4fPipe:= StartLsp([]);
  try
    FortyHolds(FUnit,
      function(pCall: Integer): string
      begin
        var LMessages, LDiags: string;
        var LReply: TJSONObject:= Ask(LPipe, pCall + 1, FOLDING, DocParams, LMessages, LDiags);
        try
          Result:= if LReply.GetValue('error') = nil then '' else LReply.ToJSON;
        finally
          LReply.Free;
        end;
      end);
  finally
    LPipe.Free;
  end;
end;

procedure TDLV270ServerReadsTest.Lsp_HeldFileIsOneMessage;
begin
  var LPipe: TT4fPipe:= StartLsp([]);
  try
    var LMessages, LDiags: string;
    var LLock: TFileStream:= TFileStream.Create(FUnit, fmOpenRead or fmShareExclusive);
    try
      { the message of a request follows its reply: the next reply's collection holds it }
      Ask(LPipe, 2, FOLDING, DocParams, LMessages, LDiags).Free;
      Ask(LPipe, 3, FOLDING, DocParams, LMessages, LDiags).Free;
      Assert.AreEqual(1, Times('UOne.pas', LMessages), 'the first request: ' + LMessages);
    finally
      LLock.Free;
    end;
    var LReply: TJSONObject:= Ask(LPipe, 4, FOLDING, DocParams, LMessages, LDiags);
    try
      Assert.AreEqual(1, Times('UOne.pas', LMessages), 'the second request: ' + LMessages);
      Assert.IsNull(LReply.GetValue('error'), 'released: ' + LReply.ToJSON);
    finally
      LReply.Free;
    end;
    Ask(LPipe, 5, FOLDING, DocParams, LMessages, LDiags).Free;
    Assert.AreEqual('', LMessages, 'released: no message');
  finally
    LPipe.Free;
  end;
end;

procedure TDLV270ServerReadsTest.Lsp_HeldFileIsNoDiagnostic;
begin
  for var LMode: string in TArray<string>.Create('', '--full-rules') do
  begin
    var LPipe: TT4fPipe:= if LMode = '' then StartLsp([]) else StartLsp([LMode]);
    try
      var LMessages, LDiags: string;
      var LLock: TFileStream:= TFileStream.Create(FUnit, fmOpenRead or fmShareExclusive);
      try
        LPipe.Send(TT4fRpc.Frame(TT4fRpc.Msg(0, 'textDocument/didSave', DocParams)));
        Ask(LPipe, 2, 'workspace/symbol', '{"query":"AddUp"}', LMessages, LDiags).Free;
      finally
        LLock.Free;
      end;
      Assert.AreEqual(1, Times(SKIPPED, LMessages), LMode + ' one message: ' + LMessages);
      Assert.Contains(LMessages, 'UOne.pas: cannot read it', LMode);
      Assert.DoesNotContain(LDiags, NOTICE, LMode);
      LPipe.Send(TT4fRpc.Frame(TT4fRpc.Msg(0, 'textDocument/didSave', DocParams)));
      Ask(LPipe, 3, 'workspace/symbol', '{"query":"AddUp"}', LMessages, LDiags).Free;
      Assert.Contains(LDiags, 'self-assignment', LMode + ' control: released, the findings are back: ' + LPipe.StdErr);
      Assert.DoesNotContain(LMessages, SKIPPED, LMode);
    finally
      LPipe.Free;
    end;
  end;
end;

procedure TDLV270ServerReadsTest.Lsp_HeldSettings;
begin
  var LFile: string:= TPath.Combine(FDir, 'src\' + SETTINGS);
  TFile.WriteAllText(LFile, '{"disabled": ["self-assignment"]}', TEncoding.ASCII);
  try
    var LPipe: TT4fPipe:= StartLsp([]);
    try
      var LMessages, LDiags: string;
      var LLock: TFileStream:= TFileStream.Create(LFile, fmOpenRead or fmShareExclusive);
      try
        LPipe.Send(TT4fRpc.Frame(TT4fRpc.Msg(0, 'textDocument/didSave', DocParams)));
        Ask(LPipe, 2, 'workspace/symbol', '{"query":"AddUp"}', LMessages, LDiags).Free;
      finally
        LLock.Free;
      end;
      Assert.AreEqual(1, Times(SKIPPED, LMessages), LMessages);
      Assert.Contains(LMessages, SETTINGS);
      Assert.AreEqual('', LDiags, 'no findings of other settings');
      LPipe.Send(TT4fRpc.Frame(TT4fRpc.Msg(0, 'textDocument/didSave', DocParams)));
      Ask(LPipe, 3, 'workspace/symbol', '{"query":"AddUp"}', LMessages, LDiags).Free;
      Assert.Contains(LDiags, 'publishDiagnostics', 'released: published again');
      Assert.DoesNotContain(LDiags, 'self-assignment', 'with the user''s settings');
    finally
      LPipe.Free;
    end;
  finally
    TFile.Delete(LFile);
  end;
end;

procedure TDLV270ServerReadsTest.Proxy_HeldFileIsAMessage;
const
  WORK_MS = 8000;
begin
  var LStub: string:= TDLProxyWire.StubExe;
  Assert.AreNotEqual('', LStub, 'LspStubServer.exe not built');
  var LSave: TBytes:= TDLProxyWire.Frame('{"jsonrpc":"2.0","method":"textDocument/didSave","params":' + DocParams + '}');
  var LSession: TDLProxySession:= TDLProxySession.Create(TDLPaths.EngineExe, ['lsp', '--proxy', '--merge-diagnostics', '--delphi-lsp', LStub], FDir, []);
  try
    var LLock: TFileStream:= TFileStream.Create(FUnit, fmOpenRead or fmShareExclusive);
    try
      LSession.Write(LSave);
      Sleep(WORK_MS);
    finally
      LLock.Free;
    end;
    var LHeld: string:= TEncoding.UTF8.GetString(LSession.OutBytes);
    Assert.AreEqual(1, Times(SKIPPED, LHeld), LHeld);
    Assert.DoesNotContain(LHeld, NOTICE);
    LSession.Write(LSave);
    Sleep(WORK_MS);
    var LAll: string:= LSession.Finish(DLP_EXIT_MS).OutText;
    Assert.AreEqual(1, Times(SKIPPED, LAll), 'released: no second message');
    Assert.Contains(LAll, 'self-assignment', 'control: released, the findings are published');
  finally
    LSession.Free;
  end;
end;

{ The answer line of one tools/call. }
function CallTool(pPipe: TT4fPipe; const pName, pArgs: string): string;
begin
  pPipe.SendLine('{"jsonrpc":"2.0","id":7,"method":"tools/call","params":{"name":"' + pName + '","arguments":' + pArgs + '}}');
  Assert.IsTrue(pPipe.ReadLine(REPLY_MS, Result), pName + ': no answer; stderr: ' + pPipe.StdErr);
end;

procedure TDLV270ServerReadsTest.Mcp_LintNamesTheFile;
begin
  var LArgs: string:= '{"path":' + TT4fRpc.JStr(TPath.GetDirectoryName(FUnit)) + '}';
  var LPipe: TT4fPipe:= TT4fPipe.Create(TDLPaths.EngineExe, ['serve', '--db', FDb], FDir);
  try
    var LAnswer: string;
    var LLock: TFileStream:= TFileStream.Create(FUnit, fmOpenRead or fmShareExclusive);
    try
      LAnswer:= CallTool(LPipe, 'lint', LArgs);
    finally
      LLock.Free;
    end;
    Assert.Contains(LAnswer, 'cannot read it', LAnswer);
    Assert.Contains(LAnswer, 'UOne.pas', LAnswer);
    LAnswer:= CallTool(LPipe, 'lint', LArgs);
    Assert.DoesNotContain(LAnswer, 'cannot read it', LAnswer);
    Assert.Contains(LAnswer, 'self-assignment', 'control: ' + LAnswer);
  finally
    LPipe.Free;
  end;
end;

procedure TDLV270ServerReadsTest.Mcp_FortyShortLocks;
begin
  var LArgs: string:= '{"path":' + TT4fRpc.JStr(FUnit) + '}';
  var LPipe: TT4fPipe:= TT4fPipe.Create(TDLPaths.EngineExe, ['serve', '--db', FDb], FDir);
  try
    FortyHolds(FUnit,
      function(pCall: Integer): string
      begin
        var LAnswer: string:= CallTool(LPipe, 'lint', LArgs);
        Result:= if LAnswer.Contains('self-assignment') then '' else 'no finding: ' + LAnswer;
      end);
  finally
    LPipe.Free;
  end;
end;

procedure TDLV270ServerReadsTest.Mcp_RenameRefuses;
begin
  var LPipe: TT4fPipe:= TT4fPipe.Create(TDLPaths.EngineExe, ['serve', '--db', FDb], FDir);
  try
    var LAnswer: string;
    var LLock: TFileStream:= TFileStream.Create(FUnit, fmOpenRead or fmShareExclusive);
    try
      LAnswer:= CallTool(LPipe, 'rename_symbol', '{"qname":"UOne.AddUp","to":"AddAll","dry_run":true}');
    finally
      LLock.Free;
    end;
    Assert.Contains(LAnswer, 'UOne.pas', LAnswer);
    Assert.Contains(LAnswer, 'cannot read', LAnswer);
  finally
    LPipe.Free;
  end;
end;

procedure TDLV270ServerReadsTest.SaveKeepsAnUnreadableSettingsFile;
const
  TEXT = '{"profiles": {"mine": {"disabled": ["goto-used"]}}}';
begin
  var LFile: string:= TPath.Combine(FDir, SETTINGS);
  TFile.WriteAllText(LFile, TEXT, TEncoding.ASCII);
  var LLock: TFileStream:= TFileStream.Create(LFile, fmOpenWrite or fmShareDenyRead);
  try
    Assert.WillRaise(procedure begin TLintConfigWriter.SaveToFile(LFile, Default(TLintConfig)); end, ESettingsUnreadable);
    Assert.WillRaise(procedure begin TLintConfigWriter.SaveToProfile(LFile, 'other', Default(TLintConfig)); end, ESettingsUnreadable);
  finally
    LLock.Free;
  end;
  Assert.AreEqual(TEXT, TFile.ReadAllText(LFile, TEncoding.ASCII));
  TLintConfigWriter.SaveToFile(LFile, Default(TLintConfig));
  Assert.Contains(TFile.ReadAllText(LFile, TEncoding.ASCII), 'goto-used', 'control: released, it is saved and the profile stays');
  TFile.Delete(LFile);
end;

procedure TDLV270ServerReadsTest.Idle_GivesTheRetriesBack;
begin
  var LFile: string:= TPath.Combine(FDir, 'idle.txt');
  TFile.WriteAllText(LFile, 'text', TEncoding.ASCII);
  var LRead: string:= '';
  { The hold is shorter than the retries of one read: only a read without a retry fails in it. A read that starts late on a busy
    machine finds the file free and tells nothing, so the control is asked again; no answer depends on how fast this machine is. }
  for var LTry: Integer:= 1 to SPENT_TRIES do
  begin
    var LLock: TFileStream:= TFileStream.Create(LFile, fmOpenRead or fmShareExclusive);
    try
      for var K: Integer:= 1 to LOCKS do { spends every retry of this process }
        Assert.WillRaise(procedure begin TSourceFile.ReadAllText(LFile); end, ESourceUnreadable);
    finally
      LLock.Free;
    end;
    HoldFor(LFile, HOLD_MS,
      procedure
      begin
        try
          LRead:= TSourceFile.ReadAllText(LFile);
        except
          on ESourceUnreadable do LRead:= 'spent';
        end;
      end);
    if LRead = 'spent' then Break;
  end;
  Assert.AreEqual('spent', LRead, 'control: the retries were spent');
  Sleep(IDLE_MS);
  HoldFor(LFile, HOLD_MS, procedure begin LRead:= TSourceFile.ReadAllText(LFile); end);
  Assert.AreEqual('text', LRead);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV270ServerReadsTest);

end.
