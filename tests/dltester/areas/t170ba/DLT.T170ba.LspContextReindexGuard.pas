unit DLT.T170ba.LspContextReindexGuard;

/// <summary>Twin of run_lsp_context_reindex_guard.ps1 (LSP-1 CORE, owner ruling 2026-10-28): when the LSP opens a project DB that needs a re-resolve it
/// starts a SEPARATE engine process (`index --project A.dproj --db A.sqlite`) in the background, at most one run per DB, never retried after a failure;
/// while it runs answers continue and "re-index in progress" shows in the hover footer, in draglint/context's notice and once via showMessage; when it
/// exits the notice clears and diagnostics are republished. PC: no marker -> no run, no notice. OK: marker + ok stub -> one run with the right
/// arguments, notice once, footer in progress then gone, context notice cleared, diagnostics republished. FAIL: marker + failing stub -> one run for
/// three hovers, a notice naming "failed" and "exit 3".</summary>
/// <remarks>17 runner checks -> 17 tests, 1:1 (ids = the runner Check names). Three LIVE lsp sessions over a TT4fPipe (frames written with pauses so
/// the background run can finish while the server waits: 8 s between hover 11 and 12, as the runner). No run touches a real DB: the marker is the seam
/// DRAGLINT_LSP_TEST_MARK_INCOMPLETE naming a fixture DB, the child is the seam DRAGLINT_LSP_REINDEX_EXE (a stub .cmd that records its arguments);
/// DRAGLINT_CONTEXT_DEFAULTS names a missing scratch file. All three variables are restored at the end. Category t170ba.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lsp_context_reindex_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t170ba')]
  TDLT170baLspContextReindexGuardTest = class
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
    procedure T1LspContextReindexCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  System.Math,
  Winapi.Windows,
  DLT.T4f.Common,
  DLT.T4fs2.Common,
  DLT.T170ba.Common;

const
  ENV_DEFAULTS = 'DRAGLINT_CONTEXT_DEFAULTS';
  ENV_MARK = 'DRAGLINT_LSP_TEST_MARK_INCOMPLETE';
  ENV_REINDEX = 'DRAGLINT_LSP_REINDEX_EXE';
  HOVER_LINE = 6;
  HOVER_CHAR = 4;
  WAIT_BEFORE_THIRD_HOVER_MS = 8000;
  PAUSE_BEFORE_SHUTDOWN_MS = 500;
  FRAME_WAIT_MS = 30000;
  DRAIN_SLICE_MS = 200;
  EXIT_WAIT_MS = 30000;
  ID_HOVER_1 = 10;
  ID_HOVER_2 = 11;
  ID_HOVER_3 = 12;
  ID_SHUTDOWN = 99;
  INIT_PARAMS = '{"processId":null,"rootUri":null,"capabilities":{}}';
  A_DPROJ = '''
    <Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">
      <PropertyGroup>
        <Config Condition="'$(Config)'==''">Debug</Config>
        <Platform Condition="'$(Platform)'==''">Win64</Platform>
      </PropertyGroup>
    </Project>
    ''';
  A_UNIT = '''
    unit uA;
    interface
    procedure OnlyInA;
    implementation
    procedure OnlyInA;
    begin
      OnlyInA;
    end;
    end.
    ''';
  LIB_UNIT = '''
    unit uLib;
    interface
    procedure LibOnly;
    implementation
    procedure LibOnly;
    begin
    end;
    end.
    ''';
  OK_CMD = '@echo %*>>"%~dp0calls.txt"'#13#10'@ping -n 3 127.0.0.1 >nul'#13#10'@exit /b 0'#13#10;
  FAIL_CMD = '@echo %*>>"%~dp0calls.txt"'#13#10'@echo boom: fixture failure'#13#10'@exit /b 3'#13#10;
  ID_SETUP = 'SETUP: fixture indexes built';
  ID_SAFETY = 'SAFETY: the marked DB is a fixture under the work dir';
  ID_PC_HOVER = 'PC: hover answers';
  ID_PC_RUN = 'PC: no re-index run';
  ID_PC_NOTICE = 'PC: no re-index notice';
  ID_OK_ONE = 'OK: exactly one run';
  ID_OK_ARGS = 'OK: run is index --project A.dproj --db A.sqlite';
  ID_OK_MSG = 'OK: showMessage "re-index in progress" exactly once';
  ID_OK_ANSWERS = 'OK: answers continue while it runs';
  ID_OK_FOOT = 'OK: footer says in progress while it runs';
  ID_OK_CLEAN = 'OK: footer clean after it finished';
  ID_OK_CTX = 'OK: draglint/context notice went from in-progress to ""';
  ID_OK_DIAGS = 'OK: diagnostics republished after the run';
  ID_FAIL_ONE = 'FAIL: exactly one run for three hovers';
  ID_FAIL_MSG = 'FAIL: showMessage names the failure and exit 3';
  ID_FAIL_FOOT = 'FAIL: footer carries the failure';
  ID_FAIL_ANSWERS = 'FAIL: answers continue';

