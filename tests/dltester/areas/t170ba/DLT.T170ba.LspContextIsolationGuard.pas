unit DLT.T170ba.LspContextIsolationGuard;

/// <summary>Twin of run_lsp_context_isolation_guard.ps1 (LSP-1 CORE, owner ruling 2026-10-28): every lsp answer comes from the ACTIVE context's DB set
/// (its project DB + its platform's library DB) and nothing else. ISO: a file of project A never answers from project B's DB; the footer names
/// the context; draglint/context carries {project, platform, config, source dproj, notice ""}. UNK: a file no project lists answers from the library
/// only, with one "no project is known" notice and the footer "context: none -- Win64 [default]". UNO: a project with no index gets an ephemeral
/// index, its with-statement finding is labelled "drag-lint (unowned)". LNX: a Linux64 .dlcontext.json context has no Linux64 library -> refused with a
/// notice. CLI: draglint.setContext, initializationOptions.project, the IDE settingsFile and didChangeConfiguration(dragLint) each name the context
/// (source client); executeCommandProvider advertises draglint.setContext.</summary>
/// <remarks>26 runner checks -> 26 tests, 1:1 (ids = the runner Check names; the runner prints "PC: LibOnly (library) answers" twice, the second
/// one carries the suffix " (2)" here so every check keeps its own test). Eight scripted `lsp --db A --db B --db library-Win64` sessions (stdin
/// from a file, spawned), over three fixture indexes of one TC4Fx scratch folder; DRAGLINT_CONTEXT_DEFAULTS names a missing scratch file during the
/// sessions and is cleared afterwards. No real DB is read. Category t170ba.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lsp_context_isolation_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t170ba')]
  TDLT170baLspContextIsolationGuardTest = class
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
    procedure T1LspContextIsolationCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  Winapi.Windows,
  DLT.T4f.Common,
  DLT.T4fs2.Common,
  DLT.T170ba.Common;

const
  ENV_DEFAULTS = 'DRAGLINT_CONTEXT_DEFAULTS';
  ID_FIRST_NEEDLE = 10;
  ID_SET_CONTEXT = 5;
  ID_SHUTDOWN = 99;
  DPROJ_HEAD = '''
    <Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">
      <PropertyGroup>
    ''';
  DPROJ_TAIL = '''
        <Config Condition="'$(Config)'==''">Debug</Config>
        <Platform Condition="'$(Platform)'==''">Win64</Platform>
      </PropertyGroup>
    </Project>
    ''';
  UNIT_A = '''
    unit uA;
    interface
    procedure OnlyInA;
    implementation
    procedure OnlyInA;
    begin
      OnlyInB;
      LibOnly;
    end;
    end.
    ''';
  UNIT_B = '''
    unit uB;
    interface
    procedure OnlyInB;
    implementation
    procedure OnlyInB;
    begin
    end;
    end.
    ''';
  UNIT_LIB = '''
    unit uLib;
    interface
    procedure LibOnly;
    implementation
    procedure LibOnly;
    begin
    end;
    end.
    ''';
  UNIT_LOOSE = '''
    unit uLoose;
    interface
    procedure UseLoose;
    implementation
    procedure UseLoose;
    begin
      OnlyInA;
      LibOnly;
    end;
    end.
    ''';
  UNIT_C = '''
    unit uC;
    interface
    procedure UseC(X: TObject);
    implementation
    procedure UseC(X: TObject);
    begin
      with X do
        Free;
      OnlyInA;
      LibOnly;
    end;
    end.
    ''';
  UNIT_L = '''
    unit uL;
    interface
    procedure OwnL;
    implementation
    procedure OwnL;
    begin
      LibOnly;
      OwnL;
    end;
    end.
    ''';
  DPR_L = '''
    program L;
    uses uL;
    begin
    end.
    ''';
  ID_SETUP = 'SETUP: three fixture indexes built';
  ID_PC_OWN = 'PC: OnlyInA (own project) answers';
  ID_PC_LIB_WIN64 = 'PC: LibOnly (Win64 library) answers';
  ID_ISO_B = 'ISO: OnlyInB (project B) does NOT answer';
  ID_ISO_FOOT = 'ISO: hover footer names A.dproj -- Win64';
  ID_ISO_CTX = 'ISO: draglint/context {project A.dproj, Win64, Debug, source dproj, notice ""}';
  ID_ISO_NONOTICE = 'ISO: no notice for a fully known context';
  ID_PC_LIB_UNK = 'PC: LibOnly (library) answers';
  ID_UNK_A = 'UNK: OnlyInA (project A) does NOT answer';
  ID_UNK_MSG = 'UNK: showMessage names the unknown project, once';
  ID_UNK_FOOT = 'UNK: footer "context: none -- Win64 [default]"';
  ID_PC_LIB_UNO = 'PC: LibOnly (library) answers (2)';
  ID_UNO_A = 'UNO: OnlyInA (project A) does NOT answer';
  ID_UNO_SRC = 'UNO: with-statement finding labelled "drag-lint (unowned)"';
  ID_PC_OWNL = 'PC: OwnL (its own unit) answers';
  ID_LNX_LIB = 'LNX: LibOnly (Win64 library) does NOT answer';
  ID_LNX_MSG = 'LNX: showMessage refuses the Linux64 library';
  ID_LNX_FOOT = 'LNX: footer "context: L.dpr -- Linux64"';
  ID_LNX_CTX = 'LNX: draglint/context source dlcontext, notice set';
  ID_CLI_SET = 'CLI: setContext answers without error';
  ID_CLI_CTX = 'CLI: draglint/context after setContext = B.dproj / Win64 / Release / client';
  ID_CLI_FOOT = 'CLI: footer follows setContext';
  ID_CLI_INIT = 'CLI: initializationOptions.project = a .dlcontext.json -> its project + platform';
  ID_CLI_SETTINGS = 'CLI: the IDE''s settingsFile (.delphilsp.json) names A.dproj, client';
  ID_CLI_CFG = 'CLI: didChangeConfiguration section dragLint -> A.dproj, client';
  ID_CLI_CAP = 'CLI: executeCommandProvider advertises draglint.setContext';

