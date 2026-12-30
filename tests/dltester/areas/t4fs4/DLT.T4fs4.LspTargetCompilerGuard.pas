unit DLT.T4fs4.LspTargetCompilerGuard;

/// <summary>Twin of run_lsp_target_compiler_guard.ps1 (1.38 lane LSP-TARGET): the LSP gates its lint diagnostics by the file's TARGET COMPILER,
/// resolved as the CLI does: --target-compiler at startup > lint config target_compiler > project context targetCompiler (client
/// initializationOptions / draglint.setContext, else .dlcontext.json) > 37. Probe rule: is-not-operator (modernize, needs compiler 37, asked for
/// in the config), published at 37 and NOT at 10.3. DEF default publishes it; INIT 10.3 drops it (13 keeps it); SET draglint.setContext re-publishes
/// without it; CTX .dlcontext.json 10.3 drops it; CFG drag-lint-lint.json 10.3 drops it and beats the client's 13; START --target-compiler 10.3
/// drops it and 13 beats the client's 10.3; BAD an invalid target is named (notice + showMessage once) and the default 37 applies.</summary>
/// <remarks>14 tests, 1:1 with the runner's Check lines. 11 scripted `lsp --db` sessions (stdin from a file); DRAGLINT_CONTEXT_DEFAULTS points at a
/// missing scratch file. Category t4fs4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lsp_target_compiler_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs4')]
  TDLT4fs4LspTargetCompilerGuardTest = class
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
    procedure T1LspTargetCompilerGuardCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.IOUtils,
  DLT.T4f.Common,
  DLT.T4fs2.Common,
  DLT.T4fs4.Common;

const
  ID_SETUP = 'SETUP: fixture index built';
  ID_DEF = 'DEF (PC): is-not-operator published at 37';
  ID_INIT1 = 'INIT: 10.3 drops is-not-operator';
  ID_INIT2 = 'INIT (PC): 13 keeps is-not-operator';
  ID_SET1 = 'SET: re-published (2 publishes)';
  ID_SET2 = 'SET: last publish has no is-not-operator';
  ID_CTX = 'CTX: 10.3 from L.dlcontext.json drops is-not-operator';
  ID_CFG1 = 'CFG: config 10.3 drops is-not-operator';
  ID_CFG2 = 'CFG: config 10.3 beats the client''s 13';
  ID_START1 = 'START: --target-compiler 10.3 drops is-not-operator';
  ID_START2 = 'START: --target-compiler 13 beats the client''s 10.3';
  ID_BAD1 = 'BAD (PC): is-not-operator published at the default 37';
  ID_BAD2 = 'BAD: draglint/context notice names the target';
  ID_BAD3 = 'BAD: showMessage names the target, once';
  ID_SHUT = 99;
  ID_SET = 5;
  UNIT_SRC = '''
    unit uT;
    interface
    procedure Probe(X: TObject);
    implementation
    procedure Probe(X: TObject);
    begin
      if not (X is TObject) then
        Exit;
    end;
    end.
    ''';

type
  TSess = record
    IsNot: Integer;
    Pubs: Integer;
    Notices: TArray<string>;
    Messages: TArray<string>;
  end;

/// <summary>The runners' Session: open pFile (optionally with initializationOptions / extra frames / start args); the is-not-operator count of the
/// LAST publishDiagnostics for the file (-1 when none), the publish count, the draglint/context notices and the showMessages.</summary>
function Session(pFx: TC4Fx; const pDb, pFile, pInitOptions, pExtraFrames: string; const pStartArgs: array of string): TSess;
begin
  var U: string:= TS4.Uri(pFile);
  var Init: string:= '{"processId":null,"rootUri":null,"capabilities":{}' + (if pInitOptions <> '' then ',"initializationOptions":' + pInitOptions else '') + '}';
  var Stdin: string:= TT4fRpc.Frame(TT4fRpc.Msg(1, 'initialize', Init)) + TT4fRpc.Frame(TT4fRpc.Msg(0, 'initialized', '{}')) +
    TS4.Open(U, TFile.ReadAllText(pFile)) + pExtraFrames + TS4.Tail(ID_SHUT);
  var A: TArray<string>:= ['--db', TT4fDb.Guard(pDb)];
  for var S: string in pStartArgs do
    A:= A + [S];
  var R: TT4fRpcResult:= TS4.Lsp(pFx, A, Stdin);
  try
    Result.Pubs:= 0;
    Result.IsNot:= -1;
    Result.Notices:= nil;
    Result.Messages:= nil;
    for var N: TJSONObject in R.Notifications('textDocument/publishDiagnostics') do
      if N.GetValue<string>('params.uri', '') = U then
      begin
        Inc(Result.Pubs);
        Result.IsNot:= 0;
        var Ds: TJSONArray:= N.GetValue<TJSONArray>('params.diagnostics', nil);
        if Ds <> nil then
          for var D: TJSONValue in Ds do
            if D.GetValue<string>('code', '') = 'is-not-operator' then
              Inc(Result.IsNot);
      end;
    for var N: TJSONObject in R.Notifications('draglint/context') do
      Result.Notices:= Result.Notices + [N.GetValue<string>('params.notice', '')];
    for var N: TJSONObject in R.Notifications('window/showMessage') do
      Result.Messages:= Result.Messages + [N.GetValue<string>('params.message', '')];
  finally
    R.Free;
  end;
