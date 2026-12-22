unit DLT.V220lsps8.OnSave;

/// <summary>2.2 LSPS8: `lsp --proxy --typefacts-on-save` end to end against the scripted stub language server.</summary>
/// <remarks>The project: Fx.dpr uses FxUnit and Clean (members) and Other. FxUnit and Other each call TPath.GetFullPath, which the
/// index cannot type without a library DB: one doubtful site each. Clean has none. The stub (LspStubServer.exe, built by
/// prepare_battery.ps1 -Only stub) answers from a script and logs every frame it receives. The client is a byte script: initialize,
/// then (after its reply) one or more didSave frames; closing stdin ends the session. No DelphiLSP, no IDE. Category v220lsps8.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.LspProxy;

type
  /// <summary>The proxy with the stub as DelphiLSP.</summary>
  [TestFixture]
  [Category('v220lsps8')]
  TDLV220Lsps8OnSaveTest = class
  strict private
    FFx: TC4Fx;
    function Stub: string;
    procedure Script(pHoverDelayMs: Integer);
    function Session(const pSaves: array of string; const pExtra: array of string; pWithFlag: Boolean = True;
      const pClientHover: string = ''): TDLProxyRun;
    function Log: string;
    function HoversAsked: Integer;
    function Count(const pFile: string): Integer;
  public
    /// <summary>The project, its index, the settings file and the stub script.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes them and clears the stub's variables.</summary>
    [TearDown] procedure TearDown;
    /// <summary>A save of the unit with a doubtful site: one hover, the fact in the sidecar, counted on stderr (positive).</summary>
    [Test] procedure T1_SaveAsksTheUnitsDoubtfulSiteAndStoresTheFact;
    /// <summary>Only the saved unit: the other unit's doubtful site is not asked and not stored.</summary>
    [Test] procedure T2_OnlyTheSavedUnit;
    /// <summary>A saved unit without a doubtful site: no request reaches DelphiLSP.</summary>
    [Test] procedure T3_NoDoubtfulSiteNoRequest;
    /// <summary>No save, no request, no sidecar.</summary>
    [Test] procedure T4_NoSaveNoRequest;
    /// <summary>Without --typefacts-on-save a save asks nothing (control: the flag is what turns it on).</summary>
    [Test] procedure T5_OffWithoutTheFlag;
    /// <summary>A hover slower than the budget: stops silently, counted incomplete, nothing stored, the relay unharmed.</summary>
    [Test] procedure T6_OverBudgetIsIncomplete;
    /// <summary>A second save of the same unit asks nothing: the stored fact is valid.</summary>
    [Test] procedure T7_SecondSaveIsCached;
    /// <summary>The collector's reply never reaches the client; the client's own hover is answered as before.</summary>
    [Test] procedure T8_TheClientSeesNoCollectorReply;
    /// <summary>A save of an unsaved-to-the-index change (file newer than the index) asks nothing: its positions would not match.</summary>
    [Test] procedure T9_IndexBehindTheFileAsksNothing;
    /// <summary>A hover without a declaration link gets one definition request; the fact keeps its DeclPath / DeclLine.</summary>
    [Test] procedure T10_UnlinkedHoverAsksOneDefinition;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Winapi.Windows,
  DLT.Paths,
  DRagLint.LSP.TypeFacts,
  DRagLint.LSP.TypeFactsStore;

const
  LF = #13#10;
  DB = '_D-RAG\Fx.sqlite';
  FACTS = '_D-RAG\Fx.typefacts.sqlite';
  SCRIPT_FILE = 'stub-script.txt';
  STUB_LOG = 'stub-log.txt';
  SITE_LINE = 9;
  SITE_COL = 18;
  HOVER_KEY = 'textDocument/hover@FxUnit.pas:8:17';
  HOVER_LINKED = '{"contents":{"kind":"markdown","value":"[System.IOUtils.pas:812](file:///System.IOUtils.pas#812)\r\n\r\n```\r\n' +
    'class function TPath.GetFullPath(const Path: string): string\r\n```\r\n\r\n"}}';
  HOVER_UNLINKED = '{"contents":{"kind":"markdown","value":"```\r\nclass function TPath.GetFullPath(const Path: string): string\r\n```\r\n\r\n"}}';
  DEFINITION_KEY = 'textDocument/definition@FxUnit.pas:8:17';
  DEFINITION_REPLY = '[{"uri":"file:///C%3A/fx/System.IOUtils.pas","range":{"start":{"line":811,"character":0},"end":{"line":811,"character":5}}}]';
  ID_INIT = 1;
  ID_CLIENT_HOVER = 9;
  SRC_UNIT = 'unit FxUnit;' + LF + 'interface' + LF + 'function Full(const X: string): string;' + LF + 'implementation' + LF + 'uses' + LF +
    '  System.IOUtils;' + LF + 'function Full(const X: string): string;' + LF + 'begin' + LF + '  Result:= TPath.GetFullPath(X);' + LF + 'end;' + LF +
    'end.' + LF;
  SRC_OTHER = 'unit Other;' + LF + 'interface' + LF + 'function Tmp: string;' + LF + 'implementation' + LF + 'uses' + LF + '  System.IOUtils;' + LF +
    'function Tmp: string;' + LF + 'begin' + LF + '  Result:= TPath.GetFullPath(''x'');' + LF + 'end;' + LF + 'end.' + LF;
  SRC_CLEAN = 'unit Clean;' + LF + 'interface' + LF + 'implementation' + LF + 'end.' + LF;
  SRC_DPR = 'program Fx;' + LF + 'uses' + LF + '  FxUnit in ''FxUnit.pas'',' + LF + '  Clean in ''Clean.pas'',' + LF + '  Other;' + LF + 'begin' + LF +
    '  Writeln(Full(Tmp));' + LF + 'end.' + LF;