type
  /// <summary>What one live session produced (the runner's Session() hashtable).</summary>
  TSess = record
    /// <summary>The parsed frames (owned; freed by the caller).</summary>
    Frames: TT4fRpcResult;
    /// <summary>Hover texts of the three requests.</summary>
    Hover: array[ID_HOVER_1..ID_HOVER_3] of string;
    /// <summary>The non-empty lines the stub wrote to calls.txt.</summary>
    Calls: TArray<string>;
    /// <summary>The window/showMessage texts.</summary>
    Messages: TArray<string>;
    /// <summary>The draglint/context notifications of the document.</summary>
    Context: TArray<TJSONObject>;
    /// <summary>The publishDiagnostics notifications of the document.</summary>
    Diags: TArray<TJSONObject>;
  end;

function JoinLines(const pLines: TArray<string>; const pSep: string): string;
begin
  Result:= string.Join(pSep, pLines);
end;

function HoverFrame(pId: Integer; const pUri: string): string;
begin
  Result:= TT4fRpc.Frame(TT4fRpc.Msg(pId, 'textDocument/hover', TT4fRpc.PosParams(pUri, HOVER_LINE, HOVER_CHAR)));
end;

/// <summary>Collects the frames the server writes for pMs milliseconds (the runner sleeps here; draining keeps the 4 KB stdout pipe from filling and blocking the server).</summary>
procedure Drain(pPipe: TT4fPipe; pRes: TT4fRpcResult; pMs: Cardinal);
begin
  var Deadline: UInt64:= GetTickCount64 + pMs;
  while GetTickCount64 < Deadline do
  begin
    var F: TJSONObject:= pPipe.ReadFrame(Min(Cardinal(Deadline - GetTickCount64), DRAIN_SLICE_MS));
    if F <> nil then pRes.Add(F);
  end;
end;

