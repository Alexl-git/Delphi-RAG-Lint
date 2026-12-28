unit DLT.V280json28.Stdout;

/// <summary>2.8 JSON28: every verb and subverb that accepts --json answers with exactly one JSON document on stdout
/// on success and on "nothing found"; a usage error leaves stdout EMPTY, says why on stderr and keeps its exit code, as
/// in 2.7. The RAW stdout is checked, nothing is sliced out of it. An answering run must have written its own
/// document: the safety-net document of DRagLint.CLI.JsonGuard (drag-lint/cli-result/1) fails it.</summary>
/// <remarks>A form is one command line; the tables below are the list of forms. {db}, {pas}, {dpr}, {dproj}, {dir} and
/// {work} are replaced with the fixture's paths. Verbs that change the machine (stop-now, ide-release, mcp-config,
/// protocol register ..) appear only with an unknown flag, which ParseArgs refuses before the verb runs.
/// Category v280json28.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.D2b4.Util;

type
  [TestFixture]
  [Category('v280json28')]
  TDLV280json28Test = class
  strict private
    FW: TD4Fx;
    function Expand(const pForm: string): TArray<string>;
    /// <summary>Runs the forms and returns one line per form that failed.</summary>
    function Failures(const pForms: array of string; const pSuffix: string): string;
    /// <summary>Runs the forms as usage errors and returns one line per form that did not keep stdout empty, say why
    /// on stderr and exit with pExit (0: the exit code of the same form without --json, which is 2 or 3).</summary>
    function UsageFailures(const pForms: array of string; const pSuffix: string; pExit: Integer): string;
  public
    /// <summary>Stages a two-unit project with a dependency cycle, a `with` and an unused private method.</summary>
    [SetupFixture]
    procedure SetupFixture;
    /// <summary>Removes the scratch folder.</summary>
    [TearDownFixture]
    procedure TearDownFixture;
    /// <summary>An unknown flag, every verb and subverb.</summary>
    [Test]
    procedure UnknownFlagKeepsStdoutEmpty;
    /// <summary>A missing required argument, the verbs that do nothing without one.</summary>
    [Test]
    procedure MissingArgumentKeepsStdoutEmpty;
    /// <summary>A successful run writes its own document.</summary>
    [Test]
    procedure SuccessIsOneDocument;
    /// <summary>A run that finds nothing writes its own document.</summary>
    [Test]
    procedure NothingFoundIsOneDocument;
    /// <summary>cycles, find-deadcode, pp-profile and uses-report name their schema.</summary>
    [Test]
    procedure FormerlyIgnoringVerbsNameASchema;
    /// <summary>CONTROL: without --json the same commands still answer in text.</summary>
    [Test]
    procedure TextModeIsUnchanged;
    /// <summary>impact --json: the object with "qname" and "levels".</summary>
    [Test]
    procedure ImpactAnswersJson;
    /// <summary>uses-audit --json: the array --format json writes.</summary>
    [Test]
    procedure UsesAuditAnswersJson;
    /// <summary>find-callees --json: each row keeps its fields and says the file and line of the call.</summary>
    [Test]
    procedure FindCalleesRowsHaveFileAndLine;
    /// <summary>lint-all --json writes the same progress lines to stderr as the plain form; stdout stays one document.</summary>
    [Test]
    procedure LintAllJsonShowsProgress;
    /// <summary>resolve-dbs --project of a project no manifest section includes: one document that says so.</summary>
    [Test]
    procedure ResolveDbsAnswersForAnUnknownProject;
    /// <summary>export enums --output: the summary line counts the enums, not only their values.</summary>
    [Test]
    procedure ExportEnumsCountsTheEnums;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.JSON,
  System.RegularExpressions,
  System.IOUtils,
  DLT.Engine,
  DLT.WorkDir;