type
  /// <summary>What one scripted session produced (the runner's Session() hashtable).</summary>
  TSess = record
    /// <summary>The parsed frames (owned; freed by the caller).</summary>
    Frames: TT4fRpcResult;
    /// <summary>Hover text per needle; a needle is absent when its request got no reply or a null result.</summary>
    Hover: TDictionary<string, string>;
    /// <summary>The window/showMessage texts.</summary>
    Messages: TArray<string>;
    /// <summary>Every draglint/context notification.</summary>
    Context: TArray<TJSONObject>;
    /// <summary>Every publishDiagnostics notification.</summary>
    Diags: TArray<TJSONObject>;
  end;

  /// <summary>The scratch world of the run: work dir and the three fixture DBs.</summary>
  TWorld = record
    /// <summary>The scratch folder.</summary>
    Fx: TC4Fx;
    /// <summary>Project A's DB.</summary>
    DbA: string;
    /// <summary>Project B's DB.</summary>
    DbB: string;
    /// <summary>The Win64 library DB.</summary>
    DbL: string;
  end;

function Dproj(const pMain: string): string;
begin
  Result:= DPROJ_HEAD + #13#10 + '    <MainSource>' + pMain + '</MainSource>'#13#10 + DPROJ_TAIL;
end;

procedure FreeSess(var pS: TSess);
begin
  FreeAndNil(pS.Frames);
  FreeAndNil(pS.Hover);
end;

function EndsCI(const pText, pTail: string): Boolean;
begin
  Result:= pText.EndsWith(pTail, True);
end;

function Answered(const pS: TSess; const pNeedle: string): Boolean;
begin
  Result:= pS.Hover.ContainsKey(pNeedle);
end;

function HoverOf(const pS: TSess; const pNeedle: string): string;
begin
  if not pS.Hover.TryGetValue(pNeedle, Result) then Result:= '';
end;

function GotText(const pS: TSess; const pNeedle: string): string;
begin
  Result:= 'got=[' + HoverOf(pS, pNeedle) + ']';
