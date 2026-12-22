unit DLT.V220aidesc2.Endpoint;

/// <summary>The real System.Net transport and the real verbs against a loopback stub HTTP server in the test exe: no model, no
/// internet. The engine child process reads settings.json from a scratch APPDATA.</summary>
/// <remarks>ask needs Graphviz dot (DLT.DotExe); without it the ask tests report SKIP. Category v220aidesc2.</remarks>

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  IdContext,
  IdCustomHTTPServer,
  IdHTTPServer,
  DLT.T4e7.Common;

type
  /// <summary>One canned endpoint on 127.0.0.1 that records what it was sent.</summary>
  TStubEndpoint = class
  strict private
    FServer: TIdHTTPServer;
    FAnswer: string;
    FStatus: Integer;
    procedure OnGet(pContext: TIdContext; pRequest: TIdHTTPRequestInfo; pResponse: TIdHTTPResponseInfo);
  public
    Hits: Integer;
    Body: string;
    Path: string;
    Auth: string;
    ContentType: string;
    /// <summary>Starts on a free loopback port; answers a chat completion carrying pContent with HTTP pStatus.</summary>
    constructor Create(const pContent: string; pStatus: Integer);
    /// <summary>Stops the server.</summary>
    destructor Destroy; override;
    /// <summary>The base URL, http://127.0.0.1:port/v1.</summary>
    function Url: string;
  end;

  /// <summary>The endpoint path end to end.</summary>
  [TestFixture]
  [Category('v220aidesc2')]
  TDLV220AiEndpointTest = class
  strict private
    FFx: TT4e7Fx;
    FOldAppData: string;
    FDot: string;
    FOldDot: string;
    FBundle: string;
    procedure WriteSettings(const pUrl: string; pEnabled: Boolean);
    procedure MakeBundle(const pName: string);
  public
    /// <summary>Scratch APPDATA and a hand-made bundle.</summary>
    [Setup] procedure Setup;
    /// <summary>Restores the environment and deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>The real transport posts JSON to /chat/completions with the facts only; the engine verb writes the labelled files.</summary>
    [Test] procedure DescribeVerbReachesTheStubWithFactsOnly;
    /// <summary>The stub answers 401: exit 1, nothing written.</summary>
    [Test] procedure Http401IsRefused;
    /// <summary>ask --describe with the layer off: exit 2 naming aiDescribe, before any index is opened, nothing written.</summary>
    [Test] procedure AskDescribeIsOffByDefault;
    /// <summary>ask --describe-dry-run prints the request; meta.json carries the facts hash; ask --describe writes the labelled description; compare ignores it.</summary>
    [Test] procedure AskDescribeEndToEnd;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.JSON,
  Winapi.Windows,
  DLT.DotExe,
  DLT.T2c4.Common,
  DRagLint.Ai.Credentials,
  DRagLint.Ai.Describe,
  DRagLint.Charts.Facts;

const
  FACTS = '{'#10'  "schema": "dl-chart-facts/2",'#10'  "question": "who-calls",'#10'  "target": {"id": "n0", "qname": "A.Leaf"},'#10 +
    '  "counts": {"nodes": 2, "edges": 1, "shown": 2, "hidden": 0},'#10'  "nodes": ['#10 +
    '    {"id": "n0", "qname": "A.Leaf", "kind": "procedure", "unit": "A", "file": "A.pas", "line": 6, "hop": 0},'#10 +
    '    {"id": "n1", "qname": "B.Top", "kind": "procedure", "unit": "B", "file": "B.pas", "line": 8, "hop": 1}'#10'  ],'#10 +
    '  "edges": ['#10'    {"from": "n1", "to": "n0", "kind": "calls", "grade": "resolved"}'#10'  ],'#10'  "notes": [],'#10'  "refusal": null'#10'}'#10;
  CALLERS = 'A.Leaf is called by B.Top [n1].';
  DOT_ENV = 'DRAGLINT_DOT';
  APPDATA_ENV = 'APPDATA';
  UNIT_A = 'unit A;'#10'interface'#10'procedure Leaf;'#10'procedure Mid;'#10'implementation'#10'procedure Leaf;'#10'begin'#10'end;'#10 +
    'procedure Mid;'#10'begin'#10'  Leaf;'#10'end;'#10'end.'#10;
  UNIT_B = 'unit B;'#10'interface'#10'procedure Top;'#10'implementation'#10'uses A;'#10'procedure Top;'#10'begin'#10'  Mid;'#10 +
    '  Leaf;'#10'end;'#10'end.'#10;
  PROJECT = 'program P;'#10'uses A in ''A.pas'', B in ''B.pas'';'#10'begin'#10'  Top;'#10'end.'#10;
  HTTP_PORT_ALL = 0;

