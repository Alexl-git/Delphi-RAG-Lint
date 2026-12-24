unit DLT.V220lsps01.Verb;

/// <summary>2.2 typefacts slice S1: the `typefacts` verb end to end against the scripted stub language server.</summary>
/// <remarks>The project: Fx.dpr uses FxUnit (a member, `in` clause) and Other (found on the search path, NOT a member).
/// Both call TPath.GetFullPath, which the index cannot type without a library DB, so each has one doubtful site; only
/// FxUnit's may be asked. The stub (tests\autotest\fixtures\lspproxy\Win64\Debug\LspStubServer.exe, built by
/// prepare_battery.ps1 -Only stub) answers from a script and logs every request. No DelphiLSP, no IDE. Category v220lsps01.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The verb with the stub as DelphiLSP.</summary>
  [TestFixture]
  [Category('v220lsps01')]
  TDLV220Lsps01VerbTest = class
  strict private
    FFx: TC4Fx;
    function Stub: string;
    procedure Script(const pHoverDelayMs: Integer; const pHover: string; const pDefinition: string = '');
    function Collect(const pExtra: array of string): TC4Res;
    class function Num(const pR: TC4Res; const pKey: string): Integer;
    function HoversAsked: Integer;
  public
    /// <summary>The project, its index and its settings file.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes them and clears the stub's variables.</summary>
    [TearDown] procedure TearDown;
    /// <summary>The member unit's doubtful site is asked and stored; the non-member unit's is not (positive + negative).</summary>
    [Test] procedure T1_AsksOnlyProjectCodeAndStoresTheFact;
    /// <summary>A second run asks nothing: the fact is cached, and the stub sees no hover.</summary>
    [Test] procedure T2_RerunIsCached;
    /// <summary>An edit of the site's file makes the fact stale: asked again, counted as stale.</summary>
    [Test] procedure T3_EditedFileIsStale;
    /// <summary>Changed settings (another configuration) make the fact stale.</summary>
    [Test] procedure T4_ChangedSettingsAreStale;
    /// <summary>A hover without a declaration link is followed by ONE definition request, whose location is stored.</summary>
    [Test] procedure T5_DefinitionOnlyWithoutLink;
    /// <summary>A hover slower than --timeout-ms: timedOut and unasked (2.5), INCOMPLETE, exit 3 -- never complete.</summary>
    [Test] procedure T6_TimeoutIsIncomplete;
    /// <summary>--max-sites 0 sites left: the site is unasked, INCOMPLETE, exit 3.</summary>
    [Test] procedure T7_BudgetCapIsIncomplete;
    /// <summary>No DelphiLSP executable: NOT CHECKED, exit 2, says what is missing.</summary>
    [Test] procedure T8_NoDelphiLspIsNotChecked;
    /// <summary>No .delphilsp.json: NOT CHECKED, exit 2, names the file and how it is written.</summary>
    [Test] procedure T9_NoSettingsIsNotChecked;
    /// <summary>--rebuild empties the sidecar: the site is asked again, not cached.</summary>
    [Test] procedure T10_RebuildAsksAgain;
    /// <summary>The text output: the exact summary line.</summary>
    [Test] procedure T11_SummaryLineText;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  Winapi.Windows,
  DLT.Paths,
  DRagLint.LSP.TypeFacts,
  DRagLint.LSP.TypeFactsStore;

