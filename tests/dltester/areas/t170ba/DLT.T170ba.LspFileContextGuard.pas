unit DLT.T170ba.LspFileContextGuard;

/// <summary>Twin of run_lsp_file_context_guard.ps1 (1.44 lane lspctx; owner report "no platform is known for DRagLint.Report.CyclePlan.pas -- using
/// the default Win64"): the lsp finds a unit's project and platform even when no index holds the path. MEMB: repo\app\App.dproj lists
/// ..\shared\uMember.pas -> App.dproj + Win32. NEAR/STOP: a .dproj that does not list the unit, or lies above the repository root, is never picked.
/// PC: an index-held unit keeps the index owner. DPLAT: a .dproj without the $(Platform) marker gets the engine default (manifest defaultPlatform,
/// else Win32), a marker still decides, no notice. DPR: a bare .dpr takes its .dlcontext.json / sibling .dproj platform, or keeps its project and says
/// what to do at info level. WT: a worktree checkout finds src\cli\Tool.dproj. MANY: two indexes hold the file -> the first, one info message names the
/// other. UNK: truly unknown files -> one message per folder, type 3, saying what to do. CLI: initializationOptions project / platform beat all of it.</summary>
/// <remarks>29 runner checks -> 29 tests, 1:1 (ids = the runner Check names; the DPLAT ids carry the platform of the default engine, Win32). Eleven scripted
/// `lsp --db ..` sessions (stdin from a file, spawned) over one TC4Fx scratch repo with explicit scratch DBs; DRAGLINT_CONTEXT_DEFAULTS names a missing file
/// and DRAGLINT_LSP_REINDEX_EXE names the command interpreter (a pending fixture DB must never start a real run), both cleared afterwards. The expected
/// default platform is read from the engine's own drag-lint.json when it has one, as the runner does. Category t170ba.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lsp_file_context_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t170ba')]
  TDLT170baLspFileContextGuardTest = class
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
    procedure T1LspFileContextCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  Winapi.Windows,
  DLT.T4f.Common,
  DLT.T4fs2.Common,
  DLT.T170ba.Common;

const
  ENV_DEFAULTS = 'DRAGLINT_CONTEXT_DEFAULTS';
  ENV_REINDEX = 'DRAGLINT_LSP_REINDEX_EXE';
  ID_SHUTDOWN = 99;
  TYPE_INFO = 3;
  NO_MEMBER = '<absent>';
  MARKER32 = '    <Platform Condition="''$(Platform)''==''''">Win32</Platform>';
  MARKER64 = '    <Platform Condition="''$(Platform)''==''''">Win64</Platform>';
  END_PG = '  </PropertyGroup>';
  PLAT_NAMES: array[0..5] of string = ('Both', 'Only32', 'Tp3', 'Tp1', 'Marked', 'Marked64');
  ID_SETUP = 'SETUP: fixture indexes built';
  ID_MEMB_PROJ = 'MEMB: project = the .dproj that lists it';
  ID_MEMB_PLAT = 'MEMB: platform = its marker, source dproj';
  ID_MEMB_NONE = 'MEMB: neither "no project" nor "no platform"';
  ID_NEAR = 'NEAR+STOP: no project for a unit no project in the repository lists';
  ID_PC_DB = 'PC: DB membership owner App.dproj, Win32';
  ID_DPR_CTX = 'DPR: the .dpr''s own .dlcontext.json names the platform';
  ID_DPR_DPROJ = 'DPR: the .dpr''s sibling .dproj names the platform';
  ID_DPR_BARE = 'DPR: a bare .dpr keeps its project and says what to do, at info level';
  ID_WT = 'WT: src\report finds src\cli\Tool.dproj, Win64';
  ID_MANY_FIRST = 'MANY: the first in order is used';
  ID_MANY_MSG = 'MANY: an info message says which, and names the other';
  ID_MANY_NOTICE = 'MANY: not in the per-file notice (a shared unit is normal)';
  ID_UNK_PL_ONCE = 'UNK: the platform message once per folder, not per file (3 files, 2 folders)';
  ID_UNK_PR_ONCE = 'UNK: the project message once per folder';
  ID_UNK_INFO = 'UNK: info level (type 3)';
  ID_UNK_PL_TODO = 'UNK: the platform message says what to do';
  ID_UNK_PR_TODO = 'UNK: the project message says what to do';
  ID_UNK_LEVEL = 'UNK: the status notice is marked level=info';
  ID_PC_SECOND = 'PC: the second file still has its notice text';
  ID_CLI_PLAT = 'CLI: dragLint.platform -> that platform, no platform notice';
  ID_CLI_PROJ = 'CLI: dragLint.project -> that project, source client';
  ID_CLI_BEATS = 'CLI: a set project beats the source search';

