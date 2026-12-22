unit DLT.V220aidesc2.Describe;

/// <summary>The AI description layer without a model or a network: a fake IAiTransport answers canned JSON.</summary>
/// <remarks>The bundle is hand-made (facts.json, index.html, meta.json) so no Graphviz is needed. Category v220aidesc2.</remarks>

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  DRagLint.Ai.Credentials,
  DRagLint.Ai.Describe;

type
  /// <summary>Counts calls and answers what the test says.</summary>
  TFakeTransport = class(TInterfacedObject, IAiTransport)
  public
    Calls  : Integer;
    Last   : TAiRequest;
    Status : Integer;
    Body   : string;
    Error  : string;
    /// <summary>Answers with a chat completion carrying pContent.</summary>
    constructor Create(const pContent: string);
    /// <inheritdoc/>
    function Post(const pRequest: TAiRequest): TAiResponse;
  end;

  /// <summary>The validator, the settings, the privacy guard and the credential layer.</summary>
  [TestFixture]
  [Category('v220aidesc2')]
  TDLV220AiPureTest = class
  public
    /// <summary>A cited answer passes; folded to ASCII.</summary>
    [Test] procedure ValidAnswerPasses;
    /// <summary>Empty, too long, uncited, unknown id and an uncited sentence with a number or a name are each rejected.</summary>
    [Test] procedure BadAnswersAreRejected;
    /// <summary>Fresh settings are off, local, relative; settings.json is read; the kill switch wins.</summary>
    [Test] procedure SettingsDefaultOff;
    /// <summary>The request carries the facts and the fixed prompt only; sendPaths trims locations.</summary>
    [Test] procedure RequestBodyIsFactsOnly;
    /// <summary>The guard finds a planted absolute path (positive control) and passes the clean request.</summary>
    [Test] procedure PrivacyGuardHasAPositiveControl;
    /// <summary>Lookup order store, env, none; a stored secret never reaches settings, a request body or a message.</summary>
    [Test] procedure CredentialLookupOrderAndNoLeak;
    /// <summary>ai-credential set/status/clear on a memory store; the secret is in no output line.</summary>
    [Test] procedure CredentialVerbNeverEchoesTheSecret;
    /// <summary>One CredWrite / CredRead / CredDelete round trip on a unique target (skipped when the store is not reachable).</summary>
    [Test] procedure WindowsCredentialManagerRoundTrip;
  end;

  /// <summary>DescribeBundle with a fake transport.</summary>
  [TestFixture]
  [Category('v220aidesc2')]
  TDLV220AiBundleTest = class
  strict private
    FDir: string;
    FOut: TArray<string>;
    FErr: TArray<string>;
    function Ctx(pEnabled: Boolean; const pTransport: IAiTransport; const pStore: IAiCredentialStore = nil): TAiDescribeContext;
    function Run(const pCtx: TAiDescribeContext; pDry: Boolean = False): Integer;
    function Joined: string;
  public
    /// <summary>Makes the hand-written bundle.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes it.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Off by default: exit 2 naming the setting, zero transport calls, nothing written.</summary>
    [Test] procedure OffByDefaultWritesNothing;
    /// <summary>A good answer writes the labelled file, the HTML box and meta.json; the request holds the facts only.</summary>
    [Test] procedure GoodAnswerIsLabelledEverywhere;
    /// <summary>Uncited, unknown id, empty, too long, HTTP 401 / 429 / 500 and a timeout: exit 1, nothing written.</summary>
    [Test] procedure RejectedAndFailedAnswersWriteNothing;
    /// <summary>A remote endpoint without allowRemote is refused before the transport is touched.</summary>
    [Test] procedure RemoteNeedsAllowRemote;
    /// <summary>A remote endpoint without a credential is a clear refusal; with one, it is sent as the bearer key and leaks nowhere.</summary>
    [Test] procedure MissingCredentialIsAClearRefusal;
    /// <summary>--dry-run prints the destination and body, Bearer ***, sends nothing and writes nothing.</summary>
    [Test] procedure DryRunSendsAndWritesNothing;
    /// <summary>Describing twice leaves one box and one aiDescription; compare of two bundles ignores description.ai.md.</summary>
    [Test] procedure SecondRunReplacesAndCompareIgnores;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.StrUtils,
  Winapi.Windows,
  DLT.WorkDir,
  DLT.Process,
  DLT.Paths,
  DRagLint.Ai.Verbs,
  DRagLint.Charts.Facts;