end;

function Joined(const pItems: TArray<string>): string;
begin
  Result:= string.Join(' | ', pItems);
end;

function LastCtx(const pS: TSess): TJSONObject;
begin
  Result:= nil;
  if Length(pS.Context) > 0 then
    Result:= pS.Context[High(pS.Context)];
end;

function CtxOf(pMsg: TJSONObject; const pName: string): string;
begin
  Result:= '';
  if pMsg <> nil then Result:= TBA.PStr(pMsg, pName);
end;

/// <summary>One session: open pFile, optional extra frames, one hover per needle (ids 10..), shutdown, exit.</summary>
function RunSession(const pW: TWorld; const pFile: string; const pNeedles: array of string; const pInitOptions: string;
  const pExtra: array of string): TSess;
begin
  var Uri: string:= TBA.Uri(pFile);
  var Init: string:= '{"processId":null,"rootUri":null,"capabilities":{}';
  if pInitOptions <> '' then
    Init:= Init + ',"initializationOptions":' + pInitOptions;
  Init:= Init + '}';
  var SB: TStringBuilder:= TStringBuilder.Create;
  try
    SB.Append(TT4fRpc.Frame(TT4fRpc.Msg(1, 'initialize', Init))).Append(TT4fRpc.Frame(TT4fRpc.Msg(0, 'initialized', '{}')));
    SB.Append(TT4fRpc.Frame(TT4fRpc.Msg(0, 'textDocument/didOpen', '{"textDocument":{"uri":' + TT4fRpc.JStr(Uri) + ',"languageId":"pascal","version":1,"text":' +
      TT4fRpc.JStr(TFile.ReadAllText(pFile)) + '}}')));
    for var X: string in pExtra do
      SB.Append(TT4fRpc.Frame(X));
    var Id: Integer:= ID_FIRST_NEEDLE;
    for var N: string in pNeedles do
    begin
      var Ln, Ch: Integer;
      TBA.Pos(pFile, N, Ln, Ch);
      SB.Append(TT4fRpc.Frame(TT4fRpc.Msg(Id, 'textDocument/hover', TT4fRpc.PosParams(Uri, Ln, Ch))));
      Inc(Id);
    end;
    SB.Append(TT4fRpc.Frame(TT4fRpc.Msg(ID_SHUTDOWN, 'shutdown', '{}'))).Append(TT4fRpc.Frame(TT4fRpc.Msg(0, 'exit', '{}')));
    Result.Frames:= TT4fRpc.Script(TS2.Exe, ['lsp', '--db', TT4fDb.Guard(pW.DbA), '--db', TT4fDb.Guard(pW.DbB), '--db', TT4fDb.Guard(pW.DbL)],
      SB.ToString, pW.Fx.Work, True);
  finally
    SB.Free;
  end;
  Result.Hover:= TDictionary<string, string>.Create;
  for var K: Integer:= 0 to High(pNeedles) do
  begin
    var Got: Boolean;
    var Txt: string:= TBA.HoverValue(Result.Frames, ID_FIRST_NEEDLE + K, Got);
    if Got then Result.Hover.Add(pNeedles[K], Txt);
  end;
  Result.Messages:= TBA.Messages(Result.Frames);
  Result.Context:= TBA.Contexts(Result.Frames, '');
  Result.Diags:= Result.Frames.Notifications('textDocument/publishDiagnostics');
end;

function NoMsgs: TArray<string>;
begin
  Result:= nil;
end;