/// <summary>One LIVE session: the frames go out with pauses, so the background run can finish while the server waits.</summary>
function RunSession(pFx: TC4Fx; const pDbA, pDbL, pFile, pCalls: string): TSess;
begin
  System.SysUtils.DeleteFile(pCalls);
  var Uri: string:= TBA.Uri(pFile);
  var Pipe: TT4fPipe:= TT4fPipe.Create(TS2.Exe, ['lsp', '--db', TT4fDb.Guard(pDbA), '--db', TT4fDb.Guard(pDbL)], pFx.Work);
  Result.Frames:= TT4fRpcResult.Create;
  try
    Pipe.Send(TT4fRpc.Frame(TT4fRpc.Msg(1, 'initialize', INIT_PARAMS)));
    Pipe.Send(TT4fRpc.Frame(TT4fRpc.Msg(0, 'initialized', '{}')));
    Pipe.Send(TT4fRpc.Frame(TT4fRpc.Msg(0, 'textDocument/didOpen', '{"textDocument":{"uri":' + TT4fRpc.JStr(Uri) +
      ',"languageId":"pascal","version":1,"text":' + TT4fRpc.JStr(TFile.ReadAllText(pFile)) + '}}')));
    Pipe.Send(HoverFrame(ID_HOVER_1, Uri));
    Pipe.Send(HoverFrame(ID_HOVER_2, Uri));
    Drain(Pipe, Result.Frames, WAIT_BEFORE_THIRD_HOVER_MS);
    Pipe.Send(HoverFrame(ID_HOVER_3, Uri));
    Drain(Pipe, Result.Frames, PAUSE_BEFORE_SHUTDOWN_MS);
    Pipe.Send(TT4fRpc.Frame(TT4fRpc.Msg(ID_SHUTDOWN, 'shutdown', '{}')));
    Pipe.Send(TT4fRpc.Frame(TT4fRpc.Msg(0, 'exit', '{}')));
    Pipe.CloseStdIn;
    var F: TJSONObject:= Pipe.ReadFrame(FRAME_WAIT_MS);
    while F <> nil do
    begin
      Result.Frames.Add(F);
      F:= Pipe.ReadFrame(FRAME_WAIT_MS);
    end;
    if not Pipe.WaitExit(EXIT_WAIT_MS) then
    begin
      Pipe.Kill;
      raise EInvalidOpException.Create('lsp did not exit');
    end;
  finally
    Pipe.Free;
  end;
  for var Id: Integer:= ID_HOVER_1 to ID_HOVER_3 do
  begin
    var Answered: Boolean;
    Result.Hover[Id]:= TBA.HoverValue(Result.Frames, Id, Answered);
  end;
  Result.Calls:= nil;
  if TFile.Exists(pCalls) then
    for var L: string in TFile.ReadAllLines(pCalls) do
      if L.Trim <> '' then
        Result.Calls:= Result.Calls + [L];
  Result.Messages:= TBA.Messages(Result.Frames);
  Result.Context:= TBA.Contexts(Result.Frames, Uri);
  Result.Diags:= nil;
  for var N: TJSONObject in Result.Frames.Notifications('textDocument/publishDiagnostics') do
    if TBA.PStr(N, 'uri') = Uri then
      Result.Diags:= Result.Diags + [N];
end;

function ContextNotices(const pCtx: TArray<TJSONObject>): string;
begin
  Result:= '';
  for var C: TJSONObject in pCtx do
    Result:= Result + (if Result = '' then '' else ' | ') + TBA.PStr(C, 'notice');
end;

