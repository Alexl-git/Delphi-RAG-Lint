unit DLT.V230tfsites23.SitesFile;

/// <summary>2.3 `typefacts --sites-file <list>`: DelphiLSP is asked exactly the listed file:line:col sites.</summary>
/// <remarks>Same fixture as area v220lsps01 (Fx.dpr with member FxUnit and non-member Other, scripted stub server): the
/// stub answers only the hover at FxUnit.pas line 9 col 18 (TPath.GetFullPath), null elsewhere. Category v230tfsites23.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The verb's --sites-file against the stub as DelphiLSP.</summary>
  [TestFixture]
  [Category('v230tfsites23')]
  TDLV230SitesFileTest = class
  strict private
    FFx: TC4Fx;
    function Stub: string;
    function Run(const pExtra: array of string): TC4Res;
    function HoversAsked: Integer;
    procedure Refused(const pList, pWhat: string);
  public
    /// <summary>The project, its index, its settings file and the stub script.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes them and clears the stub's variables.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Control: without a list the member's doubtful site is asked (so the list below is what narrows).</summary>
    [Test] procedure T1_ControlDefaultAsksTheDoubtfulSite;
    /// <summary>A list naming the doubtful site asks exactly it, replaces the index's selection, and stores the fact.</summary>
    [Test] procedure T2_ListedSiteIsAskedAndStored;
    /// <summary>A list naming another site asks that site only: the doubtful site is neither asked nor stored.</summary>
    [Test] procedure T3_OnlyListedSitesAreAsked;
    /// <summary>Blank lines and a repeated line are tolerated: one site.</summary>
    [Test] procedure T4_BlankAndDuplicateLines;
    /// <summary>A bad line is refused before DelphiLSP starts: exit 2, the line and the reason named, no sidecar.</summary>
    [Test] procedure T5_BadLinesAreRefused;
    /// <summary>--sites and --sites-file together, an absent list file and an empty list are refused.</summary>
    [Test] procedure T6_ConflictsAreRefused;
    /// <summary>A site in a library source (a file outside the project folder, not a member) is asked and stored; a project-folder non-member stays refused (T5).</summary>
    [Test] procedure T7_LibrarySourceSiteIsAsked;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  Winapi.Windows,
  DLT.Paths,
  DLT.Temp,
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
  LIST_FILE = 'sites.txt';
  HOVER_KEY = 'textDocument/hover@FxUnit.pas:8:17';
  HOVER_LINKED = '{"contents":{"kind":"markdown","value":"[System.IOUtils.pas:812](file:///System.IOUtils.pas#812)\r\n\r\n```\r\n' +
    'class function TPath.GetFullPath(const Path: string): string\r\n```\r\n\r\n"}}';
  SRC_UNIT = 'unit FxUnit;' + LF + 'interface' + LF + 'function Full(const X: string): string;' + LF + 'implementation' + LF + 'uses' + LF +
    '  System.IOUtils;' + LF + 'function Full(const X: string): string;' + LF + 'begin' + LF + '  Result:= TPath.GetFullPath(X);' + LF + 'end;' + LF +
    'end.' + LF;
  SRC_OTHER = 'unit Other;' + LF + 'interface' + LF + 'function Tmp: string;' + LF + 'implementation' + LF + 'uses' + LF + '  System.IOUtils;' + LF +
    'function Tmp: string;' + LF + 'begin' + LF + '  Result:= TPath.GetFullPath(''x'');' + LF + 'end;' + LF + 'end.' + LF;
  SRC_DPR = 'program Fx;' + LF + 'uses' + LF + '  FxUnit in ''FxUnit.pas'',' + LF + '  Other;' + LF + 'begin' + LF + '  Writeln(Full(Tmp));' + LF + 'end.' + LF;

function TDLV230SitesFileTest.Stub: string;
begin
  Result:= TDLPaths.Repo('tests\autotest\fixtures\lspproxy\Win64\Debug\LspStubServer.exe');
end;