end;

/// <summary>Count of strings matching pPattern, and all of them joined with ' | '.</summary>
function CountMatch(const pItems: TArray<string>; const pA, pB: string): Integer;
begin
  Result:= 0;
  for var S: string in pItems do
    if TS2.Rx(S, pA) and ((pB = '') or TS2.Rx(S, pB)) then
      Inc(Result);
end;

procedure TDLT4fs4LspTargetCompilerGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs4tc');
  TS4.SetEnv('DRAGLINT_CONTEXT_DEFAULTS', Fx.P('no-defaults.json'));
  try
    for var D: string in ['loose', 'cfg', 'L'] do
      Fx.Put(D + '\uT.pas', UNIT_SRC);
    { is-not-operator is OFF by default since 2.13: every folder asks for it, so its absence is the work of the target }
    for var D: string in ['loose', 'L'] do Fx.Put(D + '\drag-lint-lint.json', '{ "enabled": ["is-not-operator"] }');
    Fx.Put('cfg\drag-lint-lint.json', '{ "target_compiler": "10.3", "enabled": ["is-not-operator"] }');
    Fx.Put('L\L.dpr', 'program L;'#10'uses uT;'#10'begin'#10'end.'#10);
    Fx.Put('L\L.dlcontext.json', '{"schema":1,"project":"' + TS4.JPath(Fx.P('L\L.dpr')) + '","platform":"Win64","config":"Debug","targetCompiler":"10.3","source":{"file":"' +
      TS4.JPath(Fx.P('L\L.dpr')) + '","sha1":""}}');
    var Db: string:= Fx.P('fixture.sqlite');
    TS2.Index(Fx, Fx.P('loose'), Db);
    FRec.Add(ID_SETUP, TFile.Exists(Db));
    var Loose: string:= Fx.P('loose\uT.pas');
    var S: TSess:= Session(Fx, Db, Loose, '', '', []);
    FRec.Add(ID_DEF, S.IsNot = 1, 'count=' + IntToStr(S.IsNot));
    S:= Session(Fx, Db, Loose, '{"targetCompiler":"10.3"}', '', []);
    FRec.Add(ID_INIT1, S.IsNot = 0, 'count=' + IntToStr(S.IsNot));
    S:= Session(Fx, Db, Loose, '{"targetCompiler":"13"}', '', []);
    FRec.Add(ID_INIT2, S.IsNot = 1, 'count=' + IntToStr(S.IsNot));
    S:= Session(Fx, Db, Loose, '', TT4fRpc.Frame(TT4fRpc.Msg(ID_SET, 'workspace/executeCommand', '{"command":"draglint.setContext","arguments":[{"targetCompiler":"10.3"}]}')), []);
    FRec.Add(ID_SET1, S.Pubs >= 2, 'pubs=' + IntToStr(S.Pubs));
    FRec.Add(ID_SET2, S.IsNot = 0, 'count=' + IntToStr(S.IsNot));
    S:= Session(Fx, Db, Fx.P('L\uT.pas'), '', '', []);
    FRec.Add(ID_CTX, S.IsNot = 0, 'count=' + IntToStr(S.IsNot));
    S:= Session(Fx, Db, Fx.P('cfg\uT.pas'), '', '', []);
    FRec.Add(ID_CFG1, S.IsNot = 0, 'count=' + IntToStr(S.IsNot));
    S:= Session(Fx, Db, Fx.P('cfg\uT.pas'), '{"targetCompiler":"13"}', '', []);
    FRec.Add(ID_CFG2, S.IsNot = 0, 'count=' + IntToStr(S.IsNot));
    S:= Session(Fx, Db, Loose, '', '', ['--target-compiler', '10.3']);
    FRec.Add(ID_START1, S.IsNot = 0, 'count=' + IntToStr(S.IsNot));
    S:= Session(Fx, Db, Loose, '{"targetCompiler":"10.3"}', '', ['--target-compiler', '13']);
    FRec.Add(ID_START2, S.IsNot = 1, 'count=' + IntToStr(S.IsNot));
    S:= Session(Fx, Db, Loose, '{"targetCompiler":"Delphi99"}', '', []);
    FRec.Add(ID_BAD1, S.IsNot = 1, 'count=' + IntToStr(S.IsNot));
    FRec.Add(ID_BAD2, CountMatch(S.Notices, 'target', 'Delphi99') >= 1, string.Join(' | ', S.Notices));
    FRec.Add(ID_BAD3, CountMatch(S.Messages, 'Delphi99', '') = 1, string.Join(' | ', S.Messages));
  finally
    TS4.SetEnv('DRAGLINT_CONTEXT_DEFAULTS', '');
    Fx.Free;
  end;
end;

procedure TDLT4fs4LspTargetCompilerGuardTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLT4fs4LspTargetCompilerGuardTest.T1LspTargetCompilerGuardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1LspTargetCompilerGuardCheck', [ID_SETUP, ID_DEF, ID_INIT1, ID_INIT2, ID_SET1, ID_SET2, ID_CTX, ID_CFG1, ID_CFG2, ID_START1, ID_START2,
    ID_BAD1, ID_BAD2, ID_BAD3]);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4fs4LspTargetCompilerGuardTest);

end.