unit DLT.V280ctorcall28.Readers;

/// <summary>2.8 CTORCALL28. The numbers and lists that are made of calls count the calls without parentheses: the response set
/// of a class, the surface of a unit cycle, the graph export, the health report and the `Calls:` line of a doc block; and the
/// two rules that ask which code calls a routine see them.</summary>
/// <remarks>RED on the engine before: the checks that do not start with silent_. worker_unbound is red without the change in
/// DRagLint.V270.WorkerCode (2.7.0 is red), init_library without the one in DRagLint.Lint.InitSections: there 2.7.0 is green,
/// the mark 'parenless-call' of the first 2.8 build made it red. Category v280ctorcall28.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>Each reader of calls against one fixture project.</summary>
  [TestFixture]
  [Category('v280ctorcall28')]
  TDLTV280ctorcall28ReadersTest = class
  strict private
    FRec: TC4Rec;
    FFx: TC4Fx;
    FLib: string;
    function Index(const pFolder: string; pWithLibrary: Boolean): string;
    function Lint(const pDb, pRule, pLibrary: string): string;
    procedure CheckText(const pId, pText, pMust, pMustNot: string);
    procedure CheckMetrics;
    procedure CheckCycle;
    procedure CheckRules;
    procedure CheckBlock(const pId, pFrom, pTo: string; pWithLibrary: Boolean; const pMust, pMustNot: string);
    procedure CheckDocs;
  public
    /// <summary>Indexes the fixtures once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V280ctorcall28ReadersCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths;

const
  AREA = 'v280ctorcall28r';
  FIXTURE = 'tests\dltester\areas\v280ctorcall28\fixture\readers\';
  STAND_INS = 'tests\lint-project\txdialog';
  NO_LIBRARY = 'none';
  RULE_RESPONSE = 'high-response';
  RULE_DIALOG = 'user-input-inside-transaction';
  RULE_INIT = 'heavy-initialization';
  CONFIG = 'config.json';
  CONFIG_TEXT = '{"thresholds":{"high-response":0}}';
  APP_UNIT = 'app\RdApp.pas';
  DOC_ROUTINE = 'RdApp.Stamp';
  FULL_CALLS = 'Calls: LibSize, LibTicks<';
  STALE = 'managed facts block is out of date';

{ Indexes a folder of the fixture; the name of the index. }
function TDLTV280ctorcall28ReadersTest.Index(const pFolder: string; pWithLibrary: Boolean): string;
begin
  Result:= FFx.P(TPath.GetFileName(pFolder) + (if pWithLibrary then '' else '-alone') + '.sqlite');
  if TFile.Exists(Result) then TFile.Delete(Result);
  FFx.Run(['index', FFx.P(pFolder), '--db', Result, '--library-db', (if pWithLibrary then FLib else NO_LIBRARY)]);
end;

function TDLTV280ctorcall28ReadersTest.Lint(const pDb, pRule, pLibrary: string): string;
begin
  Result:= FFx.Run(['lint-all', '--db', pDb, '--library-db', pLibrary, '--json', '--quiet', '--config', FFx.P(CONFIG), '--rule', pRule,
    '--rules-dir', TDLPaths.Repo('rules')]).Out;
end;

procedure TDLTV280ctorcall28ReadersTest.CheckText(const pId, pText, pMust, pMustNot: string);
begin
  FRec.Add(pId, ((pMust = '') or C4Rx(pText, pMust)) and ((pMustNot = '') or not C4Rx(pText, pMustNot)), pText);
end;

procedure TDLTV280ctorcall28ReadersTest.CheckMetrics;
begin
  var Db: string:= Index('app', True);
  { the method itself; Width, Height, LibCount, LibTicks. Not Weight, a property with a getter, and not Taken, a value }
  CheckText('response_set', Lint(Db, RULE_RESPONSE, FLib), 'TResponder has a response set of 5 ', '');
  { LibCount, LibTicks twice, LibSize, CountKeys }
  FFx.Run(['graph', '--db', Db, '--format', 'graphify', '--root', FFx.P('app'), '--output', FFx.P('graph.json')]);
  CheckText('graph_library_calls', FFx.Text('graph.json'), '"no_link":\{"unresolved_calls":0,"library_calls":5,', '');
  CheckText('health_external_calls', FFx.Run(['report', '--db', Db, '--format', 'json']).Out, '"external_calls": 5\b', '');
  CheckText('init_library', Lint(Db, RULE_INIT, FLib), 'RdInit reaches registry \(RdLib\.TRegistry\.CountKeys\)', '');