procedure TDLV230SitesFileTest.Setup;
begin
  Assert.IsTrue(FileExists(Stub), 'LspStubServer.exe not built: pwsh -File tests\autotest\prepare_battery.ps1 -Only stub');
  FFx:= TC4Fx.Create('v230-tfsites23');
  FFx.Put('FxUnit.pas', SRC_UNIT);
  FFx.Put('Other.pas', SRC_OTHER);
  FFx.Put('Fx.dpr', SRC_DPR);
  FFx.Put(CFG, '{"settings":{"project":"file:///C%3A/fx/Fx.dpr","dccOptions":"-CC"}}');
  TDirectory.CreateDirectory(FFx.P('_D-RAG'));
  var R: TC4Res:= FFx.Run(['index', '--project', FFx.P('Fx.dpr'), '--db', FFx.P(DB), '--library-db', 'none']);
  Assert.AreEqual(0, R.Code, 'fixture index; ' + R.Out);
  SetEnvironmentVariable('DRAGLINT_STUB_SCRIPT', PChar(FFx.P(SCRIPT_FILE)));
  SetEnvironmentVariable('DRAGLINT_STUB_LOG', PChar(FFx.P(STUB_LOG)));
  FFx.Put(SCRIPT_FILE, 'initialize'#9'0'#9'{"capabilities":{"hoverProvider":true}}' + LF + 'shutdown'#9'0'#9'null' + LF +
    HOVER_KEY + #9'0'#9 + HOVER_LINKED + LF + 'textDocument/hover'#9'0'#9'null' + LF);
end;

procedure TDLV230SitesFileTest.TearDown;
begin
  SetEnvironmentVariable('DRAGLINT_STUB_SCRIPT', nil);
  SetEnvironmentVariable('DRAGLINT_STUB_LOG', nil);
  FreeAndNil(FFx);
end;

function TDLV230SitesFileTest.Run(const pExtra: array of string): TC4Res;
begin
  var Args: TArray<string>:= ['typefacts', '--project', FFx.P('Fx.dpr'), '--db', FFx.P(DB), '--delphi-lsp', Stub, '--json'];
  for var A in pExtra do Args:= Args + [A];
  Result:= FFx.Run(Args);
end;

function TDLV230SitesFileTest.HoversAsked: Integer;
begin
  Result:= 0;
  if not FileExists(FFx.P(STUB_LOG)) then Exit;
  for var L in TFile.ReadAllLines(FFx.P(STUB_LOG)) do
    if L.StartsWith('textDocument/hover'#9) then Inc(Result);
end;

procedure TDLV230SitesFileTest.Refused(const pList, pWhat: string);
begin
  FFx.Put(LIST_FILE, pList + LF);
  var R: TC4Res:= Run(['--sites-file', FFx.P(LIST_FILE)]);
  Assert.AreEqual(2, R.Code, pWhat + '; ' + R.Out);
  Assert.IsTrue(R.Out.Contains(pWhat), 'names the reason "' + pWhat + '"; ' + R.Out);
  Assert.IsTrue(R.Out.Contains('line 1'), 'names the list line; ' + R.Out);
  Assert.AreEqual(0, HoversAsked, 'DelphiLSP is not asked');
  Assert.IsFalse(FileExists(FFx.P(FACTS)), 'no sidecar is written');
end;

procedure TDLV230SitesFileTest.T1_ControlDefaultAsksTheDoubtfulSite;
begin
  var R: TC4Res:= Run([]);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.AreEqual(1, R.J.GetValue<Integer>('asked'), R.Out);
  Assert.AreEqual(1, HoversAsked);
end;

procedure TDLV230SitesFileTest.T2_ListedSiteIsAskedAndStored;
var
  F: TTypeFact;
begin
  FFx.Put(LIST_FILE, FFx.P('FxUnit.pas') + ':9:18' + LF);
  var R: TC4Res:= Run(['--sites-file', FFx.P(LIST_FILE)]);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.AreEqual(1, R.J.GetValue<Integer>('sites'), R.Out);
  Assert.AreEqual(1, R.J.GetValue<Integer>('answered'), R.Out);
  Assert.AreEqual(1, HoversAsked);
  var Store: TTypeFactsStore:= TTypeFactsStore.Create(FFx.P(FACTS));
  try
    Assert.IsTrue(Store.Find(FFx.P('FxUnit.pas'), SITE_LINE, SITE_COL, F), 'the listed site has its fact');
  finally
    Store.Free;
  end;
  Assert.AreEqual('GetFullPath', F.Name, 'the name is the identifier at the position');
  Assert.AreEqual('TPath', F.OwnerQName);
end;

procedure TDLV230SitesFileTest.T3_OnlyListedSitesAreAsked;
var
  F: TTypeFact;
begin
  FFx.Put(LIST_FILE, FFx.P('FxUnit.pas') + ':9:3' + LF);   { "Result": the stub answers null }
  var R: TC4Res:= Run(['--sites-file', FFx.P(LIST_FILE)]);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.AreEqual(1, R.J.GetValue<Integer>('sites'), R.Out);
  Assert.AreEqual(1, R.J.GetValue<Integer>('asked'), R.Out);
  Assert.AreEqual(1, R.J.GetValue<Integer>('null'), R.Out);
  var Store: TTypeFactsStore:= TTypeFactsStore.Create(FFx.P(FACTS));
  try
    Assert.IsFalse(Store.Find(FFx.P('FxUnit.pas'), SITE_LINE, SITE_COL, F), 'the index''s doubtful site was not asked');
  finally
    Store.Free;
  end;
end;

procedure TDLV230SitesFileTest.T4_BlankAndDuplicateLines;
begin
  FFx.Put(LIST_FILE, LF + FFx.P('FxUnit.pas') + ':9:18' + LF + '  ' + LF + FFx.P('FxUnit.pas') + ':9:18' + LF);
  var R: TC4Res:= Run(['--sites-file', FFx.P(LIST_FILE)]);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.AreEqual(1, R.J.GetValue<Integer>('sites'), R.Out);
end;

procedure TDLV230SitesFileTest.T5_BadLinesAreRefused;
begin
  Refused('FxUnit.pas', 'not file:line:col');
  Refused(FFx.P('FxUnit.pas') + ':x:18', 'not file:line:col');
  Refused(FFx.P('FxUnit.pas') + ':0:18', 'not file:line:col');
  Refused(FFx.P('Nope.pas') + ':9:18', 'file not found');
  Refused(FFx.P('Other.pas') + ':9:18', 'not a member unit');
  Refused(FFx.P('FxUnit.pas') + ':99:1', 'has only');
  Refused(FFx.P('FxUnit.pas') + ':9:99', 'past the end of the line');
  Refused(FFx.P('FxUnit.pas') + ':9:11', 'no identifier at that position');
end;

procedure TDLV230SitesFileTest.T6_ConflictsAreRefused;
begin
  FFx.Put(LIST_FILE, FFx.P('FxUnit.pas') + ':9:18' + LF);
  var R: TC4Res:= Run(['--sites-file', FFx.P(LIST_FILE), '--sites', 'all']);
  Assert.AreEqual(2, R.Code, R.Out);
  Assert.IsTrue(R.Out.Contains('--sites-file replaces --sites'), R.Out);
  R:= Run(['--sites-file', FFx.P('absent.txt')]);
  Assert.AreEqual(2, R.Code, R.Out);
  Assert.IsTrue(R.Out.Contains('--sites-file not found'), R.Out);
  FFx.Put(LIST_FILE, LF);
  R:= Run(['--sites-file', FFx.P(LIST_FILE)]);
  Assert.AreEqual(2, R.Code, R.Out);
  Assert.IsTrue(R.Out.Contains('lists no sites'), R.Out);
  Assert.AreEqual(0, HoversAsked, 'DelphiLSP is not asked');
end;

procedure TDLV230SitesFileTest.T7_LibrarySourceSiteIsAsked;
var
  F  : TTypeFact;
  Lib: string;
begin
  Lib:= TDLTemp.NewTestDir('V230tfsites23', 'outside-lib');  { INT23F: the run's temp root, not bare TEMP (t4as5 hygiene) }
  try
    TFile.WriteAllText(TPath.Combine(Lib, 'LibGen.pas'), SRC_UNIT.Replace('FxUnit', 'LibGen'), TEncoding.ASCII);
    FFx.Put(SCRIPT_FILE, TFile.ReadAllText(FFx.P(SCRIPT_FILE)) + HOVER_KEY.Replace('FxUnit', 'LibGen') + #9'0'#9 + HOVER_LINKED + LF);
    FFx.Put(LIST_FILE, TPath.Combine(Lib, 'LibGen.pas') + ':9:18' + LF);
    var R: TC4Res:= Run(['--sites-file', FFx.P(LIST_FILE)]);
    Assert.AreEqual(0, R.Code, R.Out);
    Assert.AreEqual(1, R.J.GetValue<Integer>('answered'), R.Out);
    var Store: TTypeFactsStore:= TTypeFactsStore.Create(FFx.P(FACTS));
    try
      Assert.IsTrue(Store.Find(TPath.Combine(Lib, 'LibGen.pas'), SITE_LINE, SITE_COL, F), 'the library site has its fact');
    finally
      Store.Free;
    end;
    Assert.AreEqual('GetFullPath', F.Name);
  finally
    TDLTemp.DeleteTree(Lib);
  end;
end;
initialization
  TDUnitX.RegisterTestFixture(TDLV230SitesFileTest);

end.