const
  EXIT_USAGE_ERROR      = 2;  // the lowest exit code of a refused command line
  EXIT_BAD_COMMAND_LINE = 3;  // an unknown flag
  SHOWN_CHARS     = 80;  // of a stdout quoted in a failure
  SHOWN_DOC_CHARS = 200;
  PING_CALL_LINE  = 21;  // "total:= Ping" in the staged uA.pas

  { verbs that read their own command line: they refuse an unknown flag with exit 2, as in 2.7, not ParseArgs' 3 }
  OWN_PARSER_FORMS: array[0..9] of string = (
    'ai-credential status', 'ai-credential set', 'ask', 'describe', 'init', 'mcp-config', 'migrate-reports',
    'protocol status', 'protocol register', 'protocol unregister');

  { Every verb and subverb of --help, plus the ones dispatch takes without a --help line. }
  ALL_VERBS: array[0..179] of string = (
    'font-report --project {dpr}', 'doc-coverage --db {db}',
    'ai-credential status', 'ai-credential set', 'allow', 'ambiguous-calls', 'arch-diagram', 'ask', 'bench-context',
    'bookmarks', 'bookmarks-restore', 'bookmarks-strip', 'butterfly', 'call-path', 'callgraph', 'change-signature',
    'check-ast', 'check-init', 'check-unit', 'communities', 'compare', 'compile-check', 'context', 'convert-apply',
    'convert-reemit', 'convert-scaffold', 'convert-validate', 'coverage', 'create-enum-helper', 'create-overload',
    'cycles', 'data modules', 'data probe', 'data list', 'data export', 'data resume', 'data discard',
    'datamodule list', 'datamodule report', 'datamodule split', 'deps-report', 'describe', 'diff', 'doc-drift',
    'doc-forget', 'document', 'document-all', 'dump-call-edges', 'dump-refs', 'exception-facts', 'exceptions-sync',
    'explain', 'explorer', 'export enums', 'export obsidian', 'extract-interface', 'extract-method',
    'extract-superclass', 'fb-snapshot', 'find-callees', 'find-deadcode', 'find-unit', 'format', 'forms-csv', 'gain',
    'generate-docs', 'generate-test', 'ghost-check', 'ghost-recover', 'glyph-vacuum', 'graph', 'happens-before',
    'helpers-of', 'hover', 'ide-release', 'impact', 'implementors', 'import-coverage', 'import-log', 'import-tests',
    'index', 'info', 'init', 'lazy-init', 'library-drift', 'link-orm', 'lint', 'lint-all', 'lint-project',
    'lint-tree', 'lsp-stats', 'manifest where', 'manifest migrate', 'map-report', 'mcp-config', 'menu-drift',
    'menu-tree', 'metrics', 'migrate-dbs', 'migrate-reports', 'move-member', 'narrow-param', 'outline', 'overview',
    'pp-profile', 'pr-report', 'preprocess-file', 'project-context', 'project-facts', 'proptree', 'protocol status',
    'protocol register', 'protocol unregister', 'purge-locals', 'query', 'query find-callers', 'query regions',
    'query type-usage', 'query unit-usage', 'query ancestors', 'query descendants', 'query typecat', 'query find',
    'query hints', 'query implementors', 'reconcile-project', 'refresh-findings', 'register-project', 'rename',
    'repo info', 'repo init', 'repo check', 'repo ddl', 'repo gen-orm', 'repo backup', 'repo read-dfm',
    'repo describe', 'repo restore', 'report', 'resolve-dbs', 'resolve-uses', 'reverse-calltree', 'rules',
    'rules disable', 'safe-delete', 'sbom', 'schema', 'selftest', 'settings list', 'settings get', 'settings set',
    'shared-unit', 'shutdown', 'site', 'slice', 'sql', 'stop-now', 'surface', 'syntax-count', 'team-export',
    'team-site', 'tests', 'todos', 'top', 'typeat', 'typefacts', 'unwith', 'usages', 'uses-audit', 'uses-fix',
    'uses-recover', 'uses-report', 'verify-edit', 'verify-index', 'warm-rule-cache', 'wiki', 'wiring',
    'workspace add', 'workspace index', 'workspace status');

  { Required arguments left out: each refuses before it reads or writes anything. }
  MISSING_ARG: array[0..32] of string = (
    'font-report', 'doc-coverage',
    'query', 'query find-callers', 'usages', 'outline', 'context', 'sql', 'explain', 'find-unit', 'safe-delete',
    'rename', 'extract-method', 'move-member', 'create-enum-helper', 'implementors', 'uses-audit', 'uses-fix',
    'convert-apply', 'slice', 'impact', 'surface', 'helpers-of', 'doc-drift', 'find-callees', 'call-path',
    'callgraph', 'exception-facts', 'typeat', 'hover', 'uses-report', 'check-ast', 'preprocess-file');

  SUCCESS: array[0..83] of string = (
    'font-report --project {dpr}', 'doc-coverage --db {db}',
    'query --name TAlpha --db {db}', 'query --qname uA.TAlpha --db {db}', 'query --text total --db {db}',
    'query find-callers --name Ping --db {db}', 'query --kind class --all --db {db}',
    'query --name-like Alp --db {db}', 'query ancestors --name TAlpha --db {db}',
    'query unit-usage --unit uB --db {db}', 'usages --name Ping --db {db}', 'outline --in {pas} --db {db}',
    'rules', 'explain with-statement', 'info --db {db}', 'lint {pas}', 'lint-all --no-budget --db {db} --library-db none',
    'lint-project --db {db} --library-db none', 'todos {dir}', 'top --db {db}', 'arch-diagram --db {db}',
    'schema --db {db}', 'sql --db {db} --query "SELECT name FROM symbols LIMIT 1"', 'overview --db {db}',
    'report --db {db}', 'syntax-count --db {db}', 'metrics --db {db}', 'resolve-dbs', 'find-unit --name TAlpha --in {pas} --db {db}',
    'find-callees --name Run --db {db}', 'ambiguous-calls --db {db}', 'find-deadcode --db {db}',
    'cycles --db {db} --library-db none', 'cycles --db {db} --causes --library-db none',
    'cycles --db {db} --f2047 --library-db none', 'cycles --db {db} --plan --library-db none',
    'pp-profile', 'pp-profile --in {pas}', 'uses-report --db {db} --output {work}\uses.csv',
    'uses-audit {pas} --db {db}', 'convert-apply --unit {pas} --rules {work}\empty.rules --db {db}',
    'index {dir} --db {work}\again.sqlite',
    'context --task "modify uB.TBeta.Ping" --db {db}', 'slice --qname uA.TAlpha.Run --db {db}', 'surface --qname uA.TAlpha --db {db}',
    'impact --qname uB.TBeta.Ping --db {db}', 'hover --qname uA.TAlpha --db {db}', 'typeat {pas}:21:12 --db {db}', 'wiring --qname uA.TAlpha --db {db}',
    'graph --db {db}', 'callgraph --qname uA.TAlpha.Run --db {db}', 'reverse-calltree --qname uB.TBeta.Ping --db {db}',
    'butterfly --qname uA.TAlpha.Run --db {db}', 'call-path --from uA.TAlpha.Run --to uB.TBeta.Ping --db {db}',
    'proptree --qname uA.TAlpha --no-write-back --db {db}', 'exception-facts --target uA.TAlpha.Run --db {db}',
    'doc-drift --qname uA.TAlpha.Run --db {db}', 'check-ast {pas} --db {db}', 'deps-report --db {db}', 'check-init uA.TAlpha.FBeta --db {db}',
    'settings list', 'manifest where', 'library-drift', 'datamodule list --db {db}', 'wiki --list --db {db}', 'ide-release --status',
    'protocol status', 'communities --db {db}', 'gain', 'bookmarks --in {pas}', 'lint --project {dpr} --rule unit-not-in-dpr',
    'reconcile-project {dpr}', 'rename --kind symbol --name uB.TBeta.Ping --to Pong --db {db} --plan',
    'safe-delete --name uA.TAlpha.NeverCalled --db {db}', 'document --qname uA.TAlpha.Run --db {db}', 'query regions --list --db {db}',
    'query typecat --name TAlpha --db {db}', 'query descendants --of TObject --db {db}', 'query --concept alpha --db {db}',
    'purge-locals --db {work}\again.sqlite', 'export enums --db {db}', 'exceptions-sync --db {db}',
    'index --project {dpr} --db {work}\proj.sqlite', 'index --all --config {work}\m.json --dry-run');

  NOTHING_FOUND: array[0..14] of string = (
    'query --name Zzq99 --db {db}', 'query --qname uA.Zzq99 --db {db}', 'query --text zzq99zz --db {db}',
    'query find-callers --name Zzq99 --db {db}', 'query --name-like Zzq99 --db {db}', 'usages --name Zzq99 --db {db}',
    'find-unit --name Zzq99 --in {pas} --db {db}', 'find-callees --name Zzq99 --db {db}',
    'sql --db {db} --query "SELECT name FROM symbols WHERE name = ''Zzq99''"', 'helpers-of TZzq99 --db {db}',
    'query ancestors --name TZzq99 --db {db}', 'query descendants --of TZzq99 --db {db}',
    'find-deadcode --kind property --db {db}', 'todos {work}\nothing', 'implementors --target IZzq99 --db {db}');

  FORMER: array[0..3] of string = (
    'cycles --db {db} --library-db none', 'find-deadcode --db {db}', 'pp-profile', 'uses-report --db {db} --output {work}\u2.csv');

/// <summary>'' when pStdout is exactly one JSON value; pSchema is its "schema" member, '' when it has none.</summary>
function NotOneDocument(const pStdout: string; out pSchema: string): string;
begin
  Result:= '';
  pSchema:= '';
  var Text: string:= pStdout.Trim;
  if Text = '' then Exit('stdout is empty');
  if not CharInSet(Text[1], ['{', '[']) then Exit('stdout starts with text: ' + Text.Substring(0, 60));
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(Text, False, False);
  try
    { ParseJSONValue stops at the end of the value: the bracket that closes it must be the last character }
    var Depth: Integer:= 0;
    var InString: Boolean:= False;
    var I: Integer:= 1;
    while I <= Text.Length do
    begin
      var C: Char:= Text[I];
      if InString then
      begin
        if C = '\' then Inc(I)
        else if C = '"' then InString:= False;
      end
      else if C = '"' then InString:= True
      else if CharInSet(C, ['{', '[']) then Inc(Depth)
      else if CharInSet(C, ['}', ']']) then
      begin
        Dec(Depth);
        if Depth = 0 then Break;
      end;
      Inc(I);
    end;
    if (Doc = nil) or (I < Text.Length) then Exit('not one JSON value: ' + Text.Substring(0, SHOWN_CHARS));
    if Doc is TJSONObject then pSchema:= TJSONObject(Doc).GetValue<string>('schema', '');
  finally
    Doc.Free;
  end;
end;

function TDLV280json28Test.Expand(const pForm: string): TArray<string>;
begin
  Result:= nil;
  var Word: string:= '';
  var Quoted: Boolean:= False;
  for var C: Char in pForm + ' ' do
    if C = '"' then Quoted:= not Quoted
    else if (C = ' ') and not Quoted then
    begin
      if Word <> '' then
        Result:= Result + [Word.Replace('{db}', FW.Db).Replace('{pas}', FW.Pas).Replace('{dir}', FW.Dir)
          .Replace('{work}', FW.Work).Replace('{dpr}', TPath.Combine(FW.Dir, 'P.dpr'))];
      Word:= '';
    end
    else Word:= Word + C;
end;

function TDLV280json28Test.Failures(const pForms: array of string; const pSuffix: string): string;
begin
  Result:= '';
  var Bad: Integer:= 0;
  for var Form: string in pForms do
  begin
    var Run: TDLRunResult:= TDLEngine.Run(Expand(Form + ' --json' + pSuffix), FW.Dir);
    var Schema: string;
    var Why: string:= NotOneDocument(Run.StdOut, Schema);
    if (Why = '') and (Schema = 'drag-lint/cli-result/1') then
      Why:= 'no document of its own (' + Schema + '): ' + Run.StdOut.Trim.Substring(0, SHOWN_DOC_CHARS);
    if Why <> '' then
    begin
      Inc(Bad);
      Result:= Result + #10 + Format('  %s [exit %d] %s', [Form, Run.ExitCode, Why.Replace(#13, ' ').Replace(#10, ' ')]);
    end;
  end;
  if Bad > 0 then Result:= Format('%d of %d forms failed:', [Bad, Length(pForms)]) + Result;
end;

function TDLV280json28Test.UsageFailures(const pForms: array of string; const pSuffix: string; pExit: Integer): string;
begin
  Result:= '';
  var Bad: Integer:= 0;
  for var Form: string in pForms do
  begin
    var Run: TDLRunResult:= TDLEngine.Run(Expand(Form + ' --json' + pSuffix), FW.Dir);
    var Want: Integer:= pExit;
    if (pExit <> 0) and MatchStr(Form, OWN_PARSER_FORMS) then Want:= EXIT_USAGE_ERROR;
    if Want = 0 then Want:= TDLEngine.Run(Expand(Form + pSuffix), FW.Dir).ExitCode;
    if (Run.StdOut.Trim <> '') or (Run.StdErr.Trim = '') or (Run.ExitCode <> Want) or (Run.ExitCode < EXIT_USAGE_ERROR) then
    begin
      Inc(Bad);
      Result:= Result + #10 + Format('  %s [exit %d, want %d] out=%s err=%s', [Form, Run.ExitCode, Want,
        Copy(Run.StdOut.Trim.Replace(#13, ' ').Replace(#10, ' '), 1, SHOWN_CHARS), Copy(Run.StdErr.Trim.Replace(#13, ' ').Replace(#10, ' '), 1, SHOWN_CHARS)]);
    end;
  end;
  if Bad > 0 then Result:= Format('%d of %d forms failed:', [Bad, Length(pForms)]) + Result;
end;

procedure TDLV280json28Test.SetupFixture;
begin
  FW:= TD4.NewFx('js28');
  TD4.Put(FW, 'P.dpr', ['program P;', 'uses', '  uA in ''uA.pas'',', '  uB in ''uB.pas'';', 'begin', 'end.']);
  TD4.Put(FW, 'uA.pas', [
    'unit uA;',
    'interface',
    'uses uB;',
    'type',
    '  TAlpha = class',
    '  private',
    '    FBeta: TBeta;',
    '    procedure NeverCalled;',
    '  public',
    '    procedure Run;',
    '  end;',
    'implementation',
    'procedure TAlpha.NeverCalled;',
    'begin',
    'end;',
    'procedure TAlpha.Run;',
    'var',
    '  total: Integer;',
    'begin',
    '  with FBeta do',
    '    total:= Ping;',
    '  if total < 0 then Exit;',
    'end;',
    'end.']);
  TD4.Put(FW, 'uB.pas', [
    'unit uB;',
    'interface',
    'type',
    '  TBeta = class',
    '    function Ping: Integer;',
    '  end;',
    'implementation',
    'uses uA;',
    'function TBeta.Ping: Integer;',
    'begin',
    '  Result:= SizeOf(TAlpha);',
    'end;',
    'end.']);
  TD4.Put(FW, '..\empty.rules', ['# no rules']);
  TD4.Put(FW, '..\m.none.json', ['{"indexes":{"sections":[]}}']);
  TD4.Put(FW, '..\m.json', ['{"indexes":{"sections":[{"name":"P","include":["' + FW.Dir.Replace('\', '\\') + '"]}]}}']);
  TDirectory.CreateDirectory(TPath.Combine(FW.Work, 'nothing'));
  FW.Pas:= TPath.Combine(FW.Dir, 'uA.pas');
  Assert.AreEqual(0, TD4.IndexProject(FW, 'P.dpr'), 'the fixture did not index');
end;

procedure TDLV280json28Test.TearDownFixture;
begin
  TDLWorkDir.Drop(FW.Work);
end;

procedure TDLV280json28Test.ExportEnumsCountsTheEnums;
begin
  var Fx: TD4Fx:= TD4.NewFx('js28enums');
  try
    TD4.Put(Fx, 'E.dpr', ['program E;', 'uses', '  uE in ''uE.pas'';', 'begin', 'end.']);
    TD4.Put(Fx, 'uE.pas', ['unit uE;', 'interface', 'type', '  TColour = (coRed, coBlue, coGreen);', '  TSide = (sdLeft, sdRight);', 'implementation', 'end.']);
    Assert.AreEqual(0, TD4.IndexProject(Fx, 'E.dpr'), 'the enum fixture did not index');
    var Run: TDLRunResult:= TDLEngine.Run(['export', 'enums', '--db', Fx.Db, '--output', TPath.Combine(Fx.Work, 'enums.sql')], Fx.Dir);
    Assert.Contains(Run.StdOut, 'Wrote 5 enum value row(s) (2 enums)');
  finally
    TDLWorkDir.Drop(Fx.Work);
  end;
end;

procedure TDLV280json28Test.UnknownFlagKeepsStdoutEmpty;
begin
  var Failed: string:= UsageFailures(ALL_VERBS, ' --no-such-flag', EXIT_BAD_COMMAND_LINE);
  Assert.AreEqual('', Failed, Failed);
end;

procedure TDLV280json28Test.MissingArgumentKeepsStdoutEmpty;
begin
  var Failed: string:= UsageFailures(MISSING_ARG, '', 0);
  Assert.AreEqual('', Failed, Failed);
end;
procedure TDLV280json28Test.SuccessIsOneDocument;
begin
  var Failed: string:= Failures(SUCCESS, '');
  Assert.AreEqual('', Failed, Failed);
end;

procedure TDLV280json28Test.NothingFoundIsOneDocument;
begin
  var Failed: string:= Failures(NOTHING_FOUND, '');
  Assert.AreEqual('', Failed, Failed);
end;

procedure TDLV280json28Test.FormerlyIgnoringVerbsNameASchema;
begin
  var Failed: string:= '';
  for var Form: string in FORMER do
  begin
    var Schema: string;
    var Why: string:= NotOneDocument(TDLEngine.Run(Expand(Form + ' --json'), FW.Dir).StdOut, Schema);
    var Verb: string:= Form.Split([' '])[0];
    if (Why <> '') or (Schema <> 'drag-lint/' + Verb + '/1') then Failed:= Failed + #10 + Form + ': schema="' + Schema + '" ' + Why;
  end;
  Assert.AreEqual('', Failed, Failed);
end;

/// <summary>The stdout of one run as a JSON value; the caller frees it. nil when it is not one.</summary>
function ParsedRun(const pArgs: TArray<string>; const pDir: string; out pExit: Integer): TJSONValue;
begin
  var Run: TDLRunResult:= TDLEngine.Run(pArgs, pDir);
  pExit:= Run.ExitCode;
  Result:= TJSONObject.ParseJSONValue(Run.StdOut.Trim);
end;

procedure TDLV280json28Test.ImpactAnswersJson;
begin
  var Code: Integer;
  var Doc: TJSONValue:= ParsedRun(Expand('impact --qname uB.TBeta.Ping --db {db} --json'), FW.Dir, Code);
  try
    Assert.IsTrue((Doc is TJSONObject) and (TJSONObject(Doc).GetValue('levels') is TJSONArray), 'no "levels" array');
    Assert.AreEqual('uB.TBeta.Ping', TJSONObject(Doc).GetValue<string>('qname', ''));
  finally
    Doc.Free;
  end;
end;

procedure TDLV280json28Test.UsesAuditAnswersJson;
begin
  var Code: Integer;
  var Doc: TJSONValue:= ParsedRun(Expand('uses-audit {pas} --db {db} --json'), FW.Dir, Code);
  try
    Assert.IsTrue(Doc is TJSONArray, 'not the array of --format json');
  finally
    Doc.Free;
  end;
end;

procedure TDLV280json28Test.LintAllJsonShowsProgress;
begin
  var Run: TDLRunResult:= TDLEngine.Run(Expand('lint-all --db {db} --json'), FW.Dir);
  var Schema: string;
  Assert.AreEqual('', NotOneDocument(Run.StdOut, Schema));
  Assert.IsTrue(TRegEx.IsMatch(Run.StdErr, 'lint-all: \[\d+/\d+\] \d+% '), 'no per-file progress: ' + Run.StdErr);
  Assert.IsTrue(TRegEx.IsMatch(Run.StdErr, 'lint-all: \d+% project-rules'), 'no tail progress: ' + Run.StdErr);
end;

procedure TDLV280json28Test.FindCalleesRowsHaveFileAndLine;
begin
  var Code: Integer;
  var Doc: TJSONValue:= ParsedRun(Expand('find-callees --qname uA.TAlpha.Run --db {db} --json'), FW.Dir, Code);
  try
    Assert.IsTrue((Doc is TJSONArray) and (TJSONArray(Doc).Count > 0), 'no rows');
    var Row: TJSONObject:= TJSONArray(Doc).Items[0] as TJSONObject;
    Assert.AreEqual('uB.TBeta.Ping', Row.GetValue<string>('target_qname', ''));
    Assert.IsTrue(Row.GetValue('confidence') <> nil, 'confidence is gone');
    Assert.IsTrue(Row.GetValue('resolution') <> nil, 'resolution is gone');
    Assert.AreEqual('uA.pas', ExtractFileName(Row.GetValue<string>('file', '').Replace('/', '\')), 'file of the call');
    Assert.AreEqual(PING_CALL_LINE, Row.GetValue<Integer>('line', 0), 'line of the call');
  finally
    Doc.Free;
  end;
end;

procedure TDLV280json28Test.ResolveDbsAnswersForAnUnknownProject;
begin
  var Code: Integer;
  var Doc: TJSONValue:= ParsedRun(Expand('resolve-dbs --project {dpr} --config {work}\m.none.json --json'), FW.Dir, Code);
  try
    Assert.IsTrue(Doc is TJSONObject, 'not one object');
    var Answer: TJSONObject:= TJSONObject(Doc);
    Assert.AreEqual(2, Code, 'the exit code of before');
    Assert.AreEqual('drag-lint/resolve-dbs/1', Answer.GetValue<string>('schema', ''));
    Assert.AreEqual('project-not-in-manifest', Answer.GetValue<string>('error', ''));
    Assert.EndsWith('\_D-RAG\P.sqlite', Answer.GetValue<string>('convention_db', ''));
    Assert.IsFalse(Answer.GetValue<Boolean>('convention_db_exists', True), 'nothing was built there');
  finally
    Doc.Free;
  end;
end;

procedure TDLV280json28Test.TextModeIsUnchanged;
begin
  Assert.Contains(TDLEngine.Run(Expand('find-deadcode --db {db}'), FW.Dir).StdOut, 'dead-code candidate');
  Assert.Contains(TDLEngine.Run(Expand('pp-profile --in {pas}'), FW.Dir).StdOut, 'platform=');
  Assert.Contains(TDLEngine.Run(Expand('cycles --db {db} --library-db none'), FW.Dir).StdOut, '[2 units]');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV280json28Test);

end.