procedure CheckIso(pRec: TC4Rec; const pW: TWorld);
begin
  var FileA: string:= pW.Fx.P('A\uA.pas');
  var S: TSess:= RunSession(pW, FileA, ['OnlyInB;', 'OnlyInA;', 'LibOnly;'], '', NoMsgs);
  try
    pRec.Add(ID_PC_OWN, Answered(S, 'OnlyInA;'));
    pRec.Add(ID_PC_LIB_WIN64, Answered(S, 'LibOnly;'));
    pRec.Add(ID_ISO_B, not Answered(S, 'OnlyInB;'), GotText(S, 'OnlyInB;'));
    pRec.Add(ID_ISO_FOOT, TS2.Rx(HoverOf(S, 'OnlyInA;'), 'context: A\.dproj -- Win64'));
    var Ctx: TArray<TJSONObject>:= TBA.Contexts(S.Frames, TBA.Uri(FileA));
    var Last: TJSONObject:= nil;
    if Length(Ctx) > 0 then Last:= Ctx[High(Ctx)];
    var Ok: Boolean:= (Length(Ctx) >= 1) and EndsCI(CtxOf(Last, 'project'), '\A\A.dproj') and (CtxOf(Last, 'platform') = 'Win64');
    Ok:= Ok and (CtxOf(Last, 'config') = 'Debug') and (CtxOf(Last, 'source') = 'dproj') and (CtxOf(Last, 'notice') = '');
    pRec.Add(ID_ISO_CTX, Ok, CtxOf(Last, 'project'));
    pRec.Add(ID_ISO_NONOTICE, Length(S.Messages) = 0, Joined(S.Messages));
  finally
    FreeSess(S);
  end;
end;

procedure CheckUnknown(pRec: TC4Rec; const pW: TWorld);
begin
  var S: TSess:= RunSession(pW, pW.Fx.P('loose\uLoose.pas'), ['OnlyInA;', 'LibOnly;'], '', NoMsgs);
  try
    pRec.Add(ID_PC_LIB_UNK, Answered(S, 'LibOnly;'));
    pRec.Add(ID_UNK_A, not Answered(S, 'OnlyInA;'), GotText(S, 'OnlyInA;'));
    pRec.Add(ID_UNK_MSG, TBA.CountMatching(S.Messages, 'no project is known') = 1, Joined(S.Messages));
    pRec.Add(ID_UNK_FOOT, TS2.Rx(HoverOf(S, 'LibOnly;'), 'context: none -- Win64 \[default\]'));
  finally
    FreeSess(S);
  end;
end;

procedure CheckUnowned(pRec: TC4Rec; const pW: TWorld);
begin
  var S: TSess:= RunSession(pW, pW.Fx.P('C\uC.pas'), ['OnlyInA;', 'LibOnly;'], '', NoMsgs);
  try
    pRec.Add(ID_PC_LIB_UNO, Answered(S, 'LibOnly;'));
    pRec.Add(ID_UNO_A, not Answered(S, 'OnlyInA;'), GotText(S, 'OnlyInA;'));
    var Sources: TArray<string>:= nil;
    if Length(S.Diags) > 0 then
    begin
      var Ds: TJSONValue:= TBA.Prm(S.Diags[High(S.Diags)]).GetValue('diagnostics');
      if Ds is TJSONArray then
        for var D: TJSONValue in TJSONArray(Ds) do
          if (D is TJSONObject) and (TJSONObject(D).GetValue<string>('code', '') = 'with-statement') then
            Sources:= Sources + [TJSONObject(D).GetValue<string>('source', '')];
    end;
    var AllUnowned: Boolean:= True;
    for var Src: string in Sources do
      if Src <> 'drag-lint (unowned)' then AllUnowned:= False;
    pRec.Add(ID_UNO_SRC, (Length(Sources) >= 1) and AllUnowned, 'sources=[' + string.Join(',', Sources) + ']');
  finally
    FreeSess(S);
  end;
end;

procedure CheckLinux(pRec: TC4Rec; const pW: TWorld);
begin
  var S: TSess:= RunSession(pW, pW.Fx.P('L\uL.pas'), ['LibOnly;', 'OwnL;'], '', NoMsgs);
  try
    pRec.Add(ID_PC_OWNL, Answered(S, 'OwnL;'));
    pRec.Add(ID_LNX_LIB, not Answered(S, 'LibOnly;'), GotText(S, 'LibOnly;'));
    pRec.Add(ID_LNX_MSG, TBA.CountMatching(S.Messages, 'no library index for platform Linux64') = 1, Joined(S.Messages));
    pRec.Add(ID_LNX_FOOT, TS2.Rx(HoverOf(S, 'OwnL;'), 'context: L\.dpr -- Linux64'));
    pRec.Add(ID_LNX_CTX, (Length(S.Context) >= 1) and (CtxOf(LastCtx(S), 'source') = 'dlcontext') and TS2.Rx(CtxOf(LastCtx(S), 'notice'), 'Linux64'));
  finally
    FreeSess(S);
  end;
