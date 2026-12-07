unit DLT.T5cs4.UsagesLspTransport;

/// <summary>Twin of tests\plugin\run_usages_lsp_transport.ps1 (O-USAGESFORM): Find Usages asks the running server. A real engine
/// `lsp` session answers draglint/usages on a fixture index, every bucket of that reply has the row count `usages --json` gives,
/// the pure reader (UsagesQueryTests.dpr, linked in-process over src\delphi-plugin\DragLint.Plugin.UsagesQuery.pas) reads the
/// real envelope, and the form / editor source anchors hold.</summary>
/// <remarks>37 tests: the runner's 5 LSP / parity checks, the 22 checks of UsagesQueryTests.dpr run with --reply (they replace
/// the runner's "compiles" and "the pure reader passes" checks: the DLTester build is the compile gate) and the runner's 10 source
/// anchors. The LSP session is a SPAWNED engine fed its framed requests on a redirected stdin file (cmd.exe /c ... &lt; file, as
/// t3s11 Wiring does for serve); the reply is read from its stdout after stdin EOF ends the session, where the runner reads the
/// pipe live with a 30 s deadline. Category t5cs4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T5cs3.Common;

type
  /// <summary>run_usages_lsp_transport.ps1 twin.</summary>
  [TestFixture]
  [Category('t5cs4')]
  TDLT5cs4UsagesLspTransportTest = class
  strict private
    FRec: TS3Rec;
  public
    /// <summary>Runs the LSP session, the parity checks, the program's checks and the source anchors once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check.</summary>
    /// <param name="pId">Check id (C01 ...).</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T5cs4UsagesLspTransportCheck(const pId: string);
  end;

implementation

uses
  DLT.T2c4.Common,
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common,
  DragLint.Plugin.UsagesQuery;

const
  CHECKS = 37;
  SYMBOL = 'FValue';
  LSP_TIMEOUT_MS = 120000;
  BUCKETS: array[0..9] of string = ('declarations', 'reads', 'writes', 'calls', 'types', 'attributes', 'events', 'raises',
    'handles', 'dfm_bindings');
  RX_FRAME = 'Content-Length:\s*(\d+)\r?\n\r?\n';
  REQ_INIT = '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"capabilities":{}}}';
  REQ_USAGES = '{"jsonrpc":"2.0","id":2,"method":"draglint/usages","params":{"name":"FValue","width":"narrow"}}';
  FORM_UNIT = 'src\delphi-plugin\DragLint.Plugin.UsagesForm.pas';
  EDITOR_UNIT = 'src\delphi-plugin\DragLint.Plugin.Editor.pas';
  PREVIEW_LEN = 120;

procedure Check(const AName: string; AOk: Boolean; const ADetail: string = '');
begin
  S3Check(AName + (if ADetail <> '' then ' (' + ADetail + ')' else ''), AOk);
end;

function Frame(const pBody: string): string;
begin
  Result:= 'Content-Length: ' + IntToStr(Length(TEncoding.UTF8.GetBytes(pBody))) + #13#10#13#10 + pBody;
end;

/// <summary>The body of the first LSP frame in pOut whose id is pId; '' when there is none (the runner's Read-Reply).</summary>
function ReplyOf(const pOut: string; pId: Integer): string;
begin
  Result:= '';
  for var M: TMatch in TRegEx.Matches(pOut, RX_FRAME) do
  begin
    var Body: string:= Copy(pOut, M.Index + M.Length, StrToInt(M.Groups[1].Value));
    if TRegEx.IsMatch(Body, '"id"\s*:\s*' + IntToStr(pId) + '\b') then
      Exit(Body);
  end;
end;

/// <summary>PowerShell's @($x.$k).Count: a missing / null member counts 1, an array its length, any other value 1.</summary>
function PsCount(pObj: TJSONValue; const pKey: string): Integer;
begin
  Result:= 1;
  if pObj is not TJSONObject then
    Exit;
  var V: TJSONValue:= TJSONObject(pObj).GetValue(pKey);
  if V is TJSONArray then
    Result:= TJSONArray(V).Count;
end;

/// <summary>The runner's Parity: the buckets whose counts differ, as "k=a/b" words.</summary>
function Parity(pA, pB: TJSONValue): string;
begin
  Result:= '';
  for var K: string in BUCKETS do
    if PsCount(pA, K) <> PsCount(pB, K) then
      Result:= Result + Format(' %s=%d/%d', [K, PsCount(pA, K), PsCount(pB, K)]);  // dl:ok concat-in-loop@8d0f -- REVIEWED 2026-12-07 DTEST5C: a few short words (bucket names / file:line of a defect); never more than a handful
  Result:= Result.Trim;
end;

{ ---- UsagesQueryTests.dpr, verbatim apart from the console output and ParamStr ---- }

function Reads(const AEnvelope: string; out AJson: string): Boolean;
var
  V: TJSONValue;
begin
  V:= TJSONObject.ParseJSONValue(AEnvelope);
  try
    Result:= UsagesFromReply(V, AJson);
  finally
    V.Free;
  end;
