unit DLT.V270console27.Show;

/// <summary>DRagLint.Console.Show: what --show may run, how it is completed, and where the answer belongs.</summary>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Pure cases, no window.</summary>
  [TestFixture]
  [Category('v270console27')]
  TDLTV270Console27ShowTest = class
  public
    /// <summary>A command that reads runs; the open project's index is added when it names none.</summary>
    [Test] procedure Reads_GetTheOpenProjectsIndex;
    /// <summary>A command that names its own index keeps it (positive control of the completion).</summary>
    [Test] procedure Reads_KeepTheirOwnIndex;
    /// <summary>ask goes to the Charts tab, with --plain and the project.</summary>
    [Test] procedure Ask_IsAChart;
    /// <summary>A verb that writes, a verb nobody knows, and no command at all are refused.</summary>
    [Test] procedure Verbs_NotOnTheListAreRefused;
    /// <summary>Over every verb the engine has (its --help plus the unadvertised ones of docs-sync-exemptions.tsv): only the reviewed reading verbs run.</summary>
    /// <remarks>A new verb is refused until somebody adds it to the list of the console AND to the one of this test.</remarks>
    [Test] procedure RealVerbs_OnlyReviewedReadersRun;
    /// <summary>A reading verb with a flag that writes, opens a program or calls a model is refused, in every spelling.</summary>
    [Test] procedure Flags_NotOnTheListAreRefused;
    /// <summary>A quoted value with a quote or an escaped quote inside cannot smuggle a flag in.</summary>
    [Test] procedure Quotes_CannotHideAFlag;
    /// <summary>Paths with blanks survive the round trip.</summary>
    [Test] procedure Values_WithBlanksStayWhole;
    /// <summary>WithFlag replaces the first value or adds the flag; FlagValue reads both spellings.</summary>
    [Test] procedure Flags_AreReadAndReplaced;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.Process,
  DLT.T4gs3.DocsHarvest,
  DRagLint.Console.Show;

const
  DB = 'C:\My Work\App.sqlite';
  PROJECT = 'C:\My Work\App.dproj';

procedure TDLTV270Console27ShowTest.Reads_GetTheOpenProjectsIndex;
var
  Plan: TDLShowPlan;
begin
  Plan := PlanShow('drag-lint query --name Foo', PROJECT, DB);
  Assert.AreEqual('', Plan.Refusal);
  Assert.AreEqual('query --name Foo --db "' + DB + '" --json', Plan.Args);
  Assert.IsTrue(Plan.View = svList, 'a list');
  Plan := PlanShow('outline --in uFoo.pas', PROJECT, DB);
  Assert.AreEqual('outline --in uFoo.pas --db "' + DB + '"', Plan.Args);
  Assert.IsTrue(Plan.View = svFile, 'the Current file tab');
  Assert.IsTrue(PlanShow('hover --name Foo', PROJECT, DB).View = svText, 'text');
end;

procedure TDLTV270Console27ShowTest.Reads_KeepTheirOwnIndex;
begin
  Assert.AreEqual('usages --name X --db o.sqlite --json', PlanShow('usages --name X --db o.sqlite', PROJECT, DB).Args);
  Assert.AreEqual('lint-all --project o.dproj --json', PlanShow('lint-all --project o.dproj --json', PROJECT, DB).Args);
end;

procedure TDLTV270Console27ShowTest.Ask_IsAChart;
var
  Plan: TDLShowPlan;
begin
  Plan := PlanShow('ask butterfly --target U.TFoo.Bar', PROJECT, DB);
  Assert.AreEqual('ask butterfly --target U.TFoo.Bar --db "' + DB + '" --project "' + PROJECT + '" --plain', Plan.Args);
  Assert.IsTrue(Plan.View = svChart, 'a chart');
  Assert.AreEqual('butterfly', AskQuestionOf(Plan.Args));
  Assert.AreEqual('cycles', AskQuestionOf('ask --question cycles --target project'));
  Assert.AreEqual('', AskQuestionOf('query --name ask'));
end;

procedure TDLTV270Console27ShowTest.Verbs_NotOnTheListAreRefused;
var
  Command: string;
begin
  for Command in ['', 'drag-lint', 'index --project a.dproj', 'format a.pas', 'purge-locals', 'font-replace --from A --to B', 'describe x',
    'serve', 'rename --name A', 'protocol register', 'rules disable x', 'settings set a b', 'stop-now', 'brand-new-verb',
    'rule-check a.dlrule.json --db a.sqlite', 'rule-allow --db a.sqlite', 'rule-allow --db a.sqlite --dry-run'] do
  begin
    Assert.AreNotEqual('', PlanShow(Command, PROJECT, DB).Refusal, 'refused: ' + Command);
    Assert.AreEqual('', PlanShow(Command, PROJECT, DB).Args, 'nothing to run: ' + Command);
  end;
end;