const
  FACTS = '{'#10'  "schema": "dl-chart-facts/2",'#10'  "question": "who-calls",'#10'  "target": {"id": "n0", "qname": "A.Leaf"},'#10 +
    '  "engine": "2.2.0",'#10'  "index": {"fingerprint": "f1", "stale": false},'#10'  "params": {"depth": 3, "cap": 16},'#10 +
    '  "counts": {"nodes": 3, "edges": 3, "shown": 3, "hidden": 0},'#10'  "nodes": ['#10 +
    '    {"id": "n0", "qname": "A.Leaf", "kind": "procedure", "unit": "A", "file": "src/A.pas", "line": 6, "hop": 0},'#10 +
    '    {"id": "n1", "qname": "B.Top", "kind": "procedure", "unit": "B", "file": "src/B.pas", "line": 8, "hop": 1},'#10 +
    '    {"id": "n2", "qname": "A.Mid", "kind": "procedure", "unit": "A", "file": "src/A.pas", "line": 11, "hop": 1}'#10'  ],'#10 +
    '  "edges": ['#10'    {"from": "n2", "to": "n0", "kind": "calls", "grade": "resolved"},'#10 +
    '    {"from": "n1", "to": "n2", "kind": "calls", "grade": "resolved"}'#10'  ],'#10'  "notes": [],'#10'  "refusal": null'#10'}'#10;
  GOOD = 'A.Leaf is called by B.Top [n1] and A.Mid [n2]. B.Top also calls A.Mid [n1,n2].';
  META = '{'#13#10'  "viewer": 1,'#13#10'  "question": "who-calls"'#13#10'}'#13#10;
  PAGE = '<html><body><h1>chart</h1></body></html>';
  SECRET = 'sk-test-SECRET-0123456789';

constructor TFakeTransport.Create(const pContent: string);
begin
  inherited Create;
  Status:= 200;
  var Msg:= TJSONObject.Create;
  var Choice:= TJSONObject.Create;
  var Choices:= TJSONArray.Create;
  var Root:= TJSONObject.Create;
  try
    Msg.AddPair('role', 'assistant').AddPair('content', pContent);
    Choice.AddPair('message', Msg);
    Choices.AddElement(Choice);
    Root.AddPair('model', 'fake-model').AddPair('choices', Choices);
    Body:= Root.ToJSON;
  finally
    Root.Free;
  end;
end;

function TFakeTransport.Post(const pRequest: TAiRequest): TAiResponse;
begin
  Inc(Calls);
  Last:= pRequest;
  Result:= Default(TAiResponse);
  Result.Status:= Status;
  Result.Body:= Body;
  Result.Error:= Error;
end;

function Settings(pEnabled: Boolean; const pEndpoint: string = AI_DEFAULT_ENDPOINT): TAiDescribeSettings;
begin
  Result:= DefaultAiDescribeSettings;
  Result.Enabled:= pEnabled;
  Result.Model:= 'fake-model';
  Result.Endpoint:= pEndpoint;
end;

{ TDLV220AiPureTest }