end;

procedure RunProgram(const pReplyFile, pName: string);
var
  P   : TJSONObject;
  Json: string;
  GObjA, GObjB: TObject;
begin
  GObjA:= TObject.Create;
  GObjB:= TObject.Create;
  try
    P:= UsagesLspParams('Foo', 'wide');
    try
      Check('1 parameters', P.ToJSON = '{"name":"Foo","width":"wide"}', P.ToJSON);
    finally
      P.Free;
    end;

    Check('2a a usages result is read', Reads('{"jsonrpc":"2.0","id":1,"result":{"name":"Foo","reads":[]}}', Json));
    Check('2b the document is the result object', Json = '{"name":"Foo","reads":[]}', Json);

    Check('3a an error reply is not usages', not Reads('{"id":1,"error":{"code":-32601,"message":"x"}}', Json));
    Check('3b its text is empty', Json = '', Json);
    Check('3c no result', not Reads('{"id":1}', Json));
    Check('3d another shape', not Reads('{"id":1,"result":{"name":"Foo"}}', Json));
    Check('3e a result that is not an object', not Reads('{"id":1,"result":null}', Json));
    Check('3f nil', not UsagesFromReply(nil, Json));

    Check('4a subset', ServerCoversDbs(['C:\a.sqlite'], ['C:\b.sqlite', 'C:\A.SQLITE']));  // dl:ok hardcoded-absolute-path@e8e9 -- REVIEWED 2026-12-07 DTEST5C: fixture path, never opened on disk, ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    Check('4b equal set, blanks skipped', ServerCoversDbs(['', 'C:\a.sqlite', 'C:\b.sqlite'], ['C:\a.sqlite', '', 'C:\b.sqlite']));  // dl:ok hardcoded-absolute-path@7397 -- REVIEWED 2026-12-07 DTEST5C: fixture path, never opened on disk, ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    Check('4c a foreign DB', not ServerCoversDbs(['C:\a.sqlite', 'C:\c.sqlite'], ['C:\a.sqlite', 'C:\b.sqlite']));  // dl:ok hardcoded-absolute-path@31cb -- REVIEWED 2026-12-07 DTEST5C: fixture path, never opened on disk, ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    Check('4d an empty query', not ServerCoversDbs([], ['C:\a.sqlite']));  // dl:ok hardcoded-absolute-path@4935 -- REVIEWED 2026-12-07 DTEST5C: fixture path, never opened on disk, ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    Check('4e only blanks', not ServerCoversDbs([''], ['C:\a.sqlite']));  // dl:ok hardcoded-absolute-path@08cd -- REVIEWED 2026-12-07 DTEST5C: fixture path, never opened on disk, ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    Check('4f a server with no DB', not ServerCoversDbs(['C:\a.sqlite'], []));  // dl:ok hardcoded-absolute-path@2263 -- REVIEWED 2026-12-07 DTEST5C: fixture path, never opened on disk, ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts

    Check('6a the asked client, alive: still waiting', not UsagesRequestOrphaned(7, GObjA, GObjA, True));  // dl:ok magic-literal@cdd3 -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    Check('6b another client now: orphaned', UsagesRequestOrphaned(7, GObjA, GObjB, True));  // dl:ok magic-literal@84da -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    Check('6c no client now: orphaned', UsagesRequestOrphaned(7, GObjA, nil, False));  // dl:ok magic-literal@b386 -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    Check('6d the asked client, dead: orphaned', UsagesRequestOrphaned(7, GObjA, GObjA, False));  // dl:ok magic-literal@00ed -- REVIEWED 2026-12-07 DTEST5C: timeout / count / expected value ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
    Check('6e nothing in flight: never orphaned', not UsagesRequestOrphaned(0, GObjA, GObjB, True));

    Check('5a a real envelope is read', Reads(TFile.ReadAllText(pReplyFile, TEncoding.UTF8), Json));
    Check('5b it names the symbol', Pos('"name":"' + pName + '"', Json) > 0, Copy(Json, 1, PREVIEW_LEN));  // dl:ok pos-for-contains@94c6 -- REVIEWED 2026-12-07 DTEST5C: ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
  finally
    GObjB.Free;
    GObjA.Free;
  end;
end;