type
  /// <summary>One scripted session: the parsed frames and the showMessage params in order.</summary>
  TFSess = record
    /// <summary>The parsed frames (owned; freed by the caller).</summary>
    Frames: TT4fRpcResult;
    /// <summary>The params object of every window/showMessage (owned by Frames).</summary>
    Msgs: TArray<TJSONObject>;
  end;

  /// <summary>The scratch world of the run.</summary>
  TWorld = record
    /// <summary>The scratch folder.</summary>
    Fx: TC4Fx;
    /// <summary>The repository root (repo\, has a .git folder).</summary>
    R: string;
    /// <summary>The library DB.</summary>
    DbLib: string;
    /// <summary>repo\app\_D-RAG\App.sqlite.</summary>
    DbApp: string;
  end;

function DplatId(const pName, pPlat: string): string;
begin
  Result:= 'DPLAT ' + pName + ': platform ' + pPlat + ', no notice about it';
end;

procedure PasUnit(pFx: TC4Fx; const pRel: string);
begin
  var N: string:= TPath.GetFileNameWithoutExtension(pRel);
  pFx.Put(pRel, 'unit ' + N + ';'#13#10'interface'#13#10'procedure Do' + N + ';'#13#10'implementation'#13#10'procedure Do' + N + ';'#13#10'begin'#13#10'end;'#13#10'end.'#13#10);
end;

procedure Dproj(pFx: TC4Fx; const pRel: string; const pBody: array of string);
begin
  var T: string:= '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#13#10'  <PropertyGroup>'#13#10 +
    '    <Config Condition="''$(Config)''==''''">Debug</Config>'#13#10;
  for var B: string in pBody do
    T:= T + B + #13#10;
  pFx.Put(pRel, T + '</Project>'#13#10);
end;

function CtxFor(const pS: TFSess; const pFile: string): TJSONObject;
begin
  Result:= nil;
  var Ctxs: TArray<TJSONObject>:= TBA.Contexts(pS.Frames, TBA.Uri(pFile));
  if Length(Ctxs) > 0 then
    Result:= TBA.Prm(Ctxs[High(Ctxs)]);
end;

function Member(pCtx: TJSONObject; const pName: string): string;
begin
  Result:= NO_MEMBER;
  if pCtx <> nil then Result:= pCtx.GetValue<string>(pName, NO_MEMBER);
end;

function EndsCI(const pText, pTail: string): Boolean;
begin
  Result:= pText.EndsWith(pTail, True);
end;

function CtxText(pCtx: TJSONObject): string;
begin
  Result:= '';
  if pCtx <> nil then Result:= pCtx.ToJSON;
end;

function MsgText(pM: TJSONObject): string;
begin
  Result:= pM.GetValue<string>('message', '');
end;

function MsgType(pM: TJSONObject): Integer;
begin
  Result:= pM.GetValue<Integer>('type', -1);
end;

function Texts(const pS: TFSess): string;
begin
  Result:= '';
  for var M: TJSONObject in pS.Msgs do
    Result:= Result + (if Result = '' then '' else ' | ') + '[' + IntToStr(MsgType(M)) + '] ' + MsgText(M);
end;

function Matching(const pS: TFSess; const pPatterns: array of string): TArray<TJSONObject>;
begin
  Result:= nil;
  for var M: TJSONObject in pS.Msgs do
  begin
    var All: Boolean:= True;
    for var P: string in pPatterns do
      if not TS2.Rx(MsgText(M), P) then All:= False;
    if All then Result:= Result + [M];
  end;
end;

function NoPlatformMsg(const pS: TFSess): Boolean;
begin
  Result:= Length(Matching(pS, ['no platform is known'])) = 0;
end;

function CountType(const pMsgs: TArray<TJSONObject>; pType: Integer): Integer;
begin
  Result:= 0;
  for var M: TJSONObject in pMsgs do
    if MsgType(M) = pType then Inc(Result);
end;

/// <summary>One session: didOpen every file, shutdown, exit; the context per file and the showMessage params come out of the frames.</summary>
function RunSession(const pFiles, pDbs: array of string; const pInitOptions, pCwd: string): TFSess;
begin
  var Init: string:= '{"processId":null,"rootUri":null,"capabilities":{}';
  if pInitOptions <> '' then
    Init:= Init + ',"initializationOptions":' + pInitOptions;
  Init:= Init + '}';
  var Args: TArray<string>:= ['lsp'];
  for var D: string in pDbs do
    Args:= Args + ['--db', TT4fDb.Guard(D)];
  var SB: TStringBuilder:= TStringBuilder.Create;
  try
    SB.Append(TT4fRpc.Frame(TT4fRpc.Msg(1, 'initialize', Init))).Append(TT4fRpc.Frame(TT4fRpc.Msg(0, 'initialized', '{}')));
    for var F: string in pFiles do
      SB.Append(TT4fRpc.Frame(TT4fRpc.Msg(0, 'textDocument/didOpen', '{"textDocument":{"uri":' + TT4fRpc.JStr(TBA.Uri(F)) +
        ',"languageId":"pascal","version":1,"text":' + TT4fRpc.JStr(TFile.ReadAllText(F)) + '}}')));
    SB.Append(TT4fRpc.Frame(TT4fRpc.Msg(ID_SHUTDOWN, 'shutdown', '{}'))).Append(TT4fRpc.Frame(TT4fRpc.Msg(0, 'exit', '{}')));
    Result.Frames:= TT4fRpc.Script(TS2.Exe, Args, SB.ToString, pCwd, True);
  finally
    SB.Free;
  end;
  Result.Msgs:= nil;
  for var N: TJSONObject in Result.Frames.Notifications('window/showMessage') do
    Result.Msgs:= Result.Msgs + [TBA.Prm(N)];
end;

function DefaultPlatform: string;
begin
  Result:= 'Win32';
  var Json: string:= TPath.Combine(TPath.GetDirectoryName(TS2.Exe), 'drag-lint.json');
  if not TFile.Exists(Json) then Exit;
  try
    var V: TJSONValue:= TJSONObject.ParseJSONValue(TFile.ReadAllText(Json));
    try
      var Def: string:= '';
      if (V is TJSONObject) and TJSONObject(V).TryGetValue<string>('settings.defaultPlatform', Def) and (Def <> '') then
        Result:= Def;
    finally
      V.Free;
    end;
  except
    on E: EJSONException do Result:= 'Win32';
  end;
end;

procedure BuildRepo(const pW: TWorld);
begin
  var Fx: TC4Fx:= pW.Fx;
  TDirectory.CreateDirectory(pW.R + '\.git');
  Dproj(Fx, 'repo\app\App.dproj', [MARKER32, END_PG, '  <ItemGroup>', '    <DCCReference Include="..\shared\uMember.pas"/>', '  </ItemGroup>']);
  Dproj(Fx, 'repo\other\Other.dproj', [MARKER32, END_PG, '  <ItemGroup>', '    <DCCReference Include="..\shared\uOtherMember.pas"/>', '  </ItemGroup>']);
  PasUnit(Fx, 'repo\shared\uMember.pas');
  PasUnit(Fx, 'repo\shared\uOrphan.pas');
  Dproj(Fx, 'Above.dproj', [MARKER32, END_PG, '  <ItemGroup>', '    <DCCReference Include="repo\shared\uOrphan.pas"/>', '  </ItemGroup>']);
  var Plat: string:= '  <ProjectExtensions><BorlandProject><Platforms>';
  var PlatEnd: string:= '</Platforms></BorlandProject></ProjectExtensions>';
  Dproj(Fx, 'plat\Both\Both.dproj', [END_PG, Plat + '<Platform value="Win32">True</Platform><Platform value="Win64">True</Platform>' + PlatEnd]);
  Dproj(Fx, 'plat\Only32\Only32.dproj', [END_PG, Plat + '<Platform value="Win32">True</Platform><Platform value="Win64">False</Platform>' + PlatEnd]);
  Dproj(Fx, 'plat\Tp3\Tp3.dproj', [END_PG, '  <PropertyGroup><TargetedPlatforms>3</TargetedPlatforms></PropertyGroup>']);
  Dproj(Fx, 'plat\Tp1\Tp1.dproj', [END_PG, '  <PropertyGroup><TargetedPlatforms>1</TargetedPlatforms></PropertyGroup>']);
  Dproj(Fx, 'plat\Marked64\Marked64.dproj', [MARKER64, END_PG, Plat + '<Platform value="Win32">True</Platform>' + PlatEnd]);
  Dproj(Fx, 'plat\Marked\Marked.dproj', [MARKER32, END_PG, Plat + '<Platform value="Win64">True</Platform>' + PlatEnd]);
  for var N: string in PLAT_NAMES do
    PasUnit(Fx, 'plat\' + N + '\u' + N + '.pas');
  TDirectory.CreateDirectory(Fx.P('nowhere\.git'));
  PasUnit(Fx, 'nowhere\f1\uA1.pas');
  PasUnit(Fx, 'nowhere\f1\uA2.pas');
  PasUnit(Fx, 'nowhere\f2\uB1.pas');
  TDirectory.CreateDirectory(Fx.P('many\.git'));
  PasUnit(Fx, 'many\s\uShared.pas');
  for var N: string in ['First', 'Second'] do
  begin
    Dproj(Fx, 'many\' + N + '\' + N + '.dproj', [MARKER64, END_PG]);
    TDirectory.CreateDirectory(Fx.P('many\' + N + '\_D-RAG'));
    TS2.Index(Fx, Fx.P('many\s'), TT4fDb.Guard(Fx.P('many\' + N + '\_D-RAG\' + N + '.sqlite')));
  end;
  TDirectory.CreateDirectory(pW.R + '\app\_D-RAG');
  PasUnit(Fx, 'lib\uLib.pas');
  PasUnit(Fx, 'repo\heldroot\uHeld.pas');
  TS2.Index(Fx, pW.R + '\heldroot', TT4fDb.Guard(pW.DbApp));
  TS2.Index(Fx, Fx.P('lib'), TT4fDb.Guard(pW.DbLib));
end;

procedure CheckMember(pRec: TC4Rec; const pW: TWorld);
begin
  var F: string:= pW.R + '\shared\uMember.pas';
  var S: TFSess:= RunSession([F], [pW.DbApp, pW.DbLib], '', pW.Fx.Work);
  try
    var C: TJSONObject:= CtxFor(S, F);
    pRec.Add(ID_MEMB_PROJ, EndsCI(Member(C, 'project'), '\app\App.dproj'), CtxText(C));
    pRec.Add(ID_MEMB_PLAT, (Member(C, 'platform') = 'Win32') and (Member(C, 'source') = 'dproj'), CtxText(C));
    pRec.Add(ID_MEMB_NONE, NoPlatformMsg(S) and (Length(Matching(S, ['no project is known'])) = 0), Texts(S));
  finally
    S.Frames.Free;
  end;
  F:= pW.R + '\shared\uOrphan.pas';
  S:= RunSession([F], [pW.DbApp, pW.DbLib], '', pW.Fx.Work);
  try
    var C: TJSONObject:= CtxFor(S, F);
    pRec.Add(ID_NEAR, (C <> nil) and (Member(C, 'project') = ''), CtxText(C));
  finally
    S.Frames.Free;
  end;
  F:= pW.R + '\heldroot\uHeld.pas';
  S:= RunSession([F], [pW.DbApp, pW.DbLib], '', pW.Fx.Work);
  try
    var C: TJSONObject:= CtxFor(S, F);
    pRec.Add(ID_PC_DB, EndsCI(Member(C, 'project'), '\app\App.dproj') and (Member(C, 'platform') = 'Win32'), CtxText(C));
  finally
    S.Frames.Free;
  end;
end;

procedure CheckPlatforms(pRec: TC4Rec; const pW: TWorld);
begin
  var A3: string:= DefaultPlatform;
  for var N: string in PLAT_NAMES do
  begin
    var Want: string:= A3;
    if N = 'Marked' then Want:= 'Win32';
    if N = 'Marked64' then Want:= 'Win64';
    var F: string:= pW.Fx.P('plat\' + N + '\u' + N + '.pas');
    var S: TFSess:= RunSession([F], [pW.DbLib], '', pW.Fx.Work);
    try
      var C: TJSONObject:= CtxFor(S, F);
      var Id: string:= DplatId(N, 'Win32');
      if N = 'Marked64' then Id:= DplatId(N, 'Win64');
      pRec.Add(Id, (Member(C, 'platform') = Want) and NoPlatformMsg(S), CtxText(C) + ' ' + Texts(S) + ' want=' + Want);
    finally
      S.Frames.Free;
    end;
  end;
end;

procedure MakeDpr(const pW: TWorld; const pName: string; pWithDproj, pWithCtx: Boolean);
begin
  var Fx: TC4Fx:= pW.Fx;
  var Rel: string:= 'dpr\' + pName;
  PasUnit(Fx, Rel + '\u' + pName + '.pas');
  Fx.Put(Rel + '\' + pName + '.dpr', 'program ' + pName + ';'#13#10'uses u' + pName + ' in ''u' + pName + '.pas'';'#13#10'begin'#13#10'end.'#13#10);
  if pWithDproj then Dproj(Fx, Rel + '\' + pName + '.dproj', [MARKER32, END_PG]);
  if pWithCtx then
    Fx.Put(Rel + '\' + pName + '.dlcontext.json', '{"schema":1,"project":' + TT4fRpc.JStr(Fx.P(Rel + '\' + pName + '.dpr')) +
      ',"platform":"Linux64","config":"Release","source":{"file":' + TT4fRpc.JStr(Fx.P(Rel + '\' + pName + '.dpr')) + ',"sha1":""}}');
  TDirectory.CreateDirectory(Fx.P(Rel + '\_D-RAG'));
  TS2.Index(Fx, Fx.P(Rel + '\u' + pName + '.pas'), TT4fDb.Guard(Fx.P(Rel + '\_D-RAG\' + pName + '.sqlite')));
end;

procedure CheckDpr(pRec: TC4Rec; const pW: TWorld);
begin
  var Fx: TC4Fx:= pW.Fx;
  MakeDpr(pW, 'WithDproj', True, False);
  MakeDpr(pW, 'WithCtx', False, True);
  MakeDpr(pW, 'Bare', False, False);
  var Secs: string:= '';
  for var N: string in ['WithDproj', 'WithCtx', 'Bare'] do
    Secs:= Secs + (if Secs = '' then '' else ',') + '{"name":"' + N + '","db":' + TT4fRpc.JStr(Fx.P('dpr\' + N + '\_D-RAG\' + N + '.sqlite')) +
      ',"include":[' + TT4fRpc.JStr(Fx.P('dpr\' + N + '\' + N + '.dpr')) + '],"useIgnoreFiles":true,"sqlOnlyMS":true}';
  Fx.Put('dpr\.drag-lint.json', '{"settings":{"defaultPlatform":"Win64"},"indexes":{"outDir":' + TT4fRpc.JStr(Fx.P('dpr\out')) + ',"sections":[' + Secs + ']}}');
  var D: string:= Fx.P('dpr');
  var F: string:= D + '\WithCtx\uWithCtx.pas';
  var S: TFSess:= RunSession([F], [D + '\WithCtx\_D-RAG\WithCtx.sqlite', pW.DbLib], '', D);
  try
    var C: TJSONObject:= CtxFor(S, F);
    pRec.Add(ID_DPR_CTX, (Member(C, 'platform') = 'Linux64') and NoPlatformMsg(S), CtxText(C) + ' ' + Texts(S));
  finally
    S.Frames.Free;
  end;
  F:= D + '\WithDproj\uWithDproj.pas';
  S:= RunSession([F], [D + '\WithDproj\_D-RAG\WithDproj.sqlite', pW.DbLib], '', D);
  try
    var C: TJSONObject:= CtxFor(S, F);
    pRec.Add(ID_DPR_DPROJ, (Member(C, 'platform') = 'Win32') and NoPlatformMsg(S), CtxText(C) + ' ' + Texts(S));
  finally
    S.Frames.Free;
  end;
  F:= D + '\Bare\uBare.pas';
  S:= RunSession([F], [D + '\Bare\_D-RAG\Bare.sqlite', pW.DbLib], '', D);
  try
    var C: TJSONObject:= CtxFor(S, F);
    var Hits: TArray<TJSONObject>:= Matching(S, ['no platform is known', 'dragLint\.selectPlatform']);
    pRec.Add(ID_DPR_BARE, EndsCI(Member(C, 'project'), '\Bare\Bare.dpr') and (CountType(Hits, TYPE_INFO) = 1), CtxText(C) + ' ' + Texts(S));
  finally
    S.Frames.Free;
  end;
end;

procedure CheckWorktreeAndMany(pRec: TC4Rec; const pW: TWorld);
begin
  var Fx: TC4Fx:= pW.Fx;
  TDirectory.CreateDirectory(Fx.P('wt\.git'));
  Dproj(Fx, 'wt\src\cli\Tool.dproj', [MARKER64, END_PG, '  <ItemGroup>', '    <DCCReference Include="..\report\uRep.pas"/>', '  </ItemGroup>']);
  PasUnit(Fx, 'wt\src\report\uRep.pas');
  var F: string:= Fx.P('wt\src\report\uRep.pas');
  var S: TFSess:= RunSession([F], [pW.DbLib], '', Fx.Work);
  try
    var C: TJSONObject:= CtxFor(S, F);
    pRec.Add(ID_WT, EndsCI(Member(C, 'project'), '\wt\src\cli\Tool.dproj') and (Member(C, 'platform') = 'Win64') and NoPlatformMsg(S), CtxText(C) + ' ' + Texts(S));
  finally
    S.Frames.Free;
  end;
  F:= Fx.P('many\s\uShared.pas');
  S:= RunSession([F], [Fx.P('many\First\_D-RAG\First.sqlite'), Fx.P('many\Second\_D-RAG\Second.sqlite'), pW.DbLib], '', Fx.Work);
  try
    var C: TJSONObject:= CtxFor(S, F);
    pRec.Add(ID_MANY_FIRST, EndsCI(Member(C, 'project'), '\First\First.dproj'), CtxText(C));
    var M: TArray<TJSONObject>:= Matching(S, ['First\.dproj', 'Second', 'dragLint\.selectProject']);
    pRec.Add(ID_MANY_MSG, (Length(M) = 1) and (MsgType(M[0]) = TYPE_INFO), Texts(S));
    pRec.Add(ID_MANY_NOTICE, Member(C, 'notice') = '', Member(C, 'notice'));
  finally
    S.Frames.Free;
  end;
end;

procedure CheckUnknown(pRec: TC4Rec; const pW: TWorld);
begin
  var Fx: TC4Fx:= pW.Fx;
  var A1: string:= Fx.P('nowhere\f1\uA1.pas');
  var A2: string:= Fx.P('nowhere\f1\uA2.pas');
  var B1: string:= Fx.P('nowhere\f2\uB1.pas');
  var S: TFSess:= RunSession([A1, A2, B1], [pW.DbLib], '', Fx.Work);
  try
    var Pl: TArray<TJSONObject>:= Matching(S, ['no platform is known']);
    var Pr: TArray<TJSONObject>:= Matching(S, ['no project is known']);
    pRec.Add(ID_UNK_PL_ONCE, Length(Pl) = 2, Texts(S));
    pRec.Add(ID_UNK_PR_ONCE, Length(Pr) = 2, Texts(S));
    pRec.Add(ID_UNK_INFO, (CountType(Pl, TYPE_INFO) = Length(Pl)) and (CountType(Pr, TYPE_INFO) = Length(Pr)), Texts(S));
    pRec.Add(ID_UNK_PL_TODO, Length(Matching(S, ['no platform is known', 'dragLint\.selectPlatform', '\.dlcontext\.json'])) = 2, Texts(S));
    pRec.Add(ID_UNK_PR_TODO, Length(Matching(S, ['no project is known', 'dragLint\.selectProject', '\.dlcontext\.json'])) = 2, Texts(S));
    var C1: TJSONObject:= CtxFor(S, A1);
    pRec.Add(ID_UNK_LEVEL, (Member(C1, 'level') = 'info') and TS2.Rx(Member(C1, 'notice'), 'no platform is known'), CtxText(C1));
    var C2: TJSONObject:= CtxFor(S, A2);
    pRec.Add(ID_PC_SECOND, TS2.Rx(Member(C2, 'notice'), 'no platform is known'), CtxText(C2));
  finally
    S.Frames.Free;
  end;
  var Other: string:= TT4fRpc.JStr(Fx.P('repo\other\Other.dproj'));
  S:= RunSession([A1], [pW.DbLib], '{"platform":"Win32"}', Fx.Work);
  try
    var C: TJSONObject:= CtxFor(S, A1);
    pRec.Add(ID_CLI_PLAT, (Member(C, 'platform') = 'Win32') and NoPlatformMsg(S), CtxText(C) + ' ' + Texts(S));
  finally
    S.Frames.Free;
  end;
  S:= RunSession([A1], [pW.DbLib], '{"project":' + Other + ',"platform":"Win64"}', Fx.Work);
  try
    var C: TJSONObject:= CtxFor(S, A1);
    pRec.Add(ID_CLI_PROJ, EndsCI(Member(C, 'project'), '\other\Other.dproj') and (Member(C, 'source') = 'client'), CtxText(C));
  finally
    S.Frames.Free;
  end;
  var Memb: string:= pW.R + '\shared\uMember.pas';
  S:= RunSession([Memb], [pW.DbLib], '{"project":' + Other + ',"platform":"Win64"}', Fx.Work);
  try
    var C: TJSONObject:= CtxFor(S, Memb);
    pRec.Add(ID_CLI_BEATS, EndsCI(Member(C, 'project'), '\other\Other.dproj') and (Member(C, 'platform') = 'Win64'), CtxText(C));
  finally
    S.Frames.Free;
  end;
end;

procedure TDLT170baLspFileContextGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var W: TWorld;
  W.Fx:= TC4Fx.Create('t170bafilectx');
  SetEnvironmentVariable(ENV_DEFAULTS, PChar(W.Fx.P('no-defaults.json')));
  SetEnvironmentVariable(ENV_REINDEX, PChar(GetEnvironmentVariable('ComSpec')));
  try
    W.R:= W.Fx.P('repo');
    W.DbApp:= W.R + '\app\_D-RAG\App.sqlite';
    W.DbLib:= W.Fx.P('library-Win64.sqlite');
    BuildRepo(W);
    FRec.Add(ID_SETUP, TFile.Exists(W.DbApp) and TFile.Exists(W.DbLib) and TFile.Exists(W.Fx.P('many\First\_D-RAG\First.sqlite')));
    CheckMember(FRec, W);
    CheckPlatforms(FRec, W);
    CheckDpr(FRec, W);
    CheckWorktreeAndMany(FRec, W);
    CheckUnknown(FRec, W);
  finally
    SetEnvironmentVariable(ENV_DEFAULTS, nil);
    SetEnvironmentVariable(ENV_REINDEX, nil);
    W.Fx.Free;
  end;
end;

procedure TDLT170baLspFileContextGuardTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLT170baLspFileContextGuardTest.T1LspFileContextCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1LspFileContextCheck', [ID_SETUP, ID_MEMB_PROJ, ID_MEMB_PLAT, ID_MEMB_NONE, ID_NEAR, ID_PC_DB,
    'DPLAT Both: platform Win32, no notice about it', 'DPLAT Only32: platform Win32, no notice about it', 'DPLAT Tp3: platform Win32, no notice about it',
    'DPLAT Tp1: platform Win32, no notice about it', 'DPLAT Marked: platform Win32, no notice about it', 'DPLAT Marked64: platform Win64, no notice about it',
    ID_DPR_CTX, ID_DPR_DPROJ, ID_DPR_BARE, ID_WT, ID_MANY_FIRST, ID_MANY_MSG, ID_MANY_NOTICE, ID_UNK_PL_ONCE, ID_UNK_PR_ONCE, ID_UNK_INFO,
    ID_UNK_PL_TODO, ID_UNK_PR_TODO, ID_UNK_LEVEL, ID_PC_SECOND, ID_CLI_PLAT, ID_CLI_PROJ, ID_CLI_BEATS]);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT170baLspFileContextGuardTest);

end.