procedure TDLT170baLspContextReindexGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t170bareidx');
  SetEnvironmentVariable(ENV_DEFAULTS, PChar(Fx.P('no-defaults.json')));
  try
    Fx.Put('A\A.dproj', A_DPROJ);
    Fx.Put('A\uA.pas', A_UNIT);
    Fx.Put('lib\uLib.pas', LIB_UNIT);
    var DbA: string:= Fx.P('A.sqlite');
    var DbL: string:= Fx.P('library-Win64.sqlite');
    TS2.Index(Fx, Fx.P('A'), TT4fDb.Guard(DbA));
    TS2.Index(Fx, Fx.P('lib'), TT4fDb.Guard(DbL));
    FRec.Add(ID_SETUP, TFile.Exists(DbA) and TFile.Exists(DbL));
    FRec.Add(ID_SAFETY, DbA.StartsWith(Fx.Work, True));
    var Calls: string:= Fx.P('stub\calls.txt');
    Fx.Put('stub\ok.cmd', OK_CMD);
    Fx.Put('stub\fail.cmd', FAIL_CMD);
    SetEnvironmentVariable(ENV_REINDEX, PChar(Fx.P('stub\ok.cmd')));
    var UnitA: string:= Fx.P('A\uA.pas');
    try
      SetEnvironmentVariable(ENV_MARK, nil);
      var S: TSess:= RunSession(Fx, DbA, DbL, UnitA, Calls);
      try
        FRec.Add(ID_PC_HOVER, TS2.Rx(S.Hover[ID_HOVER_1], 'OnlyInA'));
        FRec.Add(ID_PC_RUN, Length(S.Calls) = 0, JoinLines(S.Calls, ' | '));
        FRec.Add(ID_PC_NOTICE, TBA.CountMatching(S.Messages, 're-index') = 0, JoinLines(S.Messages, ' | '));
      finally
        S.Frames.Free;
      end;

      SetEnvironmentVariable(ENV_MARK, PChar(DbA));
      S:= RunSession(Fx, DbA, DbL, UnitA, Calls);
      try
        var Det: string:= JoinLines(S.Calls, ' | ');
        FRec.Add(ID_OK_ONE, Length(S.Calls) = 1, Det);
        FRec.Add(ID_OK_ARGS, (Length(S.Calls) >= 1) and TS2.Rx(S.Calls[0], '^index --project "[^"]+\\A\\A\.dproj" --db "[^"]+\\A\.sqlite"$'), Det);
        FRec.Add(ID_OK_MSG, TBA.CountMatching(S.Messages, 're-index in progress') = 1, JoinLines(S.Messages, ' | '));
        FRec.Add(ID_OK_ANSWERS, TS2.Rx(S.Hover[ID_HOVER_1], 'OnlyInA'));
        FRec.Add(ID_OK_FOOT, TS2.Rx(S.Hover[ID_HOVER_1], 're-index in progress'));
        FRec.Add(ID_OK_CLEAN, TS2.Rx(S.Hover[ID_HOVER_3], 'OnlyInA') and not TS2.Rx(S.Hover[ID_HOVER_3], 're-index'));
        FRec.Add(ID_OK_CTX, (Length(S.Context) >= 2) and TS2.Rx(TBA.PStr(S.Context[0], 'notice'), 're-index in progress') and
          (TBA.PStr(S.Context[High(S.Context)], 'notice') = ''), ContextNotices(S.Context));
        FRec.Add(ID_OK_DIAGS, Length(S.Diags) >= 2, 'publishes=' + IntToStr(Length(S.Diags)));
      finally
        S.Frames.Free;
      end;

      SetEnvironmentVariable(ENV_REINDEX, PChar(Fx.P('stub\fail.cmd')));
      S:= RunSession(Fx, DbA, DbL, UnitA, Calls);
      try
        FRec.Add(ID_FAIL_ONE, Length(S.Calls) = 1, JoinLines(S.Calls, ' | '));
        FRec.Add(ID_FAIL_MSG, TBA.CountMatching(S.Messages, 're-index of A\.sqlite failed \(exit 3') = 1, JoinLines(S.Messages, ' | '));
        FRec.Add(ID_FAIL_FOOT, TS2.Rx(S.Hover[ID_HOVER_3], 'failed'));
        FRec.Add(ID_FAIL_ANSWERS, TS2.Rx(S.Hover[ID_HOVER_3], 'OnlyInA'));
      finally
        S.Frames.Free;
      end;
    finally
      SetEnvironmentVariable(ENV_MARK, nil);
      SetEnvironmentVariable(ENV_REINDEX, nil);
    end;
  finally
    SetEnvironmentVariable(ENV_DEFAULTS, nil);
    Fx.Free;
  end;
end;

procedure TDLT170baLspContextReindexGuardTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLT170baLspContextReindexGuardTest.T1LspContextReindexCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1LspContextReindexCheck', [ID_SETUP, ID_SAFETY, ID_PC_HOVER, ID_PC_RUN, ID_PC_NOTICE, ID_OK_ONE, ID_OK_ARGS, ID_OK_MSG,
    ID_OK_ANSWERS, ID_OK_FOOT, ID_OK_CLEAN, ID_OK_CTX, ID_OK_DIAGS, ID_FAIL_ONE, ID_FAIL_MSG, ID_FAIL_FOOT, ID_FAIL_ANSWERS]);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT170baLspContextReindexGuardTest);

end.
