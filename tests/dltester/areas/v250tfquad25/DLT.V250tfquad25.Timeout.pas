unit DLT.V250tfquad25.Timeout;

/// <summary>2.5 TFQUAD25: a hover DelphiLSP does not answer within --timeout-ms is NOT an answered site. It is
/// reported as timedOut, listed in the unasked --sites-file (resumable) and not stored as a fact.</summary>
/// <remarks>Fixture in the style of area v250typefactsbudget25: Fx.dpr with FxUnit and FxTwo, a scripted LspStubServer as
/// DelphiLSP. The stub answers the hover at FxUnit.pas line 9 col 18 at once; every other hover is answered null after
/// SLOW_MS, so with --timeout-ms below SLOW_MS the hover at 9:3 is never answered in time. Category v250tfquad25.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The verb's handling of a request that times out, against the stub as DelphiLSP.</summary>
  [TestFixture]
  [Category('v250tfquad25')]
  TDLV250TfQuadTimeoutTest = class
  strict private
    FFx: TC4Fx;
    function Stub: string;
    function Run(const pExtra: array of string): TC4Res;
  public
    /// <summary>The project, its index, its settings file, the stub script and a two-site list.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes them and clears the stub's variables.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Control: a hover that is slow but answers within --timeout-ms is asked, answered, and nothing is listed.</summary>
    [Test] procedure T1_ControlSlowAnswerWithinTimeoutIsAnswered;
    /// <summary>A hover not answered within --timeout-ms counts as timedOut and unasked (not error, not asked), the run is
    /// INCOMPLETE and the unasked list names exactly that site.</summary>
    [Test] procedure T2_TimedOutSiteIsUnasked;
    /// <summary>The unasked list resumes: a second run with a patient DelphiLSP asks exactly the timed-out site, is COMPLETE and
    /// removes the list; the answered site is cached, not asked again.</summary>
    [Test] procedure T3_ListedSiteIsAskedAgainAndAnswered;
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
  SCRIPT_FILE = 'stub-script.txt';
  LIST_FILE = 'sites.txt';
  SLOW_MS = 2500;
  SHORT_TIMEOUT_MS = '1500';
  EXIT_INCOMPLETE = 3;
  HOVER_KEY = 'textDocument/hover@FxUnit.pas:8:17';
  HOVER_LINKED = '{"contents":{"kind":"markdown","value":"[System.IOUtils.pas:812](file:///System.IOUtils.pas#812)\r\n\r\n```\r\n' +
    'class function TPath.GetFullPath(const Path: string): string\r\n```\r\n\r\n"}}';
  SRC_UNIT = 'unit FxUnit;' + LF + 'interface' + LF + 'function Full(const X: string): string;' + LF + 'implementation' + LF + 'uses' + LF +
    '  System.IOUtils, System.SysUtils, System.Classes;' + LF + 'function Full(const X: string): string;' + LF + 'begin' + LF +
    '  Result:= TPath.GetFullPath(X);' + LF + 'end;' + LF + 'end.' + LF;
  SRC_DPR = 'program Fx;' + LF + 'uses' + LF + '  FxUnit in ''FxUnit.pas'';' + LF + 'begin' + LF + '  Writeln(Full(''x''));' + LF + 'end.' + LF;

function TDLV250TfQuadTimeoutTest.Stub: string;
begin
  Result:= TDLPaths.Repo('tests\autotest\fixtures\lspproxy\Win64\Debug\LspStubServer.exe');
end;

function TDLV250TfQuadTimeoutTest.Run(const pExtra: array of string): TC4Res;
begin
  var Args: TArray<string>:= ['typefacts', '--project', FFx.P('Fx.dpr'), '--db', FFx.P(DB), '--delphi-lsp', Stub,
    '--sites-file', FFx.P(LIST_FILE), '--json'];
  for var A: string in pExtra do Args:= Args + [A];
  Result:= FFx.Run(Args);
end;

