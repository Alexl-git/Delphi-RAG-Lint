unit DLT.T4fs4.LspProxyNoticesGuard;

/// <summary>Twin of run_lsp_proxy_notices_guard.ps1: `lsp --proxy --merge-completion` forwards the embedded index server's
/// draglint/context notifications (with `notice`) and window/showMessage to the client, and auto re-indexes a project DB marked
/// needs-re-resolve at most once per DB, never retried. PC: no marker -> a context frame with an empty notice, no run. OK: marker + ok stub
/// -> one run (`index --project A.dproj --db A.sqlite`), notice "re-index in progress" then "", showMessage once. FAIL: marker + failing stub
/// -> one run for two opens, the notice names the failure and exit 3.</summary>
/// <remarks>13 tests, 1:1 with the runner's Check lines (names kept). The marker is the TEST seam DRAGLINT_LSP_TEST_MARK_INCOMPLETE naming a
/// FIXTURE db in the scratch folder; the re-index child is the seam DRAGLINT_LSP_REINDEX_EXE (a scratch .cmd that records its arguments),
/// so no real DB is touched. Three live proxied sessions through DLT.LspProxy (piped, drained, job-scoped, each waits for its last notice, as the
/// runner). The stub DelphiLSP is built once per tester run by DLT.LspProxy. Category t4fs4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lsp_proxy_notices_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs4')]
  TDLT4fs4LspProxyNoticesGuardTest = class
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
    procedure T1LspProxyNoticesGuardCheck(const pId: string);
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Classes,
  System.RegularExpressions,
  DLT.LspProxy,
  DLT.Paths;

const
  ID_SETUP_STUB = 'SETUP: LspStubServer.exe built';
  ID_SETUP_IDX = 'SETUP: fixture indexes built';
  ID_SAFETY = 'SAFETY: the marked DB is a fixture under the work dir';
  ID_PC1 = 'PC: a proxied client receives draglint/context for the opened file';
  ID_PC2 = 'PC: its notice is empty';
  ID_PC3 = 'PC: no re-index run';
  ID_OK1 = 'OK: exactly one run although the file was opened twice';
  ID_OK2 = 'OK: run is index --project A.dproj --db A.sqlite';
  ID_OK3 = 'OK: client sees notice "re-index in progress" first';
  ID_OK4 = 'OK: client sees the notice cleared when the run finished';
  ID_OK5 = 'OK: showMessage "re-index in progress" exactly once';
  ID_FAIL1 = 'FAIL: exactly one run for two opens';
  ID_FAIL2 = 'FAIL: context notice names the failure and exit 3';
  SESSION_WAIT_MS = 180000;
  LOOK_MS = 250;
  AFTER_MS = 4000;
  EXIT_WAIT_MS = 30000;
  INDEX_TIMEOUT_MS = 120000;
  NOTICE_PROGRESS = 're-index in progress';
  NOTICE_FAILED = 're-index of A\.sqlite failed \(exit 3';
  CALL_RX = '^index --project "[^"]+\\A\\A\.dproj" --db "[^"]+\\A\.sqlite"$';
  DPROJ_TEXT = '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#13#10'  <PropertyGroup>'#13#10 +
    '    <Config Condition="''$(Config)''==''''">Debug</Config>'#13#10'    <Platform Condition="''$(Platform)''==''''">Win64</Platform>'#13#10 +
    '  </PropertyGroup>'#13#10'</Project>';
  UA_TEXT = 'unit uA;'#13#10'interface'#13#10'procedure OnlyInA;'#13#10'implementation'#13#10'procedure OnlyInA;'#13#10'begin'#13#10'  OnlyInA;'#13#10'end;'#13#10'end.';
  ULIB_TEXT = 'unit uLib;'#13#10'interface'#13#10'procedure LibOnly;'#13#10'implementation'#13#10'procedure LibOnly;'#13#10'begin'#13#10'end;'#13#10'end.';
  OK_CMD = '@echo %*>>"%~dp0calls.txt"'#13#10'@ping -n 3 127.0.0.1 >nul'#13#10'@exit /b 0';
  FAIL_CMD = '@echo %*>>"%~dp0calls.txt"'#13#10'@echo boom: fixture failure'#13#10'@exit /b 3';