const
  LF = #13#10;
  DB = '_D-RAG\Fx.sqlite';
  FACTS = '_D-RAG\Fx.typefacts.sqlite';
  CFG = 'Fx.delphilsp.json';
  SCRIPT_FILE = 'stub-script.txt';
  STUB_LOG = 'stub-log.txt';
  SITE_LINE = 9;
  SITE_COL = 18;
  { the hover position in LSP terms (0-based): line 8, character 17 }
  HOVER_KEY = 'textDocument/hover@FxUnit.pas:8:17';
  HOVER_LINKED = '{"contents":{"kind":"markdown","value":"[System.IOUtils.pas:812](file:///System.IOUtils.pas#812)\r\n\r\n```\r\n' +
    'class function TPath.GetFullPath(const Path: string): string\r\n```\r\n\r\n"}}';
  HOVER_UNLINKED = '{"contents":{"kind":"markdown","value":"```\r\nclass function TPath.GetFullPath(const Path: string): string\r\n```\r\n"}}';
  DEFINITION = '{"uri":"file:///C%3A/fx/rtl/System.IOUtils.pas","range":{"start":{"line":99,"character":0},"end":{"line":99,"character":0}}}';
  EXIT_INCOMPLETE = 3;
  SRC_UNIT = 'unit FxUnit;' + LF + 'interface' + LF + 'function Full(const X: string): string;' + LF + 'implementation' + LF + 'uses' + LF +
    '  System.IOUtils;' + LF + 'function Full(const X: string): string;' + LF + 'begin' + LF + '  Result:= TPath.GetFullPath(X);' + LF + 'end;' + LF +
    'end.' + LF;
  SRC_OTHER = 'unit Other;' + LF + 'interface' + LF + 'function Tmp: string;' + LF + 'implementation' + LF + 'uses' + LF + '  System.IOUtils;' + LF +
    'function Tmp: string;' + LF + 'begin' + LF + '  Result:= TPath.GetFullPath(''x'');' + LF + 'end;' + LF + 'end.' + LF;
  SRC_DPR = 'program Fx;' + LF + 'uses' + LF + '  FxUnit in ''FxUnit.pas'',' + LF + '  Other;' + LF + 'begin' + LF + '  Writeln(Full(Tmp));' + LF + 'end.' + LF;

function TDLV220Lsps01VerbTest.Stub: string;
begin
  Result:= TDLPaths.Repo('tests\autotest\fixtures\lspproxy\Win64\Debug\LspStubServer.exe');
end;

procedure TDLV220Lsps01VerbTest.Setup;
begin
  Assert.IsTrue(FileExists(Stub), 'LspStubServer.exe not built: pwsh -File tests\autotest\prepare_battery.ps1 -Only stub');
  FFx:= TC4Fx.Create('v220-lsps01');
  FFx.Put('FxUnit.pas', SRC_UNIT);
  FFx.Put('Other.pas', SRC_OTHER);
  FFx.Put('Fx.dpr', SRC_DPR);
  FFx.Put(CFG, '{"settings":{"project":"file:///C%3A/fx/Fx.dpr","dccOptions":"-CC"}}');
  TDirectory.CreateDirectory(FFx.P('_D-RAG'));
  var R: TC4Res:= FFx.Run(['index', '--project', FFx.P('Fx.dpr'), '--db', FFx.P(DB), '--library-db', 'none']);
  Assert.AreEqual(0, R.Code, 'fixture index; ' + R.Out);
  SetEnvironmentVariable('DRAGLINT_STUB_SCRIPT', PChar(FFx.P(SCRIPT_FILE)));
  SetEnvironmentVariable('DRAGLINT_STUB_LOG', PChar(FFx.P(STUB_LOG)));
  Script(0, HOVER_LINKED);
end;

procedure TDLV220Lsps01VerbTest.TearDown;
begin
  SetEnvironmentVariable('DRAGLINT_STUB_SCRIPT', nil);
  SetEnvironmentVariable('DRAGLINT_STUB_LOG', nil);
  FreeAndNil(FFx);
end;