end;

procedure CheckSetContext(pRec: TC4Rec; const pW: TWorld);
begin
  var SetCmd: string:= TT4fRpc.Msg(ID_SET_CONTEXT, 'workspace/executeCommand', '{"command":"draglint.setContext","arguments":[{"project":' +
    TT4fRpc.JStr(pW.Fx.P('B\B.dproj')) + ',"platform":"Win64","config":"Release"}]}');
  var S: TSess:= RunSession(pW, pW.Fx.P('loose\uLoose.pas'), ['LibOnly;'], '', [SetCmd]);
  try
    var Replies: Integer:= 0;
    for var M: TJSONObject in S.Frames.Messages do
      if M.GetValue<Integer>('id', -1) = ID_SET_CONTEXT then Inc(Replies);
    pRec.Add(ID_CLI_SET, (Replies = 1) and (S.Frames.ErrorOf(ID_SET_CONTEXT) = nil));
    var C: TJSONObject:= LastCtx(S);
    pRec.Add(ID_CLI_CTX, (Length(S.Context) >= 1) and EndsCI(CtxOf(C, 'project'), '\B\B.dproj') and (CtxOf(C, 'platform') = 'Win64') and
      (CtxOf(C, 'config') = 'Release') and (CtxOf(C, 'source') = 'client'), CtxOf(C, 'project'));
    pRec.Add(ID_CLI_FOOT, TS2.Rx(HoverOf(S, 'LibOnly;'), 'context: B\.dproj -- Win64'), GotText(S, 'LibOnly;'));
  finally
    FreeSess(S);
  end;
end;

procedure CheckClientNames(pRec: TC4Rec; const pW: TWorld);
begin
  var Loose: string:= pW.Fx.P('loose\uLoose.pas');
  var S: TSess:= RunSession(pW, Loose, ['LibOnly;'], '{"project":' + TT4fRpc.JStr(pW.Fx.P('L\L.dlcontext.json')) + '}', NoMsgs);
  try
    var C: TJSONObject:= LastCtx(S);
    pRec.Add(ID_CLI_INIT, (Length(S.Context) >= 1) and EndsCI(CtxOf(C, 'project'), '\L\L.dpr') and (CtxOf(C, 'platform') = 'Linux64') and
      (CtxOf(C, 'source') = 'client'), CtxOf(C, 'project'));
  finally
    FreeSess(S);
  end;
  pW.Fx.Put('A\A.delphilsp.json', '{"settings":{"dllname":"dcc64370.dll","dccOptions":"-DDEBUG"}}');
  S:= RunSession(pW, Loose, ['LibOnly;'], '{"settingsFile":' + TT4fRpc.JStr(TBA.Uri(pW.Fx.P('A\A.delphilsp.json'))) + '}', NoMsgs);
  try
    var C: TJSONObject:= LastCtx(S);
    pRec.Add(ID_CLI_SETTINGS, (Length(S.Context) >= 1) and EndsCI(CtxOf(C, 'project'), '\A\A.dproj') and (CtxOf(C, 'source') = 'client'), CtxOf(C, 'project'));
  finally
    FreeSess(S);
  end;
  var Cfg: string:= TT4fRpc.Msg(0, 'workspace/didChangeConfiguration', '{"settings":{"dragLint":{"project":' + TT4fRpc.JStr(pW.Fx.P('A\A.dproj')) +
    ',"platform":"Win64"}}}');
  S:= RunSession(pW, Loose, ['LibOnly;'], '', [Cfg]);
  try
    var C: TJSONObject:= LastCtx(S);
    pRec.Add(ID_CLI_CFG, (Length(S.Context) >= 1) and EndsCI(CtxOf(C, 'project'), '\A\A.dproj') and (CtxOf(C, 'source') = 'client'), CtxOf(C, 'project'));
    var Init: TJSONObject:= S.Frames.Response(1);
    var Cmds: Boolean:= False;
    if Init <> nil then
    begin
      var Arr: TJSONArray:= nil;
      if Init.TryGetValue<TJSONArray>('result.capabilities.executeCommandProvider.commands', Arr) then
        for var V: TJSONValue in Arr do
          if V.Value = 'draglint.setContext' then Cmds:= True;
    end;
    pRec.Add(ID_CLI_CAP, Cmds);
  finally
    FreeSess(S);
  end;