procedure TDLV250TfQuadTimeoutTest.Setup;
begin
  Assert.IsTrue(FileExists(Stub), 'LspStubServer.exe not built: pwsh -File tests\autotest\prepare_battery.ps1 -Only stub');
  FFx:= TC4Fx.Create('v250-tfquad25');
  FFx.Put('FxUnit.pas', SRC_UNIT);
  FFx.Put('Fx.dpr', SRC_DPR);
  FFx.Put('Fx.delphilsp.json', '{"settings":{"project":"file:///C%3A/fx/Fx.dpr","dccOptions":"-CC"}}');
  FFx.Put(LIST_FILE, FFx.P('FxUnit.pas') + ':9:3' + LF + FFx.P('FxUnit.pas') + ':9:18' + LF);
  TDirectory.CreateDirectory(FFx.P('_D-RAG'));
  var R: TC4Res:= FFx.Run(['index', '--project', FFx.P('Fx.dpr'), '--db', FFx.P(DB), '--library-db', 'none']);
  Assert.AreEqual(0, R.Code, 'fixture index; ' + R.Out);
  FFx.Put(SCRIPT_FILE, 'initialize'#9'0'#9'{"capabilities":{"hoverProvider":true}}' + LF + 'shutdown'#9'0'#9'null' + LF +
    HOVER_KEY + #9'0'#9 + HOVER_LINKED + LF + 'textDocument/hover'#9 + SLOW_MS.ToString + #9'null' + LF +
    'textDocument/definition'#9'0'#9'null' + LF);
  SetEnvironmentVariable('DRAGLINT_STUB_SCRIPT', PChar(FFx.P(SCRIPT_FILE)));
end;

procedure TDLV250TfQuadTimeoutTest.TearDown;
begin
  SetEnvironmentVariable('DRAGLINT_STUB_SCRIPT', nil);
  FreeAndNil(FFx);
end;

procedure TDLV250TfQuadTimeoutTest.T1_ControlSlowAnswerWithinTimeoutIsAnswered;
begin
  var R: TC4Res:= Run([]);
  Assert.AreEqual(0, R.Code, R.Out);
  Assert.AreEqual(2, R.J.GetValue<Integer>('asked'), R.Out);
  Assert.AreEqual(0, R.J.GetValue<Integer>('error'), R.Out);
  Assert.AreEqual(0, R.J.GetValue<Integer>('unasked'), R.Out);
  Assert.AreEqual('', R.J.GetValue<string>('unaskedFile'), R.Out);
end;

procedure TDLV250TfQuadTimeoutTest.T2_TimedOutSiteIsUnasked;
begin
  var R: TC4Res:= Run(['--timeout-ms', SHORT_TIMEOUT_MS]);
  Assert.AreEqual(EXIT_INCOMPLETE, R.Code, 'INCOMPLETE; ' + R.Out);
  Assert.AreEqual(1, R.J.GetValue<Integer>('unasked'), 'the timed-out site is unasked; ' + R.Out);
  Assert.AreEqual(1, R.J.GetValue<Integer>('timedOut'), R.Out);
  Assert.AreEqual(0, R.J.GetValue<Integer>('error'), 'a timeout is not an error fact; ' + R.Out);
  Assert.AreEqual(1, R.J.GetValue<Integer>('asked'), 'only the answered hover counts as asked; ' + R.Out);
  Assert.AreEqual(FFx.P(UNASKED_LIST), R.J.GetValue<string>('unaskedFile'), R.Out);
  var Listed: TArray<string>:= TFile.ReadAllLines(FFx.P(UNASKED_LIST));
  Assert.AreEqual(1, Integer(Length(Listed)), 'one site listed');
  Assert.AreEqual(FFx.P('FxUnit.pas') + ':9:3', Listed[0], 'the timed-out site');
end;

procedure TDLV250TfQuadTimeoutTest.T3_ListedSiteIsAskedAgainAndAnswered;
begin
  var R: TC4Res:= Run(['--timeout-ms', SHORT_TIMEOUT_MS]);
  Assert.AreEqual(EXIT_INCOMPLETE, R.Code, 'first run INCOMPLETE; ' + R.Out);
  var R2: TC4Res:= FFx.Run(['typefacts', '--project', FFx.P('Fx.dpr'), '--db', FFx.P(DB), '--delphi-lsp', Stub,
    '--sites-file', FFx.P(UNASKED_LIST), '--json']);
  Assert.AreEqual(0, R2.Code, R2.Out);
  Assert.AreEqual(1, R2.J.GetValue<Integer>('asked'), R2.Out);
  Assert.AreEqual(0, R2.J.GetValue<Integer>('unasked'), R2.Out);
  Assert.IsFalse(FileExists(FFx.P(UNASKED_LIST)), 'a COMPLETE run removes the list');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV250TfQuadTimeoutTest);

end.