procedure TDLTV270Console27ShowTest.RealVerbs_OnlyReviewedReadersRun;
const
  { reviewed 2026-12-24: without a flag off the console's list none of them writes a source, a report or a setting; lint and lint-all may
    refresh a stale index first; rule-check without a file only opens the tab Own rules.
    component-report 2026-12-28: opens its indexes read-only; its one writing flag, --output, is not on the list
    run-order 2026-12-30: opens no index; writes only the file of --output (--html needs it), which is not on the list }
  REVIEWED: array[0..48] of string = ('run-order', 'flow', 'font-report', 'component-report', 'site', 'ambiguous-calls', 'ask', 'butterfly', 'call-path', 'callgraph', 'check-init', 'communities',
    'context', 'coverage', 'cycles', 'deps-report', 'doc-drift', 'exception-facts', 'explain', 'find-callees', 'find-deadcode', 'find-unit',
    'happens-before', 'helpers-of', 'hover', 'impact', 'implementors', 'info', 'lint', 'lint-all', 'lint-project', 'metrics', 'outline',
    'overview', 'query', 'report', 'resolve-dbs', 'reverse-calltree', 'schema', 'slice', 'sql', 'surface', 'todos', 'top', 'typeat',
    'usages', 'uses-audit', 'wiring', 'rule-check');
  MIN_VERBS = 100;  { a harvest that finds fewer read the help wrongly }
  EXEMPT_VERB = 'verb'#9;
var
  Verbs: TArray<string>;
  Verb: string;
  Line: string;
  Runs: string;
  Gone: string;
begin
  Verbs := TT4gDocsHarvest.HelpVerbList(TDLProcess.Run(TDLPaths.EngineExe, ['--help'], TDLPaths.Repo('')).StdOut);
  Assert.IsTrue(Length(Verbs) >= MIN_VERBS, 'verbs in the help: ' + IntToStr(Length(Verbs)));
  for Line in TFile.ReadAllLines(TDLPaths.Repo('tests\dltester\parity\docs-sync-exemptions.tsv')) do
    if Line.StartsWith(EXEMPT_VERB) then
      Verbs := Verbs + [Line.Split([#9])[1]];
  Runs := '';
  for Verb in Verbs do
    if (PlanShow(Verb, PROJECT, DB).Refusal = '') and not MatchText(Verb, REVIEWED) then
      Runs := Runs + ' ' + Verb;
  Assert.AreEqual('', Runs, 'run by --show without a review');
  Gone := '';
  for Verb in REVIEWED do
    if (PlanShow(Verb, PROJECT, DB).Refusal <> '') or not MatchText(Verb, Verbs) then
      Gone := Gone + ' ' + Verb;
  Assert.AreEqual('', Gone, 'reviewed, but refused or no verb of the engine');
end;

procedure TDLTV270Console27ShowTest.Flags_NotOnTheListAreRefused;
var
  Command: string;
begin
  for Command in ['lint a.pas --fix --apply', 'lint a.pas --APPLY', 'cycles --apply=1', 'query --name X --output c:\x', 'query --name X -o y',
    'ask butterfly --target X --open', 'ask butterfly --target X --describe', 'ask butterfly --target X --out-root c:\x',
    'report --render c:\x', 'lint a.pas --brand-new-flag', 'lint a.pas "--apply"'] do
    Assert.Contains(PlanShow(Command, PROJECT, DB).Refusal, 'flag', Command);
  Assert.AreEqual('', PlanShow('lint a.pas', PROJECT, DB).Refusal, 'positive control: the same verb without the flag runs');
end;

procedure TDLTV270Console27ShowTest.Quotes_CannotHideAFlag;
begin
  Assert.AreNotEqual('', PlanShow('query --text "a\" --apply "', PROJECT, DB).Refusal, 'an escaped quote');
  Assert.AreNotEqual('', PlanShow('query --db "C:\x\" --apply', PROJECT, DB).Refusal, 'a backslash before the closing quote');
  Assert.AreEqual('', PlanShow('query --text "a --apply b"', PROJECT, DB).Refusal, 'positive control: a flag inside a longer text is text');
end;

procedure TDLTV270Console27ShowTest.Values_WithBlanksStayWhole;
var
  Parts: TArray<string>;
begin
  Parts := SplitArgs(PlanShow('query --text "two words" --db "C:\a b\c.sqlite"', '', '').Args);
  Assert.AreEqual(6, Integer(Length(Parts)));
  Assert.AreEqual('two words', Parts[2]);
  Assert.AreEqual('C:\a b\c.sqlite', Parts[4]);
end;

procedure TDLTV270Console27ShowTest.Flags_AreReadAndReplaced;
begin
  Assert.AreEqual('ask q --target "N M" --depth 3', WithFlag('ask q --target Old --depth 3', '--target', 'N M'));
  Assert.AreEqual('ask q --target=New', WithFlag('ask q --target=Old', '--target', 'New'));
  Assert.AreEqual('ask q --target New', WithFlag('ask q', '--target', 'New'));
  Assert.AreEqual('3', FlagValue('ask q --depth 3', '--depth'));
  Assert.AreEqual('3', FlagValue('ask q --depth=3', '--depth'));
  Assert.AreEqual('', FlagValue('ask q --depth', '--depth'));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV270Console27ShowTest);

end.