{ The stub's script: the handshake, the hover at the member site (after a delay), null for any other hover. }
procedure TDLV220Lsps01VerbTest.Script(const pHoverDelayMs: Integer; const pHover: string; const pDefinition: string);
begin
  var T: string:= 'initialize'#9'0'#9'{"capabilities":{"hoverProvider":true}}' + LF + 'shutdown'#9'0'#9'null' + LF +
    HOVER_KEY + #9 + IntToStr(pHoverDelayMs) + #9 + pHover + LF + 'textDocument/hover'#9'0'#9'null' + LF;
  if pDefinition <> '' then T:= T + 'textDocument/definition'#9'0'#9 + pDefinition + LF;
  FFx.Put(SCRIPT_FILE, T);
  System.SysUtils.DeleteFile(FFx.P(STUB_LOG));   { absent on the first script: False, no harm }
end;

function TDLV220Lsps01VerbTest.Collect(const pExtra: array of string): TC4Res;
begin
  var Args: TArray<string>:= ['typefacts', '--project', FFx.P('Fx.dpr'), '--db', FFx.P(DB), '--delphi-lsp', Stub, '--json'];
  for var A in pExtra do Args:= Args + [A];
  Result:= FFx.Run(Args);
end;

class function TDLV220Lsps01VerbTest.Num(const pR: TC4Res; const pKey: string): Integer;
begin
  Result:= -1;
  Assert.IsNotNull(pR.J, 'a JSON answer; ' + pR.Out);
  Assert.IsTrue(pR.J.TryGetValue<Integer>(pKey, Result), pKey + ' in ' + pR.Out);
end;

function TDLV220Lsps01VerbTest.HoversAsked: Integer;
begin
  Result:= 0;
  if not FileExists(FFx.P(STUB_LOG)) then Exit;
  for var L in TFile.ReadAllLines(FFx.P(STUB_LOG)) do
    if L.StartsWith('textDocument/hover'#9) then Inc(Result);
end;

procedure TDLV220Lsps01VerbTest.T1_AsksOnlyProjectCodeAndStoresTheFact;
var
  F: TTypeFact;
begin
  var R: TC4Res:= Collect([]);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.AreEqual('COMPLETE', R.J.GetValue<string>('state'), R.Out);
  Assert.AreEqual(1, Num(R, 'sites'), 'Other.pas is not a member: its site is not chosen; ' + R.Out);
  Assert.AreEqual(1, Num(R, 'asked'), R.Out);
  Assert.AreEqual(1, Num(R, 'answered'), R.Out);
  Assert.AreEqual(1, HoversAsked, 'the stub saw exactly one hover');
  var Store: TTypeFactsStore:= TTypeFactsStore.Create(FFx.P(FACTS));
  try
    Assert.AreEqual(1, Store.Count, 'one fact');
    Assert.IsFalse(Store.Find(FFx.P('Other.pas'), SITE_LINE, SITE_COL, F), 'nothing for the non-member unit');
    Assert.IsTrue(Store.Find(FFx.P('FxUnit.pas'), SITE_LINE, SITE_COL, F), 'the fact of the member site');
  finally
    Store.Free;
  end;
  Assert.AreEqual('class function', F.DeclKind);
  Assert.AreEqual('TPath', F.OwnerQName);
  Assert.AreEqual('GetFullPath', F.MemberName);
  Assert.AreEqual('string', F.LspTypeText);
  Assert.AreEqual(812, F.DeclLine);  // dl:ok large-magic-number@5524 -- REVIEWED 2026-12-21 LZ22-7: fixture value
  Assert.AreEqual('GetFullPath', F.Name);
  Assert.AreEqual(FileContentHash(FFx.P('FxUnit.pas')), F.FileHash, 'keyed by the content hash');
  Assert.AreEqual(0, Num(R, 'definitions'), 'a linked hover needs no definition');
end;

procedure TDLV220Lsps01VerbTest.T2_RerunIsCached;
begin
  Assert.AreEqual(0, Collect([]).Code);
  Script(0, HOVER_LINKED);
  var R: TC4Res:= Collect([]);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.AreEqual(1, Num(R, 'cached'), R.Out);
  Assert.AreEqual(0, Num(R, 'asked'), R.Out);
  Assert.AreEqual(0, HoversAsked, 'nothing asked again');
end;

procedure TDLV220Lsps01VerbTest.T3_EditedFileIsStale;
begin
  Assert.AreEqual(0, Collect([]).Code);
  FFx.Put('FxUnit.pas', SRC_UNIT + '{ edited }' + LF);   { the site stays at line 9 }
  Script(0, HOVER_LINKED);
  var R: TC4Res:= Collect([]);
  Assert.AreEqual(1, Num(R, 'stale'), R.Out);
  Assert.AreEqual(1, Num(R, 'asked'), R.Out);
  Assert.AreEqual(0, Num(R, 'cached'), R.Out);
end;

procedure TDLV220Lsps01VerbTest.T4_ChangedSettingsAreStale;
begin
  Assert.AreEqual(0, Collect([]).Code);
  FFx.Put(CFG, '{"settings":{"project":"file:///C%3A/fx/Fx.dpr","dccOptions":"-CC -DRELEASE"}}');
  Script(0, HOVER_LINKED);
  var R: TC4Res:= Collect([]);
  Assert.AreEqual(1, Num(R, 'stale'), R.Out);
  Assert.AreEqual(1, HoversAsked);
end;

procedure TDLV220Lsps01VerbTest.T5_DefinitionOnlyWithoutLink;
var
  F: TTypeFact;
begin
  Script(0, HOVER_UNLINKED, DEFINITION);
  var R: TC4Res:= Collect([]);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.AreEqual(1, Num(R, 'definitions'), R.Out);
  var Store: TTypeFactsStore:= TTypeFactsStore.Create(FFx.P(FACTS));
  try
    Assert.IsTrue(Store.Find(FFx.P('FxUnit.pas'), SITE_LINE, SITE_COL, F));
  finally
    Store.Free;
  end;
  Assert.AreEqual('C:\fx\rtl\System.IOUtils.pas', F.DeclPath);  // dl:ok hardcoded-absolute-path@1db3 -- REVIEWED 2026-12-21 LZ22-7: fixture value
  Assert.AreEqual(100, F.DeclLine, 'the definition line, 1-based');
  Assert.AreEqual('string', F.LspTypeText, 'the type still comes from the hover');
end;

procedure TDLV220Lsps01VerbTest.T6_TimeoutIsIncomplete;
begin
  Script(2000, HOVER_LINKED);  // dl:ok large-magic-number@c178 -- REVIEWED 2026-12-21 LZ22-7: fixture value
  var R: TC4Res:= Collect(['--timeout-ms', '300']);
  Assert.AreEqual(EXIT_INCOMPLETE, R.Code, R.Out);
  Assert.AreEqual('INCOMPLETE', R.J.GetValue<string>('state'), R.Out);
  Assert.AreEqual(0, Num(R, 'error'), R.Out);
  Assert.AreEqual(1, Num(R, 'timedOut'), 'v2.5 TFQUAD25: a timeout is unasked (listed), not an error fact; ' + R.Out);
  Assert.AreEqual(1, Num(R, 'unasked'), R.Out);
  Assert.AreEqual(0, Num(R, 'answered'), R.Out);
end;

procedure TDLV220Lsps01VerbTest.T7_BudgetCapIsIncomplete;
begin
  { premise: without a cap the same run is complete }
  Assert.AreEqual(0, Collect(['--facts', FFx.P('control.sqlite')]).Code, 'control');
  Script(0, HOVER_LINKED);
  var R: TC4Res:= Collect(['--max-sites', '1', '--facts', FFx.P('capped.sqlite'), '--sites', 'all']);
  Assert.AreEqual(EXIT_INCOMPLETE, R.Code, R.Out);
  Assert.AreEqual(1, Num(R, 'asked'), R.Out);
  Assert.IsTrue(Num(R, 'unasked') > 0, 'the rest is counted unasked; ' + R.Out);
end;

procedure TDLV220Lsps01VerbTest.T8_NoDelphiLspIsNotChecked;
begin
  var R: TC4Res:= FFx.Run(['typefacts', '--project', FFx.P('Fx.dpr'), '--db', FFx.P(DB), '--delphi-lsp', FFx.P('none\DelphiLSP.exe')]);
  Assert.AreEqual(2, R.Code, R.Out);
  Assert.IsTrue(R.Out.Contains('typefacts: NOT CHECKED: no DelphiLSP'), R.Out);
  Assert.IsFalse(FileExists(FFx.P(FACTS)), 'no sidecar is written');
end;

procedure TDLV220Lsps01VerbTest.T9_NoSettingsIsNotChecked;
begin
  TFile.Delete(FFx.P(CFG));
  var R: TC4Res:= Collect([]);
  Assert.AreEqual(2, R.Code, R.Out);
  Assert.IsTrue(R.Out.Contains('no .delphilsp.json: ' + FFx.P(CFG)), R.Out);
  Assert.IsTrue(R.Out.Contains('open the project once in RAD Studio'), R.Out);
end;

procedure TDLV220Lsps01VerbTest.T10_RebuildAsksAgain;
begin
  Assert.AreEqual(0, Collect([]).Code);
  Script(0, HOVER_LINKED);
  var R: TC4Res:= Collect(['--rebuild']);
  Assert.AreEqual(0, Num(R, 'cached'), R.Out);
  Assert.AreEqual(1, Num(R, 'asked'), R.Out);
end;

procedure TDLV220Lsps01VerbTest.T11_SummaryLineText;
begin
  var R: TC4Res:= FFx.Run(['typefacts', '--project', FFx.P('Fx.dpr'), '--db', FFx.P(DB), '--delphi-lsp', Stub]);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.IsTrue(R.Out.Contains('typefacts: COMPLETE sites=1 asked=1 answered=1 null=0 error=0 skipped=0 cached=0 stale=0 unasked=0'), R.Out);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV220Lsps01VerbTest);

end.