{ TStubEndpoint }

constructor TStubEndpoint.Create(const pContent: string; pStatus: Integer);
begin
  inherited Create;
  FStatus:= pStatus;
  var Msg:= TJSONObject.Create;
  var Choice:= TJSONObject.Create;
  var Choices:= TJSONArray.Create;
  var Root:= TJSONObject.Create;
  try
    Msg.AddPair('role', 'assistant').AddPair('content', pContent);
    Choice.AddPair('message', Msg);
    Choices.AddElement(Choice);
    Root.AddPair('model', 'stub-model').AddPair('choices', Choices);
    FAnswer:= Root.ToJSON;
  finally
    Root.Free;
  end;
  FServer:= TIdHTTPServer.Create(nil);
  FServer.ParseParams:= False;
  var B:= FServer.Bindings.Add;
  B.IP:= '127.0.0.1';
  B.Port:= HTTP_PORT_ALL;
  FServer.OnCommandGet:= OnGet;
  FServer.Active:= True;
end;

destructor TStubEndpoint.Destroy;
begin
  FServer.Active:= False;
  FServer.Free;
  inherited Destroy;
end;

function TStubEndpoint.Url: string;
begin
  Result:= 'http://127.0.0.1:' + FServer.Bindings[0].Port.ToString + '/v1';
end;

procedure TStubEndpoint.OnGet(pContext: TIdContext; pRequest: TIdHTTPRequestInfo; pResponse: TIdHTTPResponseInfo);
begin
  Inc(Hits);
  Path:= pRequest.Document;
  Auth:= pRequest.RawHeaders.Values['Authorization'];
  ContentType:= pRequest.ContentType;
  if pRequest.PostStream <> nil then
  begin
    var S:= TStringStream.Create('', TEncoding.UTF8);
    try
      S.CopyFrom(pRequest.PostStream, 0);
      Body:= S.DataString;
    finally
      S.Free;
    end;
  end;
  pResponse.ResponseNo:= FStatus;
  pResponse.ContentType:= 'application/json';
  pResponse.ContentText:= FAnswer;
end;

{ TDLV220AiEndpointTest }

procedure TDLV220AiEndpointTest.Setup;
begin
  FFx:= TT4e7Fx.Create('v220aidesc2');
  FOldAppData:= GetEnvironmentVariable(APPDATA_ENV);
  SetEnvironmentVariable(PChar(APPDATA_ENV), PChar(FFx.P('appdata')));
  ForceDirectories(FFx.P('appdata\drag-lint'));
  FDot:= DotExe;
  FOldDot:= GetEnvironmentVariable(DOT_ENV);
  if FDot <> '' then
    SetEnvironmentVariable(PChar(DOT_ENV), PChar(FDot));
end;

procedure TDLV220AiEndpointTest.TearDown;
begin
  SetEnvironmentVariable(PChar(APPDATA_ENV), if FOldAppData = '' then nil else PChar(FOldAppData));
  SetEnvironmentVariable(PChar(DOT_ENV), if FOldDot = '' then nil else PChar(FOldDot));
  FFx.Free;
end;

procedure TDLV220AiEndpointTest.WriteSettings(const pUrl: string; pEnabled: Boolean);
begin
  FFx.Put('appdata\drag-lint\settings.json', '{"aiDescribe": {"enabled": ' + LowerCase(BoolToStr(pEnabled, True)) +
    ', "model": "stub-model", "endpoint": "' + pUrl + '", "timeoutSec": 20}}');
end;