end;

procedure TDLTV280ctorcall28ReadersTest.CheckCycle;
begin
  var Db: string:= Index('cycle', False);
  var Causes: string:= FFx.Run(['cycles', '--db', Db, '--library-db', NO_LIBRARY, '--edges', '--causes', '--format', 'json']).Out;
  { Spoke.Total and SpokeFree; Spoke.Size is a property }
  CheckText('cycle_call_count', Causes, '(?s)"from":"cyhub","to":"cyspoke"(?:(?!"from":).)*"call_count":2\b', '');
  CheckText('cycle_method_call', FFx.Run(['cycles', '--db', Db, '--library-db', NO_LIBRARY, '--hub', '--format', 'json']).Out,
    '"hub_to_spoke":\{[^}]*"method_call":1\b', '');
end;

procedure TDLTV280ctorcall28ReadersTest.CheckRules;
begin
  FFx.CopyFixture(STAND_INS, 'worker');
  TFile.Delete(FFx.P('worker\uTxDialog.pas'));
  var Found: string:= Lint(Index('worker', False), RULE_DIALOG, NO_LIBRARY);
  { FromMain calls AlsoUnbound of a type the index does not know: it may be this one }
  CheckText('worker_unbound', Found, '"start_line": ?44\b', '');
  CheckText('silent_worker_only', Found, '', '"start_line": ?36\b');
end;

{ The doc block of Stamp with pFrom replaced by pTo, checked against an index with or without the library. }
procedure TDLTV280ctorcall28ReadersTest.CheckBlock(const pId, pFrom, pTo: string; pWithLibrary: Boolean; const pMust, pMustNot: string);
begin
  var Whole: string:= FFx.Text(APP_UNIT);
  FFx.Put(APP_UNIT, Whole.Replace(pFrom, pTo));
  CheckText(pId, FFx.Run(['doc-drift', '--qname', DOC_ROUTINE, '--db', Index('app', pWithLibrary), '--json']).Out, pMust, pMustNot);
  FFx.Put(APP_UNIT, Whole);
end;

procedure TDLTV280ctorcall28ReadersTest.CheckDocs;
begin
  FFx.Run(['document', '--qname', DOC_ROUTINE, '--db', Index('app', True), '--apply', '--no-backup']);
  CheckText('doc_calls', FFx.Text(APP_UNIT), FULL_CALLS, '');
  CheckBlock('silent_drift_same', '', '', True, '', STALE);
  CheckBlock('silent_drift_older_block', FULL_CALLS, 'Calls: LibSize<', True, '', STALE);
  CheckBlock('silent_drift_no_library', '', '', False, '', STALE);
  CheckBlock('drift_missing_call', FULL_CALLS, 'Calls: LibTicks<', True, STALE, '');
  CheckBlock('drift_gone_call', FULL_CALLS, 'Calls: LibGone, LibSize, LibTicks<', True, STALE, '');
end;

procedure TDLTV280ctorcall28ReadersTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FFx:= TC4Fx.Create(AREA);
  try
    for var Folder: string in ['lib', 'app', 'cycle', 'worker'] do
      FFx.CopyFixture(FIXTURE + Folder, Folder);
    FFx.Put(CONFIG, CONFIG_TEXT);
    FLib:= Index('lib', False);
    CheckMetrics;
    CheckCycle;
    CheckRules;
    CheckDocs;
  finally
    FFx.Free;
  end;
end;

procedure TDLTV280ctorcall28ReadersTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV280ctorcall28ReadersTest.V280ctorcall28ReadersCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V280ctorcall28ReadersCheck', [
    'response_set', 'graph_library_calls', 'health_external_calls', 'init_library', 'cycle_call_count', 'cycle_method_call',
    'worker_unbound', 'silent_worker_only', 'doc_calls', 'silent_drift_same', 'silent_drift_older_block', 'silent_drift_no_library',
    'drift_missing_call', 'drift_gone_call']);
  TDUnitX.RegisterTestFixture(TDLTV280ctorcall28ReadersTest);

end.