end;

procedure TDLT170baLspContextIsolationGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var W: TWorld;
  W.Fx:= TC4Fx.Create('t170baiso');
  SetEnvironmentVariable(ENV_DEFAULTS, PChar(W.Fx.P('no-defaults.json')));
  try
    W.Fx.Put('A\A.dproj', Dproj('A.dpr'));
    W.Fx.Put('drag-lint-lint.json', '{ "enabled": ["with-statement"] }'); { OFF by default since 2.12 }
    W.Fx.Put('B\B.dproj', Dproj('B.dpr'));
    W.Fx.Put('C\C.dproj', Dproj('C.dpr'));
    W.Fx.Put('A\uA.pas', UNIT_A);
    W.Fx.Put('B\uB.pas', UNIT_B);
    W.Fx.Put('lib\uLib.pas', UNIT_LIB);
    W.Fx.Put('loose\uLoose.pas', UNIT_LOOSE);
    W.Fx.Put('C\uC.pas', UNIT_C);
    W.Fx.Put('L\uL.pas', UNIT_L);
    W.Fx.Put('L\L.dpr', DPR_L);
    W.Fx.Put('L\L.dlcontext.json', '{"schema":1,"project":' + TT4fRpc.JStr(W.Fx.P('L\L.dpr')) + ',"platform":"Linux64","config":"Release",' +
      '"source":{"file":' + TT4fRpc.JStr(W.Fx.P('L\L.dpr')) + ',"sha1":""}}');
    W.DbA:= W.Fx.P('A.sqlite');
    W.DbB:= W.Fx.P('B.sqlite');
    W.DbL:= W.Fx.P('library-Win64.sqlite');
    TS2.Index(W.Fx, W.Fx.P('A'), TT4fDb.Guard(W.DbA));
    TS2.Index(W.Fx, W.Fx.P('B'), TT4fDb.Guard(W.DbB));
    TS2.Index(W.Fx, W.Fx.P('lib'), TT4fDb.Guard(W.DbL));
    FRec.Add(ID_SETUP, TFile.Exists(W.DbA) and TFile.Exists(W.DbB) and TFile.Exists(W.DbL));
    CheckIso(FRec, W);
    CheckUnknown(FRec, W);
    CheckUnowned(FRec, W);
    CheckLinux(FRec, W);
    CheckSetContext(FRec, W);
    CheckClientNames(FRec, W);
  finally
    SetEnvironmentVariable(ENV_DEFAULTS, nil);
    W.Fx.Free;
  end;
end;

procedure TDLT170baLspContextIsolationGuardTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLT170baLspContextIsolationGuardTest.T1LspContextIsolationCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1LspContextIsolationCheck', [ID_SETUP, ID_PC_OWN, ID_PC_LIB_WIN64, ID_ISO_B, ID_ISO_FOOT, ID_ISO_CTX, ID_ISO_NONOTICE,
    ID_PC_LIB_UNK, ID_UNK_A, ID_UNK_MSG, ID_UNK_FOOT, ID_PC_LIB_UNO, ID_UNO_A, ID_UNO_SRC, ID_PC_OWNL, ID_LNX_LIB, ID_LNX_MSG, ID_LNX_FOOT,
    ID_LNX_CTX, ID_CLI_SET, ID_CLI_CTX, ID_CLI_FOOT, ID_CLI_INIT, ID_CLI_SETTINGS, ID_CLI_CFG, ID_CLI_CAP]);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT170baLspContextIsolationGuardTest);

end.