procedure TDLV220AiEndpointTest.MakeBundle(const pName: string);
begin
  FBundle:= FFx.P(pName);
  ForceDirectories(FBundle);
  FFx.Put(pName + '\facts.json', FACTS);
  FFx.Put(pName + '\index.html', '<html><body>chart</body></html>');
  FFx.Put(pName + '\meta.json', '{'#13#10'  "question": "who-calls"'#13#10'}'#13#10);
end;

procedure TDLV220AiEndpointTest.DescribeVerbReachesTheStubWithFactsOnly;
begin
  var Stub:= TStubEndpoint.Create(CALLERS, 200);
  try
    WriteSettings(Stub.Url, True);
    MakeBundle('b1');
    var R: TC4Res:= FFx.Run(['describe', '--bundle', FBundle]);
    Assert.AreEqual(0, R.Code, R.Out);
    Assert.AreEqual(1, Stub.Hits);
    Assert.AreEqual('/v1/chat/completions', Stub.Path);
    Assert.IsTrue(Stub.ContentType.StartsWith('application/json'), Stub.ContentType);
    Assert.AreEqual('', Stub.Auth, 'a loopback endpoint needs no key: no Authorization header');
    var J:= TJSONObject.ParseJSONValue(Stub.Body) as TJSONObject;
    try
      Assert.IsNotNull(J, 'the body is JSON: ' + Stub.Body);
      Assert.AreEqual('stub-model', J.GetValue<string>('model'));
      Assert.IsFalse(J.GetValue<Boolean>('stream'));
      Assert.AreEqual(2, J.GetValue<TJSONArray>('messages').Count);
      Assert.IsTrue(Stub.Body.Contains('A.Leaf') and Stub.Body.Contains('B.pas'), 'the facts are in the request');
      Assert.IsFalse(Stub.Body.Contains(FFx.Work.Replace('\', '\\')) or Stub.Body.Contains(':\\'), 'no absolute path');
    finally
      J.Free;
    end;
    var Md:= TFile.ReadAllText(TPath.Combine(FBundle, AI_DESCRIPTION_MD), TEncoding.ASCII);
    Assert.IsTrue(Md.StartsWith('AI-written description -- stub-model via 127.0.0.1, '), Md);
    Assert.IsTrue(Md.Contains(CALLERS));
  finally
    Stub.Free;
  end;
end;

procedure TDLV220AiEndpointTest.Http401IsRefused;
begin
  var Stub:= TStubEndpoint.Create(CALLERS, 401);
  try
    WriteSettings(Stub.Url, True);
    MakeBundle('b2');
    var R: TC4Res:= FFx.Run(['describe', '--bundle', FBundle]);
    Assert.AreEqual(1, R.Code, R.Out);
    Assert.IsTrue(R.Out.Contains('401'), R.Out);
    Assert.IsFalse(TFile.Exists(TPath.Combine(FBundle, AI_DESCRIPTION_MD)));
  finally
    Stub.Free;
  end;
end;

procedure TDLV220AiEndpointTest.AskDescribeIsOffByDefault;
begin
  // no settings.json at all: the layer is off; the refusal comes before the index is opened
  var R: TC4Res:= FFx.Run(['ask', 'who-calls', '--target', 'A.Leaf', '--db', FFx.P('no-such.sqlite'), '--describe', '--out-root', FFx.P('o0')]);
  Assert.AreEqual(2, R.Code, R.Out);
  Assert.IsTrue(R.Out.Contains('aiDescribe'), R.Out);
  Assert.IsFalse(TDirectory.Exists(FFx.P('o0')), 'nothing written');
  WriteSettings('http://127.0.0.1:1/v1', False);
  R:= FFx.Run(['ask', 'who-calls', '--target', 'A.Leaf', '--db', FFx.P('no-such.sqlite'), '--describe', '--out-root', FFx.P('o0')]);
  Assert.AreEqual(2, R.Code, R.Out);
  var Dry: TC4Res:= FFx.Run(['describe', '--bundle', FFx.P('nope')]);
  Assert.AreEqual(2, Dry.Code, 'describe is refused too: ' + Dry.Out);
end;

procedure TDLV220AiEndpointTest.AskDescribeEndToEnd;
begin
  if FDot = '' then
    Assert.Pass('SKIP: Graphviz dot.exe not found (DLT.DotExe)');
  FFx.Put('src\A.pas', UNIT_A);
  FFx.Put('src\B.pas', UNIT_B);
  FFx.Put('src\P.dpr', PROJECT);
  var Ix: TC4Res:= FFx.IndexProj(FFx.P('src\P.dpr'), FFx.Db, ['--library-db', 'none']);
  Assert.AreEqual(0, Ix.Code, 'index: ' + Ix.Out);
  var Stub:= TStubEndpoint.Create('A.Leaf is called by B.Top [n1] and A.Mid [n2].', 200);
  try
    WriteSettings(Stub.Url, True);
    // dry run: the request is printed, nothing is sent, the bundle carries facts.json and its hash in meta.json
    var Dry: TC4Res:= FFx.Run(['ask', 'who-calls', '--target', 'A.Leaf', '--db', FFx.Db, '--plain', '--describe-dry-run', '--out-root', FFx.P('o1')]);
    Assert.AreEqual(0, Dry.Code, Dry.Out);
    Assert.AreEqual(0, Stub.Hits, 'a dry run sends nothing');
    Assert.IsTrue(Dry.Out.Contains('DESTINATION POST ') and Dry.Out.Contains('NEVER SENT') and Dry.Out.Contains('A.Leaf'), Dry.Out);
    var Bundle:= '';
    for var Line in Dry.Out.Split([#10]) do
      if Line.StartsWith('BUNDLE ') then
        Bundle:= Line.Substring(7).Trim;
    Assert.IsTrue(Bundle <> '', 'no BUNDLE line');
    var FactsText:= TFile.ReadAllText(TPath.Combine(Bundle, 'facts.json'), TEncoding.ASCII);
    var Meta:= TJSONObject.ParseJSONValue(TFile.ReadAllText(TPath.Combine(Bundle, 'meta.json'), TEncoding.ASCII)) as TJSONObject;
    try
      Assert.AreEqual(FactsSha256(FactsText), Meta.GetValue<TJSONObject>('facts').GetValue<string>('sha256'), 'meta.json names the hash of facts.json');
      Assert.AreEqual('facts.json', Meta.GetValue<TJSONObject>('facts').GetValue<string>('file'));
    finally
      Meta.Free;
    end;
    Assert.IsFalse(TFile.Exists(TPath.Combine(Bundle, AI_DESCRIPTION_MD)), 'a dry run writes no description');
    // the real run
    var Run: TC4Res:= FFx.Run(['ask', 'who-calls', '--target', 'A.Leaf', '--db', FFx.Db, '--plain', '--describe', '--out-root', FFx.P('o1')]);
    Assert.AreEqual(0, Run.Code, Run.Out);
    Assert.AreEqual(1, Stub.Hits);
    Assert.IsTrue(TFile.ReadAllText(TPath.Combine(Bundle, AI_DESCRIPTION_MD), TEncoding.ASCII).StartsWith('AI-written description -- stub-model via 127.0.0.1'));
    Assert.IsTrue(TFile.ReadAllText(TPath.Combine(Bundle, 'index.html'), TEncoding.UTF8).Contains('dl-ai-description'), 'the HTML box');
    // compare ignores the description: the old report against the same index is the same, description or not
    var OldText:= FFx.P('old.txt');
    var Plain: TC4Res:= FFx.Run(['ask', 'who-calls', '--target', 'A.Leaf', '--db', FFx.Db, '--plain', '--out-root', FFx.P('o1')]);
    Assert.AreEqual(0, Plain.Code, Plain.Out);
    TFile.WriteAllText(OldText, Plain.Out, TEncoding.UTF8);
    var Same: TC4Res:= FFx.Run(['compare', '--old', OldText, '--db', FFx.Db, '--out-root', FFx.P('o1-cmp')]);
    Assert.AreEqual(0, Same.Code, 'compare with a described bundle on disk: ' + Same.Out);
    TFile.WriteAllText(TPath.Combine(Bundle, AI_DESCRIPTION_MD), 'rewritten prose', TEncoding.ASCII);
    Same:= FFx.Run(['compare', '--old', OldText, '--db', FFx.Db, '--out-root', FFx.P('o1-cmp')]);
    Assert.AreEqual(0, Same.Code, 'compare must ignore description.ai.md: ' + Same.Out);
  finally
    Stub.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV220AiEndpointTest);

end.