function TDLV220Lsps8OnSaveTest.Stub: string;
begin
  Result:= TDLPaths.Repo('tests\autotest\fixtures\lspproxy\Win64\Debug\LspStubServer.exe');
end;

procedure TDLV220Lsps8OnSaveTest.Setup;
begin
  Assert.IsTrue(FileExists(Stub), 'LspStubServer.exe not built: pwsh -File tests\autotest\prepare_battery.ps1 -Only stub');
  FFx:= TC4Fx.Create('v220-lsps8');
  FFx.Put('FxUnit.pas', SRC_UNIT);
  FFx.Put('Other.pas', SRC_OTHER);
  FFx.Put('Clean.pas', SRC_CLEAN);
  FFx.Put('Fx.dpr', SRC_DPR);
  FFx.Put('Fx.delphilsp.json', '{"settings":{"project":"file:///C%3A/fx/Fx.dpr","dccOptions":"-CC"}}');
  TDirectory.CreateDirectory(FFx.P('_D-RAG'));
  var R: TC4Res:= FFx.Run(['index', '--project', FFx.P('Fx.dpr'), '--db', FFx.P(DB), '--library-db', 'none']);
  Assert.AreEqual(0, R.Code, 'fixture index; ' + R.Out);
  Script(0);
end;

procedure TDLV220Lsps8OnSaveTest.TearDown;
begin
  FreeAndNil(FFx);
end;

