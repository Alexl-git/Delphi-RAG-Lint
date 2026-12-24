unit DLT.V250typefactsbudget25.Budget;

/// <summary>2.5 TYPEFACTSBUDGET25: `typefacts` names the sites a budget left unasked, asks each file in one session,
/// and reports sitesClass "file" under --sites-file.</summary>
/// <remarks>Fixture in the style of area v230tfsites23: Fx.dpr with members FxUnit and FxTwo (same body), a scripted stub
/// as DelphiLSP. The stub answers the hover at FxUnit.pas line 9 col 18 at once and every other hover null after
/// HOVER_DELAY_MS, which is what blows a one-second budget on purpose. Category v250typefactsbudget25.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The verb's budget report, file grouping and sitesClass against the stub as DelphiLSP.</summary>
  [TestFixture]
  [Category('v250typefactsbudget25')]
  TDLV250TypeFactsBudgetTest = class
  strict private
    FFx: TC4Fx;
    function Stub: string;
    procedure Script(pDelayMs: Integer);
    function Run(const pExtra: array of string): TC4Res;
    function Logged(const pMethod: string): Integer;
  public
    /// <summary>The project, its index, its settings file and the stub script.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes them and clears the stub's variables.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Control: without a list sitesClass is the --sites value (doubtful by default, rules when asked).</summary>
    [Test] procedure T1_ControlSitesClassFollowsSites;
    /// <summary>Under --sites-file the JSON sitesClass is "file", not the unused --sites default.</summary>
    [Test] procedure T2_SitesClassIsFileUnderSitesFile;
    /// <summary>A run cut by --budget-s writes the unasked sites as a --sites-file list beside the sidecar, names it
    /// in the JSON (unaskedFile) and on stderr; the list feeds a second run that asks exactly those sites, and that
    /// COMPLETE run removes the list.</summary>
    [Test] procedure T3_BudgetListsTheUnaskedSites;
    /// <summary>Control: a COMPLETE run writes no list and reports unaskedFile empty.</summary>
    [Test] procedure T4_ControlCompleteRunWritesNoList;
    /// <summary>--sites rules asks the doubtful sites first, then every rule site of a file in one didOpen / didClose,
    /// although two collectors find them in separate walks; no site is lost.</summary>
    [Test] procedure T5_RulesSitesOpenEachFileOnce;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  Winapi.Windows,
  DLT.Paths;

const
  LF = #13#10;
  DB = '_D-RAG\Fx.sqlite';
  UNASKED_LIST = '_D-RAG\Fx.typefacts.unasked.txt';
  CFG = 'Fx.delphilsp.json';
  SCRIPT_FILE = 'stub-script.txt';
  STUB_LOG = 'stub-log.txt';
  LIST_FILE = 'sites.txt';
  HOVER_DELAY_MS = 2500;
  SITES_LISTED = 3;
  EXIT_INCOMPLETE = 3;
  OPENS_RULES = 3;  { doubtful tier FxUnit, FxTwo; rule tier FxTwo (still open, same run of sites), FxUnit; the base opened 5 times }
  RULES_SITES = 10;  { per member: GetFullPath, Format, N, S, TStringList }
  HOVER_KEY = 'textDocument/hover@FxUnit.pas:8:17';
  HOVER_LINKED = '{"contents":{"kind":"markdown","value":"[System.IOUtils.pas:812](file:///System.IOUtils.pas#812)\r\n\r\n```\r\n' +
    'class function TPath.GetFullPath(const Path: string): string\r\n```\r\n\r\n"}}';
  { line 9 col 18 = GetFullPath (a doubtful site); lines 14 / 15 hold the rule sites (Format and its arguments, a cast in a with) }
  SRC_UNIT = 'unit FxUnit;' + LF + 'interface' + LF + 'function Full(const X: string): string;' + LF + 'implementation' + LF + 'uses' + LF +
    '  System.IOUtils, System.SysUtils, System.Classes;' + LF + 'function Full(const X: string): string;' + LF + 'begin' + LF +
    '  Result:= TPath.GetFullPath(X);' + LF + 'end;' + LF + 'procedure Kill(O: TObject; const N: Integer);' + LF + 'var S: string;' + LF +
    'begin' + LF + '  S:= Format(''%d %s'', [N, S]);' + LF + '  with TStringList(O) do Clear;' + LF + 'end;' + LF + 'end.' + LF;
  SRC_DPR = 'program Fx;' + LF + 'uses' + LF + '  FxUnit in ''FxUnit.pas'',' + LF + '  FxTwo in ''FxTwo.pas'';' + LF + 'begin' + LF +
    '  Writeln(Full(Full2(''x'')));' + LF + 'end.' + LF;