procedure TDLV220AiPureTest.ValidAnswerPasses;
begin
  var V:= ValidateDescription(GOOD, FACTS);
  Assert.IsTrue(V.Ok, V.Reason);
  Assert.AreEqual(GOOD, V.Text);
  var Fancy:= ValidateDescription('A.Leaf is called by B.Top ' + #$2014 + ' not by A.Mid [n1].', FACTS);
  Assert.IsTrue(Fancy.Ok, Fancy.Reason);
  Assert.IsFalse(Fancy.Text.Contains(#$2014), 'the dash is folded to ASCII');
end;

procedure TDLV220AiPureTest.BadAnswersAreRejected;
begin
  Assert.IsFalse(ValidateDescription('', FACTS).Ok, 'empty');
  Assert.IsFalse(ValidateDescription('   ', FACTS).Ok, 'blank');
  Assert.IsFalse(ValidateDescription('A.Leaf has callers.', FACTS).Ok, 'no citation at all');
  Assert.IsFalse(ValidateDescription('A.Leaf is called by B.Top [n9].', FACTS).Ok, 'unknown id');
  Assert.IsFalse(ValidateDescription('A.Leaf is called by B.Top [n1]. It has 3 callers.', FACTS).Ok, 'uncited sentence with a digit');
  Assert.IsFalse(ValidateDescription('A.Leaf is called by B.Top [n1]. A.Mid matters.', FACTS).Ok, 'uncited sentence naming a node');
  var Long:= 'A.Leaf is called [n0]' + DupeString(' word', AI_MAX_WORDS) + '.';
  Assert.IsFalse(ValidateDescription(Long, FACTS).Ok, 'too long');
  // control: a sentence without a number or a name needs no citation
  Assert.IsTrue(ValidateDescription('A.Leaf is called by B.Top [n1]. Nothing else is shown.', FACTS).Ok, 'control');
end;

procedure TDLV220AiPureTest.SettingsDefaultOff;
begin
  var D:= DefaultAiDescribeSettings;
  Assert.IsFalse(D.Enabled, 'off by default');
  Assert.AreEqual('http://localhost:11434/v1', D.Endpoint);
  Assert.AreEqual('DRAGLINT_AI_KEY', D.ApiKeyEnv);
  Assert.IsTrue(D.SendPaths = aspRelative);
  Assert.IsTrue(AiDescribeRefusal(D).Contains('aiDescribe'), 'the refusal names the setting');
  var Dir:= TDLWorkDir.New('v220aidesc2-settings');
  try
    var Path:= TPath.Combine(Dir, 'settings.json');
    TFile.WriteAllText(Path, '{"dot": "x", "aiDescribe": {"enabled": true, "model": "m1", "sendPaths": "basename", "maxTokens": 99, "allowRemote": true, "endpoint": "https://api.example.com/v1"}}', TEncoding.UTF8);
    var Err: string;
    var S:= LoadAiDescribeSettings(Path, Err);
    Assert.AreEqual('', Err);
    Assert.IsTrue(S.Enabled and S.AllowRemote and (S.Model = 'm1') and (S.MaxTokens = 99) and (S.SendPaths = aspBasename));
    Assert.AreEqual('', AiDescribeRefusal(S));
    var Missing:= LoadAiDescribeSettings(TPath.Combine(Dir, 'none.json'), Err);
    Assert.IsFalse(Missing.Enabled, 'no file: the defaults');
    TFile.WriteAllText(Path, '{"aiDescribe": {"enabled": true,', TEncoding.UTF8);
    LoadAiDescribeSettings(Path, Err);
    Assert.AreNotEqual('', Err, 'a broken settings.json is reported');
  finally
    TDLWorkDir.Drop(Dir);
  end;
  var Old:= GetEnvironmentVariable(AI_KILL_SWITCH_ENV);
  SetEnvironmentVariable(PChar(AI_KILL_SWITCH_ENV), '0');
  try
    var On:= Settings(True);
    Assert.IsTrue(AiDescribeRefusal(On).Contains('policy'), 'the kill switch wins over enabled');
  finally
    SetEnvironmentVariable(PChar(AI_KILL_SWITCH_ENV), if Old = '' then nil else PChar(Old));
  end;
end;

procedure TDLV220AiPureTest.RequestBodyIsFactsOnly;
begin
  var R:= BuildDescribeRequest(Settings(True), FACTS);
  Assert.AreEqual('http://localhost:11434/v1/chat/completions', R.Url);
  Assert.IsTrue(R.Body.Contains('A.Leaf') and R.Body.Contains('src/A.pas'), 'the packet is in the body');
  Assert.IsTrue(R.Body.Contains('dl-describe-prompt/1') and R.Body.Contains('"temperature":0') and R.Body.Contains('"stream":false'));
  Assert.IsFalse(R.Body.Contains('begin') or R.Body.Contains('implementation'), 'no source text');
  var S:= Settings(True);
  S.SendPaths:= aspBasename;
  var Base:= BuildDescribeRequest(S, FACTS);
  Assert.IsFalse(Base.Body.Contains('src/A.pas'), 'basename drops the folder');
  Assert.IsTrue(Base.Body.Contains('A.pas'));
  S.SendPaths:= aspNone;
  var None:= BuildDescribeRequest(S, FACTS);
  Assert.IsFalse(None.Body.Contains('A.pas') or None.Body.Contains('\"line\"'), 'none drops file and line');
  Assert.IsTrue(None.Body.Contains('A.Leaf'));
end;

procedure TDLV220AiPureTest.PrivacyGuardHasAPositiveControl;
begin
  Assert.IsTrue(Length(PrivacyLeaks(BuildDescribeRequest(Settings(True), FACTS).Body)) = 0, 'a clean request');
  var Planted:= FACTS.Replace('"src/A.pas"', '"C:\\Users\\someone\\proj\\A.pas"');
  Assert.IsTrue(Length(PrivacyLeaks(BuildDescribeRequest(Settings(True), Planted).Body)) > 0, 'control: a planted absolute path is found');
  Assert.IsTrue(Length(PrivacyLeaks('{"x": "\\\\server\\share"}')) > 0, 'control: a UNC path is found');
  var User:= Trim(GetEnvironmentVariable('USERNAME'));
  if Length(User) >= 3 then
    Assert.IsTrue(Length(PrivacyLeaks('{"q": "owner ' + User + ' here"}')) > 0, 'control: the user name is found');
end;

procedure TDLV220AiPureTest.CredentialLookupOrderAndNoLeak;
begin
  var Target:= AiCredentialTarget(AI_INTEGRATION_DESCRIBE, 'http://LocalHost:11434/v1');
  Assert.AreEqual('drag-lint/ai/describe/localhost', Target);
  var Store: IAiCredentialStore:= TAiMemoryCredentialStore.Create;
  var Src: TAiSecretSource;
  var Env:= 'DLT_V220_AI_ENV';
  SetEnvironmentVariable(PChar(Env), PChar('env-secret'));
  try
    Assert.AreEqual('env-secret', ResolveAiSecret(Store, Target, Env, Src));
    Assert.IsTrue(Src = assEnv, 'the env var is the fallback');
    Store.Put(Target, SECRET);
    Assert.AreEqual(SECRET, ResolveAiSecret(Store, Target, Env, Src));
    Assert.IsTrue(Src = assStore, 'the store comes first');
    Assert.IsTrue(Store.Delete(Target) and not Store.Exists(Target));
    SetEnvironmentVariable(PChar(Env), nil);
    Assert.AreEqual('', ResolveAiSecret(Store, Target, Env, Src));
    Assert.IsTrue(Src = assNone);
  finally
    SetEnvironmentVariable(PChar(Env), nil);
  end;
  // the request never holds the key: the key is a header, not a body field
  Store.Put(Target, SECRET);
  var Body:= BuildDescribeRequest(Settings(True), FACTS).Body;
  Assert.IsFalse(Body.Contains(SECRET), 'the key is not in the body');
  Assert.IsTrue(Body.Contains('A.Leaf') and (Body + SECRET).Contains(SECRET), 'control: the leak check can see the secret');
end;

procedure TDLV220AiPureTest.CredentialVerbNeverEchoesTheSecret;
begin
  var Lines: TArray<string>:= [];
  var Sink: TProc<string>:=
    procedure(pLine: string)
    begin
      Lines:= Lines + [pLine];
    end;
  var Store: IAiCredentialStore:= TAiMemoryCredentialStore.Create;
  var Args: TArray<string>:= ['--integration', 'describe', '--endpoint', 'https://api.example.com/v1'];
  var Reader: TFunc<string>:=
    function: string
    begin
      Result:= SECRET;
    end;
  Assert.AreEqual(0, RunAiCredential(['set'] + Args, Store, Reader, Sink, Sink));
  Assert.IsTrue(Store.Exists('drag-lint/ai/describe/api.example.com'), 'stored under the endpoint host');
  Assert.AreEqual(0, RunAiCredential(['status'] + Args, Store, Reader, Sink, Sink));
  Assert.AreEqual(0, RunAiCredential(['clear'] + Args, Store, Reader, Sink, Sink));
  Assert.AreEqual(1, RunAiCredential(['status'] + Args, Store, Reader, Sink, Sink), 'nothing stored any more');
  Assert.AreEqual(2, RunAiCredential(['set', '--integration', 'nope'], Store, Reader, Sink, Sink), 'unknown integration');
  Assert.IsTrue(Length(Lines) >= 4);
  Assert.IsFalse(string.Join(#10, Lines).Contains(SECRET), 'no output line holds the secret');
  Assert.IsTrue((string.Join(#10, Lines) + SECRET).Contains(SECRET), 'control: the leak check can see it');
end;

procedure TDLV220AiPureTest.WindowsCredentialManagerRoundTrip;
begin
  var Store: IAiCredentialStore:= TAiWinCredentialStore.Create;
  var Target:= 'drag-lint/ai/test/' + TGUID.NewGuid.ToString;
  try
    try
      Store.Put(Target, SECRET);
    except
      on E: EAiCredential do
      begin
        Assert.Pass('SKIP: Credential Manager not reachable: ' + E.Message);
        Exit;
      end;
    end;
    Assert.IsTrue(Store.Exists(Target));
    Assert.AreEqual(SECRET, Store.Get(Target));
    Assert.IsTrue(Store.Delete(Target));
    Assert.IsFalse(Store.Exists(Target));
    Assert.AreEqual('', Store.Get(Target));
  finally
    Store.Delete(Target);
  end;
end;

{ TDLV220AiBundleTest }

procedure TDLV220AiBundleTest.Setup;
begin
  FDir:= TDLWorkDir.New('v220aidesc2-bundle');
  TFile.WriteAllText(TPath.Combine(FDir, 'facts.json'), FACTS, TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(FDir, 'index.html'), PAGE, TEncoding.UTF8);
  TFile.WriteAllText(TPath.Combine(FDir, 'meta.json'), META, TEncoding.ASCII);
  FOut:= nil;
  FErr:= nil;
end;

procedure TDLV220AiBundleTest.TearDown;
begin
  TDLWorkDir.Drop(FDir);
end;

function TDLV220AiBundleTest.Ctx(pEnabled: Boolean; const pTransport: IAiTransport; const pStore: IAiCredentialStore): TAiDescribeContext;
begin
  Result.Settings:= Settings(pEnabled);
  Result.Transport:= pTransport;
  Result.Store:= pStore;
  if Result.Store = nil then
    Result.Store:= TAiMemoryCredentialStore.Create;
end;

function TDLV220AiBundleTest.Run(const pCtx: TAiDescribeContext; pDry: Boolean): Integer;
begin
  FOut:= nil;
  FErr:= nil;
  Result:= DescribeBundle(FDir, pCtx, pDry,
    procedure(pLine: string)
    begin
      FOut:= FOut + [pLine];
    end,
    procedure(pLine: string)
    begin
      FErr:= FErr + [pLine];
    end);
end;

function TDLV220AiBundleTest.Joined: string;
begin
  Result:= string.Join(#10, FOut + FErr);
end;

procedure TDLV220AiBundleTest.OffByDefaultWritesNothing;
begin
  var T:= TFakeTransport.Create(GOOD);
  var Ti: IAiTransport:= T;
  Assert.AreEqual(AI_EXIT_SETUP, Run(Ctx(False, Ti)));
  Assert.AreEqual(0, T.Calls, 'no transport call when off');
  Assert.IsTrue(Joined.Contains('aiDescribe'), 'the refusal names the setting: ' + Joined);
  Assert.IsFalse(TFile.Exists(TPath.Combine(FDir, AI_DESCRIPTION_MD)), 'nothing written');
  Assert.AreEqual(PAGE, TFile.ReadAllText(TPath.Combine(FDir, 'index.html'), TEncoding.UTF8));
  Assert.AreEqual(META, TFile.ReadAllText(TPath.Combine(FDir, 'meta.json'), TEncoding.ASCII));
  // control: the same call with the layer on does call the transport
  Assert.AreEqual(AI_EXIT_OK, Run(Ctx(True, Ti)));
  Assert.AreEqual(1, T.Calls, 'control: on = one call');
end;

procedure TDLV220AiBundleTest.GoodAnswerIsLabelledEverywhere;
begin
  var T:= TFakeTransport.Create(GOOD);
  var Ti: IAiTransport:= T;
  Assert.AreEqual(AI_EXIT_OK, Run(Ctx(True, Ti)), Joined);
  Assert.AreEqual(1, T.Calls);
  Assert.IsTrue(T.Last.Body.Contains('A.Leaf') and T.Last.Body.Contains('"role":"system"'), 'facts + prompt');
  Assert.IsFalse(T.Last.Body.Contains(FDir.Replace('\', '\\')) or T.Last.Body.Contains(FDir), 'no bundle path in the request');
  var Md:= TFile.ReadAllText(TPath.Combine(FDir, AI_DESCRIPTION_MD), TEncoding.ASCII);
  Assert.IsTrue(Md.StartsWith('AI-written description -- fake-model via localhost, '), 'label first line: ' + Md);
  Assert.IsTrue(Md.Contains('prompt dl-describe-prompt/1. Not verified by drag-lint; the chart is the fact.'));
  Assert.IsTrue(Md.Contains(GOOD));
  var Sha:= Copy(FactsSha256(FACTS), 1, 12);
  Assert.IsTrue(Md.Contains('facts ' + Sha), 'the label carries the facts sha');
  var Html:= TFile.ReadAllText(TPath.Combine(FDir, 'index.html'), TEncoding.UTF8);
  Assert.IsTrue(Html.Contains('AI-written') and Html.Contains('background:#eeeeee') and Html.Contains('B.pas:8'), 'the HTML box: ' + Html);
  Assert.IsTrue(Html.StartsWith('<html><body><h1>chart</h1>'), 'the chart part is untouched');
  var Meta:= TFile.ReadAllText(TPath.Combine(FDir, 'meta.json'), TEncoding.ASCII);
  var J:= TJSONObject.ParseJSONValue(Meta);
  try
    Assert.IsNotNull(J, 'meta.json is still JSON: ' + Meta);
    var Ai:= (J as TJSONObject).GetValue<TJSONObject>('aiDescription');
    Assert.AreEqual('fake-model', Ai.GetValue<string>('model'));
    Assert.AreEqual('localhost', Ai.GetValue<string>('endpointHost'));
    Assert.AreEqual('dl-describe-prompt/1', Ai.GetValue<string>('promptVersion'));
    Assert.AreEqual(FactsSha256(FACTS), Ai.GetValue<string>('factsSha256'));
    Assert.AreEqual('who-calls', (J as TJSONObject).GetValue<string>('question'), 'the old keys stay');
  finally
    J.Free;
  end;
end;

procedure TDLV220AiBundleTest.RejectedAndFailedAnswersWriteNothing;
begin
  var Cases: TArray<TArray<string>>:= [['uncited', 'A.Leaf has callers.'], ['unknown id', 'A.Leaf is called [n9].'], ['empty', ''],
    ['too long', 'A.Leaf is called [n0]' + DupeString(' word', 130) + '.']];
  for var C in Cases do
  begin
    var T:= TFakeTransport.Create(C[1]);
    var Ti: IAiTransport:= T;
    Assert.AreEqual(AI_EXIT_FAILED, Run(Ctx(True, Ti)), C[0]);
    Assert.IsFalse(TFile.Exists(TPath.Combine(FDir, AI_DESCRIPTION_MD)), C[0] + ': nothing written');
  end;
  for var St in [401, 429, 500] do
  begin
    var T:= TFakeTransport.Create(GOOD);
    T.Status:= St;
    var Ti: IAiTransport:= T;
    Assert.AreEqual(AI_EXIT_FAILED, Run(Ctx(True, Ti)), 'HTTP ' + St.ToString);
    Assert.IsTrue(Joined.Contains(St.ToString), 'the status is named');
    Assert.IsFalse(TFile.Exists(TPath.Combine(FDir, AI_DESCRIPTION_MD)));
  end;
  var Slow:= TFakeTransport.Create(GOOD);
  Slow.Status:= 0;
  Slow.Error:= 'timeout';
  var Si: IAiTransport:= Slow;
  Assert.AreEqual(AI_EXIT_FAILED, Run(Ctx(True, Si)), 'timeout');
  Assert.IsFalse(TFile.Exists(TPath.Combine(FDir, AI_DESCRIPTION_MD)));
  Assert.AreEqual(META, TFile.ReadAllText(TPath.Combine(FDir, 'meta.json'), TEncoding.ASCII), 'meta.json untouched');
end;

procedure TDLV220AiBundleTest.RemoteNeedsAllowRemote;
begin
  var T:= TFakeTransport.Create(GOOD);
  var Ti: IAiTransport:= T;
  var C:= Ctx(True, Ti);
  C.Settings.Endpoint:= 'https://api.example.com/v1';
  Assert.AreEqual(AI_EXIT_SETUP, Run(C));
  Assert.AreEqual(0, T.Calls, 'refused before any connect');
  Assert.IsTrue(Joined.Contains('allowRemote'), Joined);
end;

procedure TDLV220AiBundleTest.MissingCredentialIsAClearRefusal;
begin
  var T:= TFakeTransport.Create(GOOD);
  var Ti: IAiTransport:= T;
  var Store: IAiCredentialStore:= TAiMemoryCredentialStore.Create;
  var C:= Ctx(True, Ti, Store);
  C.Settings.Endpoint:= 'https://api.example.com/v1';
  C.Settings.AllowRemote:= True;
  C.Settings.ApiKeyEnv:= 'DLT_V220_NO_SUCH_ENV';
  Assert.AreEqual(AI_EXIT_SETUP, Run(C));
  Assert.AreEqual(0, T.Calls);
  Assert.IsTrue(Joined.Contains('ai-credential set') and Joined.Contains('api.example.com'), 'names the fix: ' + Joined);
  Store.Put('drag-lint/ai/describe/api.example.com', SECRET);
  Assert.AreEqual(AI_EXIT_OK, Run(C), Joined);
  Assert.AreEqual(SECRET, T.Last.ApiKey, 'the stored key is the bearer key');
  Assert.IsFalse(T.Last.Body.Contains(SECRET), 'never in the body');
  Assert.IsFalse(Joined.Contains(SECRET), 'never in a message');
  for var F in TDirectory.GetFiles(FDir) do
    Assert.IsFalse(TFile.ReadAllText(F, TEncoding.UTF8).Contains(SECRET), 'never in ' + ExtractFileName(F));
end;

procedure TDLV220AiBundleTest.DryRunSendsAndWritesNothing;
begin
  var T:= TFakeTransport.Create(GOOD);
  var Ti: IAiTransport:= T;
  var Store: IAiCredentialStore:= TAiMemoryCredentialStore.Create;
  Store.Put('drag-lint/ai/describe/localhost', SECRET);
  Assert.AreEqual(AI_EXIT_OK, Run(Ctx(True, Ti, Store), True), Joined);
  Assert.AreEqual(0, T.Calls, 'a dry run sends nothing');
  Assert.IsTrue(Joined.Contains('POST http://localhost:11434/v1/chat/completions'), Joined);
  Assert.IsTrue(Joined.Contains('Authorization: Bearer ***') and Joined.Contains('A.Leaf') and Joined.Contains('NEVER SENT'));
  Assert.IsFalse(Joined.Contains(SECRET), 'the key is masked');
  Assert.IsFalse(TFile.Exists(TPath.Combine(FDir, AI_DESCRIPTION_MD)), 'nothing written');
  // a dry run works while the layer is still off, and says a real run would be refused
  Assert.AreEqual(AI_EXIT_OK, Run(Ctx(False, Ti), True));
  Assert.IsTrue(Joined.Contains('a real run would be refused'));
  Assert.AreEqual(0, T.Calls);
end;

procedure TDLV220AiBundleTest.SecondRunReplacesAndCompareIgnores;
begin
  var T:= TFakeTransport.Create(GOOD);
  var Ti: IAiTransport:= T;
  Assert.AreEqual(AI_EXIT_OK, Run(Ctx(True, Ti)));
  Assert.AreEqual(AI_EXIT_OK, Run(Ctx(True, Ti)));
  var Html:= TFile.ReadAllText(TPath.Combine(FDir, 'index.html'), TEncoding.UTF8);
  Assert.IsTrue(Length(Html.Split(['dl:ai-description BEGIN'])) - 1 = 1, 'one box after two runs');
  var Meta:= TFile.ReadAllText(TPath.Combine(FDir, 'meta.json'), TEncoding.ASCII);
  Assert.IsTrue(Length(Meta.Split(['"aiDescription"'])) - 1 = 1, 'one aiDescription after two runs');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV220AiPureTest);
  TDUnitX.RegisterTestFixture(TDLV220AiBundleTest);

end.