{ The stub's script: the handshake, the hover at the member site (after a delay), null for any other hover. }
procedure TDLV220Lsps8OnSaveTest.Script(pHoverDelayMs: Integer);
begin
  FFx.Put(SCRIPT_FILE, 'initialize'#9'0'#9'{"capabilities":{"hoverProvider":true}}' + LF + 'shutdown'#9'0'#9'null' + LF +
    HOVER_KEY + #9 + IntToStr(pHoverDelayMs) + #9 + HOVER_LINKED + LF + 'textDocument/hover'#9'0'#9'null' + LF);
  System.SysUtils.DeleteFile(FFx.P(STUB_LOG));
end;

function DidSave(const pUri: string): string;
begin
  Result:= '{"jsonrpc":"2.0","method":"textDocument/didSave","params":{"textDocument":{"uri":"' + pUri + '"}}}';
end;

{ One proxy session: initialize, wait for its reply, then the saves (and an optional client hover), then stdin closes. }
function TDLV220Lsps8OnSaveTest.Session(const pSaves: array of string; const pExtra: array of string; pWithFlag: Boolean;
  const pClientHover: string): TDLProxyRun;
begin
  var Args: TArray<string>:= ['lsp', '--proxy', '--delphi-lsp', Stub, '--db', FFx.P(DB)];
  if pWithFlag then Args:= Args + ['--typefacts-on-save'];
  for var A in pExtra do Args:= Args + [A];
  var C2: TBytes:= nil;
  for var S in pSaves do C2:= C2 + TDLProxyWire.Frame(DidSave(TDLProxyWire.Uri(FFx.P(S))));
  if pClientHover <> '' then
    C2:= C2 + TDLProxyWire.Frame('{"jsonrpc":"2.0","id":' + IntToStr(ID_CLIENT_HOVER) + ',"method":"textDocument/hover","params":' +
      '{"textDocument":{"uri":"' + TDLProxyWire.Uri(FFx.P(pClientHover)) + '"},"position":{"line":0,"character":0}}}');
  Result:= TDLProxyWire.Invoke(TDLPaths.EngineExe, Args, FFx.Work,
    ['DRAGLINT_STUB_SCRIPT=' + FFx.P(SCRIPT_FILE), 'DRAGLINT_STUB_LOG=' + FFx.P(STUB_LOG)],
    TDLProxyWire.Frame('{"jsonrpc":"2.0","id":' + IntToStr(ID_INIT) + ',"method":"initialize","params":{"processId":null,"rootUri":null,"capabilities":{}}}'),
    C2, 0, ID_INIT);
end;

function TDLV220Lsps8OnSaveTest.Log: string;
begin
  Result:= if FileExists(FFx.P(STUB_LOG)) then TFile.ReadAllText(FFx.P(STUB_LOG)) else '';
end;

function TDLV220Lsps8OnSaveTest.HoversAsked: Integer;
begin
  Result:= 0;
  for var L in Log.Split([#10]) do
    if L.StartsWith('textDocument/hover'#9) then Inc(Result);
end;

{ Facts stored for one file of the fixture (0 when there is no sidecar). }
function TDLV220Lsps8OnSaveTest.Count(const pFile: string): Integer;
var
  F: TTypeFact;
begin
  Result:= 0;
  if not FileExists(FFx.P(FACTS)) then Exit;
  var Store: TTypeFactsStore:= TTypeFactsStore.Create(FFx.P(FACTS));
  try
    if Store.Find(FFx.P(pFile), SITE_LINE, SITE_COL, F) then Result:= Store.Count;
  finally
    Store.Free;
  end;
end;

procedure TDLV220Lsps8OnSaveTest.T1_SaveAsksTheUnitsDoubtfulSiteAndStoresTheFact;
var
  F: TTypeFact;
begin
  var R: TDLProxyRun:= Session(['FxUnit.pas'], [], True, 'Clean.pas');
  Assert.AreEqual(0, R.Code, R.ErrText);
  Assert.AreEqual(2, HoversAsked, 'the client''s hover and the collector''s: ' + Log);
  var Store: TTypeFactsStore:= TTypeFactsStore.Create(FFx.P(FACTS));
  try
    Assert.AreEqual(1, Store.Count, 'one fact; ' + R.ErrText);
    Assert.IsTrue(Store.Find(FFx.P('FxUnit.pas'), SITE_LINE, SITE_COL, F), 'the fact of the saved unit''s site');
  finally
    Store.Free;
  end;
  Assert.AreEqual('class function', F.DeclKind);
  Assert.AreEqual('TPath', F.OwnerQName);
  Assert.AreEqual('GetFullPath', F.MemberName);
  Assert.AreEqual('string', F.LspTypeText);
  Assert.AreEqual(FileContentHash(FFx.P('FxUnit.pas')), F.FileHash, 'keyed by the content hash, as the verb does');
  Assert.IsTrue(R.ErrText.Contains('typefacts-on-save saves=1 nosites=0 cached=0 asked=1 answered=1 null=0 error=0 incomplete=0'), R.ErrText);
end;

procedure TDLV220Lsps8OnSaveTest.T2_OnlyTheSavedUnit;
var
  F: TTypeFact;
begin
  Session(['FxUnit.pas'], []);
  var Store: TTypeFactsStore:= TTypeFactsStore.Create(FFx.P(FACTS));
  try
    Assert.AreEqual(1, Store.Count);
    Assert.IsFalse(Store.Find(FFx.P('Other.pas'), SITE_LINE, SITE_COL, F), 'Other.pas has a doubtful site too, but was not saved');
  finally
    Store.Free;
  end;
  Assert.AreEqual(1, HoversAsked, Log);
end;

procedure TDLV220Lsps8OnSaveTest.T3_NoDoubtfulSiteNoRequest;
begin
  var R: TDLProxyRun:= Session(['Clean.pas'], []);
  Assert.AreEqual(0, R.Code, R.ErrText);
  Assert.AreEqual(0, HoversAsked, 'no request for a unit without a doubtful site: ' + Log);
  Assert.IsTrue(R.ErrText.Contains('saves=1 nosites=1 cached=0 asked=0'), R.ErrText);
end;

procedure TDLV220Lsps8OnSaveTest.T4_NoSaveNoRequest;
begin
  var R: TDLProxyRun:= Session([], []);
  Assert.AreEqual(0, R.Code, R.ErrText);
  Assert.AreEqual(0, HoversAsked, Log);
  Assert.IsTrue(R.ErrText.Contains('saves=0'), R.ErrText);
end;

procedure TDLV220Lsps8OnSaveTest.T5_OffWithoutTheFlag;
begin
  var R: TDLProxyRun:= Session(['FxUnit.pas'], [], False);
  Assert.AreEqual(0, R.Code, R.ErrText);
  Assert.AreEqual(0, HoversAsked, Log);
  Assert.IsFalse(R.ErrText.Contains('typefacts-on-save'), 'nothing is constructed or reported');
  Assert.IsFalse(FileExists(FFx.P(FACTS)), 'no sidecar');
end;

procedure TDLV220Lsps8OnSaveTest.T6_OverBudgetIsIncomplete;
begin
  Script(2500);  // dl:ok large-magic-number@3f20, magic-literal@3f20 -- REVIEWED 2026-12-21 LZ22-8: fixture value
  var R: TDLProxyRun:= Session(['FxUnit.pas'], ['--typefacts-budget-ms', '300']);
  Assert.AreEqual(0, R.Code, 'the relay is unharmed: ' + R.ErrText);
  Assert.IsTrue(R.ErrText.Contains('asked=1 answered=0'), R.ErrText);
  Assert.IsTrue(R.ErrText.Contains('incomplete=1'), R.ErrText);
  Assert.AreEqual(0, Count('FxUnit.pas'), 'nothing stored for the unanswered site');
end;

procedure TDLV220Lsps8OnSaveTest.T7_SecondSaveIsCached;
begin
  var R: TDLProxyRun:= Session(['FxUnit.pas', 'FxUnit.pas'], []);
  Assert.AreEqual(1, HoversAsked, 'the second save asks nothing: ' + Log);
  Assert.IsTrue(R.ErrText.Contains('saves=2 nosites=0 cached=1 asked=1 answered=1'), R.ErrText);
end;

procedure TDLV220Lsps8OnSaveTest.T8_TheClientSeesNoCollectorReply;
begin
  var R: TDLProxyRun:= Session(['FxUnit.pas'], [], True, 'Clean.pas');
  var Out_: string:= R.OutText;
  Assert.IsTrue(Out_.Contains('"id":' + IntToStr(ID_CLIENT_HOVER)), 'the client''s own hover is answered: ' + Out_);
  Assert.IsFalse(Out_.Contains('"id":19'), 'no reply of the collector reaches the client: ' + Out_);
  Assert.IsFalse(Out_.Contains('GetFullPath'), 'its hover text neither: ' + Out_);
end;

procedure TDLV220Lsps8OnSaveTest.T9_IndexBehindTheFileAsksNothing;
begin
  Sleep(2100);   { more than the slack between the index's file time and the disk's }  // dl:ok large-magic-number@b749, magic-literal@b749 -- REVIEWED 2026-12-21 LZ22-8: fixture value
  FFx.Put('FxUnit.pas', SRC_UNIT + '{ edited after the index }' + LF);
  var R: TDLProxyRun:= Session(['FxUnit.pas'], []);
  Assert.AreEqual(0, HoversAsked, 'the index positions are behind the buffer: ' + Log);
  Assert.IsTrue(R.ErrText.Contains('nosites=1'), R.ErrText);
end;

procedure TDLV220Lsps8OnSaveTest.T10_UnlinkedHoverAsksOneDefinition;
var
  F: TTypeFact;
  Defs: Integer;
begin
  FFx.Put(SCRIPT_FILE, 'initialize'#9'0'#9'{"capabilities":{"hoverProvider":true}}' + LF + 'shutdown'#9'0'#9'null' + LF +
    HOVER_KEY + #9'0'#9 + HOVER_UNLINKED + LF + DEFINITION_KEY + #9'0'#9 + DEFINITION_REPLY + LF);
  System.SysUtils.DeleteFile(FFx.P(STUB_LOG));
  var R: TDLProxyRun:= Session(['FxUnit.pas'], []);
  Defs:= 0;
  for var L in Log.Split([#10]) do
    if L.StartsWith('textDocument/definition'#9) then Inc(Defs);
  Assert.AreEqual(1, Defs, 'one definition for the link-less hover: ' + Log);
  var Store: TTypeFactsStore:= TTypeFactsStore.Create(FFx.P(FACTS));
  try
    Assert.IsTrue(Store.Find(FFx.P('FxUnit.pas'), SITE_LINE, SITE_COL, F), 'the fact; ' + R.ErrText);
  finally
    Store.Free;
  end;
  Assert.IsTrue(F.DeclPath.EndsWith('System.IOUtils.pas'), 'DeclPath from the definition: "' + F.DeclPath + '"');
  Assert.AreEqual(812, F.DeclLine);
end;
initialization
  TDUnitX.RegisterTestFixture(TDLV220Lsps8OnSaveTest);

end.