type
  { What one proxied session produced (the runner's Session hashtable). }
  TNoticeSession = record
    Err: string;
    Calls: TArray<string>;
    Messages: TArray<string>;
    Notices: TArray<string>;
  end;

  { The scratch fixture and the engine / stub / seams every session needs. }
  TNoticeCtx = class
  strict private
    FWork: string;
    FExe: string;
    FStub: string;
    FDbA: string;
    FDbL: string;
    FReindexExe: string;
    FMark: string;
    FUri: string;
    FText: string;
    FCalls: string;
    FFx: TC4Fx;
    procedure Write(const pName, pText: string);
  public
    /// <summary>Makes the scratch fixture (project A, library, the two .cmd re-index stubs).</summary>
    constructor Create;
    /// <summary>Drops the scratch folder.</summary>
    destructor Destroy; override;
    /// <summary>Indexes both fixture folders; True when both DBs exist.</summary>
    /// <returns>The verdict.</returns>
    function BuildIndexes: Boolean;
    procedure ReadFrames(const pOut: TBytes; var pSession: TNoticeSession);
    /// <summary>One live proxied session: pOpens didOpen frames, the wait for the notices, AFTER_MS more for what must not come, then EOF.</summary>
    /// <param name="pOpens">How many didOpen frames to send.</param>
    /// <param name="pDone">Whether these notices are all that is waited for.</param>
    /// <returns>What the client saw.</returns>
    function Session(pOpens: Integer; const pDone: TFunc<TArray<string>, Boolean>): TNoticeSession;
    property Stub: string read FStub;
    property DbA: string read FDbA;
    property DbL: string read FDbL;
    property Work: string read FWork;
    property ReindexExe: string read FReindexExe write FReindexExe;
    property Mark: string read FMark write FMark;
  end;

constructor TNoticeCtx.Create;
begin
  inherited Create;
  FFx:= TC4Fx.Create('t4fs4proxynotices');
  FWork:= FFx.Work;
  FExe:= TDLPaths.EngineExe;
  FStub:= TDLProxyWire.StubExe;
  Write('A\A.dproj', DPROJ_TEXT);
  Write('A\uA.pas', UA_TEXT);
  Write('lib\uLib.pas', ULIB_TEXT);
  Write('cmd\ok.cmd', OK_CMD);
  Write('cmd\fail.cmd', FAIL_CMD);
  FDbA:= TPath.Combine(FWork, 'A.sqlite');
  FDbL:= TPath.Combine(FWork, 'library-Win64.sqlite');
  FCalls:= TPath.Combine(FWork, 'cmd\calls.txt');
  FReindexExe:= TPath.Combine(FWork, 'cmd\ok.cmd');
  var PasFile: string:= TPath.Combine(FWork, 'A\uA.pas');
  FUri:= TDLProxyWire.Uri(PasFile);
  FText:= TFile.ReadAllText(PasFile);
end;

destructor TNoticeCtx.Destroy;
begin
  FFx.Free;
  inherited;
end;

procedure TNoticeCtx.Write(const pName, pText: string);
begin
  var F: string:= TPath.Combine(FWork, pName);
  TDirectory.CreateDirectory(TPath.GetDirectoryName(F));
  TFile.WriteAllText(F, pText + #13#10, TEncoding.ASCII);
end;

function TNoticeCtx.BuildIndexes: Boolean;
begin
  var Env: TArray<string>:= ['DRAGLINT_CONTEXT_DEFAULTS=' + TPath.Combine(FWork, 'no-defaults.json')];
  for var Pair: TArray<string> in [[TPath.Combine(FWork, 'A'), FDbA], [TPath.Combine(FWork, 'lib'), FDbL]] do
  begin
    var S: TDLProxySession:= TDLProxySession.Create(FExe, ['index', Pair[0], '--db', Pair[1]], FWork, Env);
    try
      S.Finish(INDEX_TIMEOUT_MS);
    finally
      S.Free;
    end;
  end;
  Result:= TFile.Exists(FDbA) and TFile.Exists(FDbL);
end;

{ What the client has got so far. }
procedure TNoticeCtx.ReadFrames(const pOut: TBytes; var pSession: TNoticeSession);
begin
  pSession.Messages:= nil;
  pSession.Notices:= nil;
  for var F: TDLProxyFrame in TDLProxyWire.Split(pOut) do
  begin
    var V: TJSONValue:= TJSONObject.ParseJSONValue(F.Body);
    try
      if V is not TJSONObject then
        Continue;
      var Method: string:= TJSONObject(V).GetValue<string>('method', '');
      if Method = 'window/showMessage' then
        pSession.Messages:= pSession.Messages + [TJSONObject(V).GetValue<string>('params.message', '')]
      else if (Method = 'draglint/context') and (TJSONObject(V).GetValue<string>('params.uri', '') = FUri) then
        pSession.Notices:= pSession.Notices + [TJSONObject(V).GetValue<string>('params.notice', '')];
    finally
      V.Free;
    end;
  end;
end;

function TNoticeCtx.Session(pOpens: Integer; const pDone: TFunc<TArray<string>, Boolean>): TNoticeSession;
begin
  Result:= Default(TNoticeSession);  // the caller may pass its own variable as Result: never inherit the last session's lists
  if not DeleteFile(FCalls) and (GetLastError <> ERROR_FILE_NOT_FOUND) then
    RaiseLastOSError;  // a missing calls file is the normal first-session case
  var Env: TArray<string>:= ['DRAGLINT_CONTEXT_DEFAULTS=' + TPath.Combine(FWork, 'no-defaults.json'), 'DRAGLINT_LSP_REINDEX_EXE=' + FReindexExe];
  if FMark <> '' then
    Env:= Env + ['DRAGLINT_LSP_TEST_MARK_INCOMPLETE=' + FMark];
  var S: TDLProxySession:= TDLProxySession.Create(FExe, ['lsp', '--proxy', '--merge-completion', '--db', FDbA, '--db', FDbL, '--delphi-lsp', FStub], FWork, Env);
  try
    for var N: Integer:= 1 to pOpens do
      S.Write(TDLProxyWire.Frame('{"jsonrpc":"2.0","method":"textDocument/didOpen","params":{"textDocument":{"uri":' + TDLProxyWire.JStr(FUri) +
        ',"languageId":"pascal","version":' + IntToStr(N) + ',"text":' + TDLProxyWire.JStr(FText) + '}}}'));
    { a fixed 8 s was over before the stub run ended on a full machine }
    var Until_: UInt64:= GetTickCount64 + SESSION_WAIT_MS;
    repeat
      Sleep(LOOK_MS);
      ReadFrames(S.OutBytes, Result);
    until pDone(Result.Notices) or (GetTickCount64 > Until_);
    Sleep(AFTER_MS);
    var Run: TDLProxyRun:= S.Finish(EXIT_WAIT_MS);
    Result.Err:= Run.ErrText;
    ReadFrames(Run.Out, Result);
  finally
    S.Free;
  end;
  if TFile.Exists(FCalls) then
    for var L: string in TFile.ReadAllLines(FCalls) do
      if L.Trim <> '' then
        Result.Calls:= Result.Calls + [L];
end;

function Joined(const pItems: TArray<string>): string;
begin
  Result:= string.Join(' | ', pItems);
end;

function Matching(const pItems: TArray<string>; const pRx: string): Integer;
begin
  Result:= 0;
  for var S: string in pItems do
    if TRegEx.IsMatch(S, pRx, [roIgnoreCase]) then
      Inc(Result);
end;

function NoticeAt(const pItems: TArray<string>; pIndex: Integer): string;
begin
  Result:= if (pIndex >= 0) and (pIndex < Length(pItems)) then pItems[pIndex] else '<none>';
end;

procedure TDLT4fs4LspProxyNoticesGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var C: TNoticeCtx:= TNoticeCtx.Create;
  try
    FRec.Add(ID_SETUP_STUB, C.Stub <> '', C.Stub);
    FRec.Add(ID_SETUP_IDX, C.BuildIndexes);
    FRec.Add(ID_SAFETY, C.DbA.StartsWith(C.Work, True));
    // PC: no marker -> context forwarded, no run
    var S: TNoticeSession:= C.Session(1,
      function(pNotices: TArray<string>): Boolean
      begin
        Result:= (Length(pNotices) >= 1) and (NoticeAt(pNotices, High(pNotices)) = '');
      end);
    FRec.Add(ID_PC1, Length(S.Notices) >= 1, 'frames=' + IntToStr(Length(S.Notices)));
    FRec.Add(ID_PC2, (Length(S.Notices) >= 1) and (NoticeAt(S.Notices, High(S.Notices)) = ''));
    FRec.Add(ID_PC3, Length(S.Calls) = 0, Joined(S.Calls));
    // OK: marked DB -> one background run, notice, then cleared
    C.Mark:= C.DbA;
    S:= C.Session(2,
      function(pNotices: TArray<string>): Boolean
      begin
        Result:= (Length(pNotices) >= 2) and (NoticeAt(pNotices, High(pNotices)) = '');
      end);
    FRec.Add(ID_OK1, Length(S.Calls) = 1, Joined(S.Calls));
    FRec.Add(ID_OK2, (Length(S.Calls) >= 1) and TRegEx.IsMatch(S.Calls[0], CALL_RX, [roIgnoreCase]), Joined(S.Calls));
    FRec.Add(ID_OK3, (Length(S.Notices) >= 1) and TRegEx.IsMatch(S.Notices[0], NOTICE_PROGRESS, [roIgnoreCase]), Joined(S.Notices));
    FRec.Add(ID_OK4, (Length(S.Notices) >= 2) and (NoticeAt(S.Notices, High(S.Notices)) = ''), Joined(S.Notices));
    FRec.Add(ID_OK5, Matching(S.Messages, NOTICE_PROGRESS) = 1, Joined(S.Messages));
    // FAIL: failing run -> notice with reason, never retried
    C.ReindexExe:= TPath.Combine(C.Work, 'cmd\fail.cmd');
    S:= C.Session(2,
      function(pNotices: TArray<string>): Boolean
      begin
        Result:= TRegEx.IsMatch(NoticeAt(pNotices, High(pNotices)), NOTICE_FAILED, [roIgnoreCase]);
      end);
    FRec.Add(ID_FAIL1, Length(S.Calls) = 1, Joined(S.Calls));
    FRec.Add(ID_FAIL2, (Length(S.Notices) >= 1) and TRegEx.IsMatch(NoticeAt(S.Notices, High(S.Notices)), NOTICE_FAILED, [roIgnoreCase]), Joined(S.Notices));
  finally
    C.Free;
  end;
end;

procedure TDLT4fs4LspProxyNoticesGuardTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLT4fs4LspProxyNoticesGuardTest.T1LspProxyNoticesGuardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1LspProxyNoticesGuardCheck', [ID_SETUP_STUB, ID_SETUP_IDX, ID_SAFETY, ID_PC1, ID_PC2, ID_PC3, ID_OK1, ID_OK2, ID_OK3, ID_OK4,
    ID_OK5, ID_FAIL1, ID_FAIL2]);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4fs4LspProxyNoticesGuardTest);

end.