/// <summary>The runner's section "the form": source anchors.</summary>
procedure RunAnchors;
begin
  var Form: string:= TFile.ReadAllText(TDLPaths.Repo(FORM_UNIT));
  Check('the form asks the server before it spawns', C4Rx(Form, '(?s)if TryLspQuery then Exit;\s+RunCliQuery;'));
  Check('it asks for draglint/usages', C4Rx(Form, 'RequestAsync\(''draglint/usages'''));
  Check('a late notice or an unreadable reply falls back to the CLI',
    C4Rx(Form, '(?s)LspAnswered.*?\(AStatus = lrsResult\) and UsagesFromReply\(AReply, Json\).*?RunCliQuery'));
  Check('a supersede cancels the request', C4Rx(Form, '(?s)procedure TDragLintUsagesForm\.RunQuery;.*?FRun\.Cancel;\s+CancelLspQuery;'));
  Check('closing cancels the request', C4Rx(Form, '(?s)procedure TDragLintUsagesForm\.FormClose.*?CancelLspQuery;'));
  Check('the destructor cancels the request', C4Rx(Form, '(?s)procedure TDragLintUsagesForm\.FormDestroy.*?CancelLspQuery;'));
  Check('the form never spawns a server', not C4Rx(Form, 'EnsureLspClient'));
  Check('a sent request arms the watchdog', C4Rx(Form, '(?s)FLspClient:= Client;\s+FLspWatch\.Enabled:= True;'));
  Check('an orphaned request falls back to the CLI',
    C4Rx(Form, '(?s)procedure TDragLintUsagesForm\.LspWatchTick.*?UsagesRequestOrphaned\(FLspId, FLspClient, Cur,.*?RunCliQuery;'));
  var Ed: string:= TFile.ReadAllText(TDLPaths.Repo(EDITOR_UNIT));
  Check('the Editor hands over the existing client, no spawn', C4Rx(Ed, 'GUsagesLspClient:= CurrentLspClient;'));
end;

procedure RunLsp(pFx: TC4Fx; out pReplyFile: string);
const
  PAS: array[0..12] of string = ('unit UQ;', 'interface', 'type', '  TUq = class', '    FValue: Integer;', '    procedure Touch;',
    '  end;', 'implementation', 'procedure TUq.Touch;', 'begin', '  FValue:= FValue + 1;', 'end;', 'end.');
begin
  TDirectory.CreateDirectory(pFx.P('src'));
  TFile.WriteAllText(pFx.P('src\UQ.pas'), string.Join(#13#10, PAS), TEncoding.ASCII);
  var Db: string:= pFx.P('uq.sqlite');
  TT3.Go(pFx, ['index', pFx.P('src'), '--db', Db]);
  var Cli: TJSONValue:= TJSONObject.ParseJSONValue(TT3.Go(pFx, ['usages', '--name', SYMBOL, '--db', Db, '--json']).StdOut);
  try
    // one real LSP session: the framed requests on a redirected stdin file (cmd.exe /c <exe> lsp --db <db> < <file>)
    var InFile: string:= pFx.P('lsp-in.txt');
    TFile.WriteAllText(InFile, Frame(REQ_INIT) + Frame(REQ_USAGES), TEncoding.ASCII);
    var O: string:= TDLProcess.Run('cmd.exe', ['/c', TT3.Exe, 'lsp', '--db', Db, '<', InFile], pFx.Work, LSP_TIMEOUT_MS).StdOut;
    Check('the engine answers initialize', ReplyOf(O, 1) <> '');
    var Reply: string:= ReplyOf(O, 2);
    Check('the engine answers draglint/usages', Reply <> '');
    pReplyFile:= pFx.P('reply.json');
    TFile.WriteAllText(pReplyFile, Reply, TEncoding.UTF8);

    var Env: TJSONValue:= TJSONObject.ParseJSONValue(Reply);
    try
      var Res: TJSONValue:= if Env is TJSONObject then TJSONObject(Env).GetValue('result') else nil;
      var Diff: string:= Parity(Res, Cli);
      Check('parity: each bucket has the row count `usages --json` gives', Diff = '', Diff);
      var Nonzero: Boolean:= True;
      for var K: string in ['declarations', 'reads', 'writes'] do
        Nonzero:= Nonzero and (Cli is TJSONObject) and (TJSONObject(Cli).GetValue(K) is TJSONArray) and
          (TJSONArray(TJSONObject(Cli).GetValue(K)).Count > 0);
      Check('the fixture is not vacuous: FValue has a declaration, a read and a write', Nonzero);
      // positive control: the comparer sees a doctored reply (reads emptied)
      if Res is TJSONObject then
      begin
        TJSONObject(Res).RemovePair('reads').Free;
        TJSONObject(Res).AddPair('reads', TJSONArray.Create);
      end;
      Check('positive control: the comparer sees a doctored reply', Parity(Res, Cli) <> '');
    finally
      Env.Free;
    end;
  finally
    Cli.Free;
  end;
end;

procedure TDLT5cs4UsagesLspTransportTest.SetupFixture;
begin
  FRec:= TS3Rec.Create(CHECKS);
  GS3Rec:= FRec;
  var Fx: TC4Fx:= TC4Fx.Create('t5cs4usageslsp');
  try
    var ReplyFile: string;
    RunLsp(Fx, ReplyFile);
    RunProgram(ReplyFile, SYMBOL);
    RunAnchors;
  finally
    Fx.Free;
    GS3Rec:= nil;
  end;
end;

procedure TDLT5cs4UsagesLspTransportTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5cs4UsagesLspTransportTest.T5cs4UsagesLspTransportCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T5cs4UsagesLspTransportCheck', S3Ids(CHECKS));
  TDUnitX.RegisterTestFixture(TDLT5cs4UsagesLspTransportTest);

end.