function TDLV250TypeFactsBudgetTest.Stub: string;
begin
  Result:= TDLPaths.Repo('tests\autotest\fixtures\lspproxy\Win64\Debug\LspStubServer.exe');
end;

procedure TDLV250TypeFactsBudgetTest.Script(pDelayMs: Integer);
begin
  FFx.Put(SCRIPT_FILE, 'initialize'#9'0'#9'{"capabilities":{"hoverProvider":true}}' + LF + 'shutdown'#9'0'#9'null' + LF +
    HOVER_KEY + #9'0'#9 + HOVER_LINKED + LF + 'textDocument/hover'#9 + pDelayMs.ToString + #9'null' + LF +
    'textDocument/definition'#9'0'#9'null' + LF);
end;

function TDLV250TypeFactsBudgetTest.Run(const pExtra: array of string): TC4Res;
begin
  var Args: TArray<string>:= ['typefacts', '--project', FFx.P('Fx.dpr'), '--db', FFx.P(DB), '--delphi-lsp', Stub, '--json'];
  for var A: string in pExtra do
  begin
    Args:= Args + [A];
  end;
  Result:= FFx.Run(Args);
end;

function TDLV250TypeFactsBudgetTest.Logged(const pMethod: string): Integer;
begin
  Result:= 0;
  if not FileExists(FFx.P(STUB_LOG)) then Exit;
  for var L: string in TFile.ReadAllLines(FFx.P(STUB_LOG)) do
  begin
    if L.StartsWith(pMethod + #9) then
    begin
      Inc(Result);
    end;
  end;
end;

procedure TDLV250TypeFactsBudgetTest.Setup;
begin
  Assert.IsTrue(FileExists(Stub), 'LspStubServer.exe not built: pwsh -File tests\autotest\prepare_battery.ps1 -Only stub');
  FFx:= TC4Fx.Create('v250-typefactsbudget25');
  FFx.Put('FxUnit.pas', SRC_UNIT);
  FFx.Put('FxTwo.pas', SRC_UNIT.Replace('FxUnit', 'FxTwo').Replace('function Full(', 'function Full2(').Replace('procedure Kill(', 'procedure Kill2('));
  FFx.Put('Fx.dpr', SRC_DPR);
  FFx.Put(CFG, '{"settings":{"project":"file:///C%3A/fx/Fx.dpr","dccOptions":"-CC"}}');
  TDirectory.CreateDirectory(FFx.P('_D-RAG'));
  var R: TC4Res:= FFx.Run(['index', '--project', FFx.P('Fx.dpr'), '--db', FFx.P(DB), '--library-db', 'none']);
  Assert.AreEqual(0, R.Code, 'fixture index; ' + R.Out);
  SetEnvironmentVariable('DRAGLINT_STUB_SCRIPT', PChar(FFx.P(SCRIPT_FILE)));
  SetEnvironmentVariable('DRAGLINT_STUB_LOG', PChar(FFx.P(STUB_LOG)));
  Script(0);
end;

procedure TDLV250TypeFactsBudgetTest.TearDown;
begin
  SetEnvironmentVariable('DRAGLINT_STUB_SCRIPT', nil);
  SetEnvironmentVariable('DRAGLINT_STUB_LOG', nil);
  FreeAndNil(FFx);
end;

procedure TDLV250TypeFactsBudgetTest.T1_ControlSitesClassFollowsSites;
begin
  var R: TC4Res:= Run(['--dry-run']);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.AreEqual('doubtful', R.J.GetValue<string>('sitesClass'), R.Out);
  var R2: TC4Res:= Run(['--dry-run', '--sites', 'rules']);
  Assert.AreEqual(0, R2.Code, R2.Out);
  Assert.AreEqual('rules', R2.J.GetValue<string>('sitesClass'), R2.Out);
end;

procedure TDLV250TypeFactsBudgetTest.T2_SitesClassIsFileUnderSitesFile;
begin
  FFx.Put(LIST_FILE, FFx.P('FxUnit.pas') + ':9:18' + LF);
  var R: TC4Res:= Run(['--sites-file', FFx.P(LIST_FILE)]);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.AreEqual('file', R.J.GetValue<string>('sitesClass'), R.Out);
  var R2: TC4Res:= Run(['--sites-file', FFx.P(LIST_FILE), '--dry-run']);
  Assert.AreEqual('file', R2.J.GetValue<string>('sitesClass'), 'dry run too; ' + R2.Out);
end;

procedure TDLV250TypeFactsBudgetTest.T3_BudgetListsTheUnaskedSites;
var
  Listed: TArray<string>;
begin
  Script(HOVER_DELAY_MS);
  FFx.Put(LIST_FILE, FFx.P('FxUnit.pas') + ':9:3' + LF + FFx.P('FxUnit.pas') + ':9:12' + LF + FFx.P('FxUnit.pas') + ':9:18' + LF);
  var R: TC4Res:= Run(['--sites-file', FFx.P(LIST_FILE), '--budget-s', '1']);
  Assert.AreEqual(EXIT_INCOMPLETE, R.Code, 'INCOMPLETE; ' + R.Out);
  var Asked: Integer:= R.J.GetValue<Integer>('asked');
  var Unasked: Integer:= R.J.GetValue<Integer>('unasked');
  Assert.AreEqual(SITES_LISTED, Asked + Unasked, R.Out);
  Assert.IsTrue(Unasked >= 2, 'the budget left sites unasked; ' + R.Out);
  Assert.AreEqual(FFx.P(UNASKED_LIST), R.J.GetValue<string>('unaskedFile'), R.Out);
  Assert.IsTrue(FileExists(FFx.P(UNASKED_LIST)), 'the unasked list is written');
  Assert.IsTrue(R.Out.Contains(FFx.P(UNASKED_LIST)), 'stderr names the list; ' + R.Out);
  Listed:= TFile.ReadAllLines(FFx.P(UNASKED_LIST));
  Assert.AreEqual(Unasked, Integer(Length(Listed)), 'one line per unasked site');
  Assert.AreEqual(FFx.P('FxUnit.pas') + ':9:18', Listed[High(Listed)], 'file:line:col, 1-based, in asking order');
  { the list is a --sites-file: a second run asks exactly the listed sites and, COMPLETE, removes the list }
  Script(0);
  TFile.Delete(FFx.P(STUB_LOG));
  var R2: TC4Res:= Run(['--sites-file', FFx.P(UNASKED_LIST)]);
  Assert.AreEqual(0, R2.Code, R2.Out);
  Assert.AreEqual(Unasked, R2.J.GetValue<Integer>('asked'), R2.Out);
  Assert.AreEqual(Unasked, Logged('textDocument/hover'));
  Assert.IsFalse(FileExists(FFx.P(UNASKED_LIST)), 'a COMPLETE run removes the stale list');
end;

procedure TDLV250TypeFactsBudgetTest.T4_ControlCompleteRunWritesNoList;
begin
  var R: TC4Res:= Run([]);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.IsTrue(R.J.GetValue<Integer>('asked') > 0, R.Out);
  Assert.AreEqual('', R.J.GetValue<string>('unaskedFile'), R.Out);
  Assert.IsFalse(FileExists(FFx.P(UNASKED_LIST)));
end;

procedure TDLV250TypeFactsBudgetTest.T5_RulesSitesOpenEachFileOnce;
begin
  var D: TC4Res:= Run(['--dry-run', '--sites', 'rules']);
  var Sites: Integer:= D.J.GetValue<Integer>('sites');
  Assert.AreEqual(RULES_SITES, Sites, 'the fixture has doubtful and rule sites; ' + D.Out);
  var R: TC4Res:= Run(['--sites', 'rules']);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.AreEqual(Sites, R.J.GetValue<Integer>('asked'), 'no site is lost; ' + R.Out);
  Assert.AreEqual(OPENS_RULES, Logged('textDocument/didOpen'), 'at most one didOpen per member file per tier');
  Assert.AreEqual(OPENS_RULES, Logged('textDocument/didClose'), 'at most one didClose per member file per tier');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV250TypeFactsBudgetTest);

end.
