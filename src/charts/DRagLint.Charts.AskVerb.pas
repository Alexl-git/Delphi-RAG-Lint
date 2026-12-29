unit DRagLint.Charts.AskVerb;

(* `drag-lint ask` -- ONE command that asks a report question and prints the answer as text:
  the engine's own twin of charts\src\Ask-Report.ps1, with the same arguments, the same
  output and the same exit codes.

  WHAT IT DOES, IN Ask-Report's ORDER.
    1. the question: one of the 27 ids (case-insensitive, then lower-cased, Ask-Report R13).
    2. the PROJECT index: --db as given, else the engine's own `resolve-dbs --project` /
       `--in` (when --in names several indexes, the one report-pairs.json pairs is taken).
       The engine is asked as a child process, exactly as Ask-Report asks it, so the --in
       membership probe and its ordering are the CLI's own and are not copied here.
    3. the SERVER / SQL / counterpart indexes the question reads come from report-pairs.json
       unless --server-db / --sql-db / --counterpart-db name them; a pairing-file path must
       still be one the manifest configures.
    4. freshness: every index it will read is probed (DRagLint.Index.Freshness); a stale one
       stops the run with exit 3 and the exact incremental reindex command, unless
       --allow-stale. It never indexes anything itself.
    5. the answer comes from a producer: TDelphiProducer, in-process for every question, on
       the LIVE index (owner ruling 2026-10-14). There is no PowerShell fallback (removed
       2026-10-18): pwsh is never started.
    6. stdout: --plain prints exactly what Ask-Report -Plain prints; the default prints the
       DocInsight remarks block (DRagLint.Charts.DocInsight), exactly what Ask-Report's
       default mode printed. --open opens the bundle's index.html.

  Exit codes (Ask-Report's): 0 answered; 1 the question refused or failed; 2 setup (usage,
  the indexes could not be resolved); 3 an index is stale. Every refusal is ONE stderr text
  starting 'ask-report: ' -- the prefix the IDE plugin and the DocInsight formatter key on --
  and nothing is printed on stdout for it. *)

interface

uses
  DRagLint.Charts.ReportHeader, DRagLint.Charts.Producer, DRagLint.Ai.Credentials, DRagLint.Ai.Describe;

const
  /// <summary>Exit code: answered.</summary>
  ASK_VERB_EXIT_ANSWERED = 0;
  /// <summary>Exit code: the question refused or failed (Ask-Report's 1).</summary>
  ASK_VERB_EXIT_REFUSED = 1;
  /// <summary>Exit code: usage or setup -- the indexes could not be resolved (Ask-Report's 2).</summary>
  ASK_VERB_EXIT_SETUP = 2;
  /// <summary>Exit code: an index is stale (Ask-Report's 3).</summary>
  ASK_VERB_EXIT_STALE = 3;
  /// <summary>The prefix of every refusal and note on stderr, shared with Ask-Report.ps1.</summary>
  ASK_VERB_ERR_PREFIX = 'ask-report: ';

type
  /// <summary>Receives one output line (no line end).</summary>
  /// <param name="pLine">The line.</param>
  TAskWriter = reference to procedure(const pLine: string);

  /// <summary>The parsed arguments of `drag-lint ask`.</summary>
  /// <remarks>
  /// A value record. A numeric argument is kept as typed ('' = not given), so the
  /// COMMAND line names exactly what was asked; ParseAskArgs has already checked it is an
  /// integer.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Charts.AskVerb.pas) ?, DRagLint.Charts.AskVerb.ApplySwitch (DRagLint.Charts.AskVerb.pas) ?, DRagLint.Charts.AskVerb.ApplyValue (DRagLint.Charts.AskVerb.pas) ?, DRagLint.Charts.AskVerb.AskFactsCap (DRagLint.Charts.AskVerb.pas) ?, DRagLint.Charts.AskVerb.ParseAskArgs (DRagLint.Charts.AskVerb.pas) (+6 more)</para>
  /// <para>Used in units: DRagLint.Charts.AskVerb</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TAskVerbArgs = record
    /// <summary>The question id as typed (positional, or --question).</summary>
    Question     : string;
    /// <summary>--target: the selection.</summary>
    Target       : string;
    /// <summary>--to: routine B of the path question.</summary>
    ToRoutine    : string;
    /// <summary>--project: the project file whose index answers.</summary>
    Project      : string;
    /// <summary>--in: any unit or form of the project.</summary>
    InFile       : string;
    /// <summary>--db: the project index, skipping resolution (never its freshness check).</summary>
    DbPath       : string;
    /// <summary>--server-db: the SERVER index of round-trip / lands-where.</summary>
    ServerDb     : string;
    /// <summary>--sql-db: the SQL-script index.</summary>
    SqlDb        : string;
    /// <summary>--counterpart-db: the other side of crosses-boundary.</summary>
    CounterpartDb: string;
    /// <summary>--control: event-wiring's control.</summary>
    Control      : string;
    /// <summary>--mode: member access mode (write, read, both).</summary>
    Mode         : string;
    /// <summary>--depth, as typed.</summary>
    Depth        : string;
    /// <summary>--cap, as typed.</summary>
    Cap          : string;
    /// <summary>--surface-cap, as typed.</summary>
    SurfaceCap   : string;
    /// <summary>--max-rows, as typed.</summary>
    MaxRows      : string;
    /// <summary>--since: change-coupling's and knowledge-map's start of history, a revision or YYYY-MM-DD; '' = all.</summary>
    Since        : string;
    /// <summary>--min-support, as typed: change-coupling's minimum shared commits.</summary>
    MinSupport   : string;
    /// <summary>--coverage-db: risk's index that holds the imported coverage and test results (the test project's); '' = --db.</summary>
    CoverageDb   : string;
    /// <summary>--out-root: where the bundle folder is made; '' = %TEMP%\drag-lint-reports.</summary>
    OutRoot      : string;
    /// <summary>--pairs-file: the report-pairs.json; '' = ResolveReportPairsFile.</summary>
    PairsFile    : string;
    /// <summary>The engine asked for resolve-dbs and named in a reindex command; '' = the
    /// running executable. Not a command-line flag (tests set it).</summary>
    Engine       : string;
    /// <summary>--allow-stale: answer from a stale index, with a note.</summary>
    AllowStale   : Boolean;
    /// <summary>--plain: the plain answer instead of the DocInsight block.</summary>
    Plain        : Boolean;
    /// <summary>--open: open the bundle's index.html.</summary>
    Open         : Boolean;
    /// <summary>--describe: after the chart is drawn, add a labelled AI description (aiDescribe must be on in settings.json).</summary>
    Describe     : Boolean;
    /// <summary>--describe-dry-run: print exactly what would be sent to the model and where; send and write nothing.</summary>
    DescribeDryRun: Boolean;
    /// <summary>The model transport; nil = the real OpenAI-compatible HTTP one. Not a command-line flag (tests set it).</summary>
    DescribeTransport: IAiTransport;
    /// <summary>The credential store; nil = Windows Credential Manager. Not a command-line flag (tests set it).</summary>
    DescribeStore: IAiCredentialStore;
    /// <summary>The settings.json holding aiDescribe; '' = %APPDATA%\drag-lint\settings.json. Not a command-line flag (tests set it).</summary>
    SettingsPath : string;
    /// <summary>The byte cap of the facts packet (aiDescribe.maxFactsBytes); 0 = the default. Read from settings.json by the verb, not a command-line flag.</summary>
    FactsMaxBytes: Integer;
    /// <summary>--resolve-only: print the indexes it would use and stop.</summary>
    ResolveOnly  : Boolean;
    /// <summary>2.2 LSPLINT --dl-only: the chart reads DL call edges alone (the lsp edges of DelphiLSP facts are hidden).</summary>
    DlOnly       : Boolean;
    /// <summary>--help / -h.</summary>
    Help         : Boolean;
    /// <summary>2.8 ASK28 --json: stdout is one drag-lint/ask/1 document for exit 0 and 1; nothing for 2 and 3.</summary>
    Json         : Boolean;
    /// <summary>2.9 KNOWMAP29 --html: knowledge-map as one page on stdout.</summary>
    Html         : Boolean;
    /// <summary>--if-leaves: knowledge-map's person who leaves; '' = not asked.</summary>
    IfLeaves     : string;
    /// <summary>--no-names: knowledge-map shows letters instead of names.</summary>
    NoNames      : Boolean;
    /// <summary>Receives the answer as data for --json; nil = not asked. Not a command-line flag.</summary>
    OnReport     : TAskWriter;
  end;
/// <summary>Parses the arguments that follow the verb.</summary>
/// <param name="pArgv">The tokens after `ask`, in order.</param>
/// <param name="pArgs">The parsed arguments; Default(TAskVerbArgs) plus what was given.</param>
/// <param name="pError">'' on success; otherwise what is wrong, in one line.</param>
/// <returns>False for an unknown flag, a flag without its value, a second positional token,
/// or a --depth / --cap / --surface-cap / --max-rows that is not an integer.</returns>
/// <remarks>
/// The first token that is not a flag is the question; --question names it too.
/// Flags are case-sensitive, as every other engine flag. Pure; thread-safe.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Charts.AskVerb.RunAskVerbFromCommandLine (DRagLint.Charts.AskVerb.pas)</para>
/// <para>Calls: Default, DRagLint.Charts.AskVerb.ApplySwitch, DRagLint.Charts.AskVerb.ApplyValue, DRagLint.Charts.AskVerb.FindFlag, DRagLint.Charts.AskVerb.NormaliseAskQuestion, DRagLint.Core.CliError.UnknownOptionText, System.SysUtils.Trim, System.SysUtils.TryStrToInt, System.SysUtils.TStringHelper.StartsWith/1</para>
/// <para>Returns: True</para>
/// <para>Complexity: 16 (cyclomatic, outer body), 34 lines (full implementation)</para>
/// <para>Mutates: pArgs (out), pError (out)</para>
/// <seealso cref="DRagLint.Charts.AskVerb.ApplySwitch"/>
/// <seealso cref="DRagLint.Charts.AskVerb.ApplyValue"/>
/// <seealso cref="DRagLint.Charts.AskVerb.FindFlag"/>
/// <seealso cref="DRagLint.Charts.AskVerb.NormaliseAskQuestion"/>
/// <seealso cref="DRagLint.Core.CliError.UnknownOptionText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ParseAskArgs(const pArgv: TArray<string>; out pArgs: TAskVerbArgs; out pError: string): Boolean;

/// <summary>Matches a typed question id against the 26 the chart pipeline accepts.</summary>
/// <param name="pTyped">The id as typed, any case.</param>
/// <param name="pId">The matched id, lower case; '' when there is none.</param>
/// <returns>True when the id is known.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Charts.AskVerb.ParseAskArgs (DRagLint.Charts.AskVerb.pas), DRagLint.Charts.AskVerb.RunAskCore (DRagLint.Charts.AskVerb.pas)</para>
/// <para>Calls: DRagLint.Charts.Question.QuestionIds, System.SysUtils.SameText/2, System.SysUtils.TStringHelper.ToLower/0</para>
/// <para>Returns: True; False</para>
/// <para>Mutates: pId (out)</para>
/// <seealso cref="DRagLint.Charts.Question.QuestionIds"/>
/// <seealso cref="System.SysUtils.SameText"/>
/// <seealso cref="System.SysUtils.TStringHelper.ToLower"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function NormaliseAskQuestion(const pTyped: string; out pId: string): Boolean;

/// <summary>The reason `ask --in` gives when no index covers the unit.</summary>
/// <param name="pFile">The unit's full path.</param>
/// <param name="pExit">The exit code of resolve-dbs --in.</param>
/// <returns>'no index covers FILE (resolve-dbs --in, exit N) -- ' and the remedy: register-project --apply, then the index
/// command it prints; for a registered project --project.</returns>
/// <remarks>The IDE plugin recognises the text before ' -- ' (ReportText.UnindexedFileOf) and offers the remedy itself.</remarks>
function UnindexedFileMessage(const pFile: string; pExit: Integer): string;  // dl:ok unused-public-symbol@7240 -- REVIEWED 2026-12-25 INT27: the tests of the plugin compare against this text

/// <summary>The question and its explicit arguments, as the answer's COMMAND line names them.</summary>
/// <param name="pArgs">The parsed arguments; Question must already be normalised.</param>
/// <returns>Target, To, Project (full path) or else In (full path), Depth, Cap, SurfaceCap,
/// Control, Mode, MaxRows -- each only when given. Never an index override or a display
/// switch (Ask-Report's Get-ReportCommandLine, header contract H2).</returns>
/// <remarks>
/// The names are the canonical ones of DRagLint.Charts.ReportHeader; the answer prints
/// them in CLI style, i.e. as this verb's own flags (--target, --to, --project, --in, --depth,
/// --cap, --surface-cap, --control, --mode, --max-rows), so a printed COMMAND line names the
/// flags that ask the same question again.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Charts.AskVerb.AnswerKnowledge (DRagLint.Charts.AskVerb.pas), DRagLint.Charts.AskVerb.RunAskCore (DRagLint.Charts.AskVerb.pas)</para>
/// <para>Calls: Default, DRagLint.Charts.AskVerb.AddArg, System.SysUtils.ExpandFileName, System.SysUtils.IntToStr/1</para>
/// <para>Returns: Default(TReportCommand)</para>
/// <seealso cref="DRagLint.Charts.AskVerb.AddArg"/>
/// <seealso cref="System.SysUtils.ExpandFileName"/>
/// <seealso cref="System.SysUtils.IntToStr"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function AskCommandOf(const pArgs: TAskVerbArgs): TReportCommand;

/// <summary>The byte cap of the facts packet for one ask: the explicit argument, else aiDescribe.maxFactsBytes from settings.json, else the default.</summary>
/// <param name="pArgs">The parsed arguments (FactsMaxBytes, SettingsPath).</param>
/// <param name="pWarning">'' or the one-line warning when settings.json is malformed (the default cap is used then).</param>
/// <returns>The cap in bytes; never 0.</returns>
/// <remarks>Reads the settings through the per-process cache (LoadAiDescribeSettingsCached): a verb that also needs the describe settings parses the file once.</remarks>
function AskFactsCap(const pArgs: TAskVerbArgs; out pWarning: string): Integer;

/// <summary>Runs `drag-lint ask`.</summary>
/// <param name="pArgs">The parsed arguments.</param>
/// <param name="pProducer">The producer to answer with; nil = TDelphiProducer (live indexes
/// allowed, bundle under pArgs.OutRoot).</param>
/// <param name="pOut">Receives each stdout line.</param>
/// <param name="pErr">Receives each stderr line.</param>
/// <returns>0 answered, 1 refused or failed, 2 usage or setup, 3 stale index.</returns>
/// <remarks>
/// Never raises: an unexpected exception is a refusal (exit 1) with its message.
/// On exit 3 the 'ask-report: ' prose is followed by one machine-readable line
/// error[stale-index]: ask: ... (DRagLint.Core.CliError, A14); run_cli_error_reason.ps1.
/// The producer is called with every index resolved and AllowStale True (freshness is checked
/// here first). Not thread-safe: the in-process producer touches the process environment.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Charts.AskVerb.RunAskAsJson (DRagLint.Charts.AskVerb.pas), DRagLint.Charts.AskVerb.RunAskVerbFromCommandLine (DRagLint.Charts.AskVerb.pas)</para>
/// <para>Calls: DRagLint.Charts.AskVerb.RunAskCore, DRagLint.Charts.AskVerb.WriteText, DRagLint.CLI.EdgeMode.SetDlOnlyEdges, DRagLint.Core.CliError.CliErrorLine, pErr, Pos</para>
/// <para>Returns: RunAskCore(pArgs, pProducer, pOut, pErr); E.Code; ASK_VERB_EXIT_REFUSED</para>
/// <para>Catches: EAskStop (swallowed); Exception (swallowed)</para>
/// <seealso cref="DRagLint.Charts.AskVerb.RunAskCore"/>
/// <seealso cref="DRagLint.Charts.AskVerb.WriteText"/>
/// <seealso cref="DRagLint.CLI.EdgeMode.SetDlOnlyEdges"/>
/// <seealso cref="DRagLint.Core.CliError.CliErrorLine"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RunAsk(const pArgs: TAskVerbArgs; const pProducer: IReportProducer;
  const pOut, pErr: TAskWriter): Integer;

/// <summary>The engine entry point: parses ParamStr(2..) and runs the verb on the console.</summary>
/// <returns>The exit code RunAsk returns; 2 for a usage error, 0 for --help.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RunCommand (DRagLint.CLI.pas)</para>
/// <para>Calls: DRagLint.Charts.AskVerb.AskUsage, DRagLint.Charts.AskVerb.ParseAskArgs, DRagLint.Charts.AskVerb.RunAsk, DRagLint.Charts.AskVerb.RunAskAsJson, DRagLint.Core.CmdArgs.ParamCount, DRagLint.Core.CmdArgs.ParamStr, Writeln</para>
/// <para>Returns: ASK_VERB_EXIT_SETUP</para>
/// <seealso cref="DRagLint.Charts.AskVerb.AskUsage"/>
/// <seealso cref="DRagLint.Charts.AskVerb.ParseAskArgs"/>
/// <seealso cref="DRagLint.Charts.AskVerb.RunAsk"/>
/// <seealso cref="DRagLint.Charts.AskVerb.RunAskAsJson"/>
/// <seealso cref="DRagLint.Core.CmdArgs.ParamCount"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RunAskVerbFromCommandLine: Integer;

implementation

uses
  DRagLint.Core.CmdArgs, DRagLint.CLI.RenewHint,
  System.SysUtils, System.IOUtils, System.JSON, System.StrUtils
  , DRagLint.Core.Interfaces, DRagLint.Storage.SQLite, DRagLint.Index.Freshness
  , DRagLint.Core.CliError  // dl:unit DRagLint.Core.CliError accepted -- the stale-index reason constant travels with CliErrorLine, which formats it
  , DRagLint.Charts.DocInsight, DRagLint.Charts.Render
  , DRagLint.Charts.AskJson { 2.8 ASK28: ask --json }
  , DRagLint.Charts.Overload { 2.8 ASK28: the note about one overload of several }
  , DRagLint.Charts.Question
  , DRagLint.Charts.Q.KnowledgeMap // dl:unit DRagLint.Charts.Q.KnowledgeMap accepted -- its id and argument names belong to the question
  , DRagLint.Report.KnowledgeText, DRagLint.Report.KnowledgeHtml { 2.9 KNOWMAP29 }
  , DRagLint.Charts.Producer.Delphi, DRagLint.Charts.Pairs, DRagLint.Charts.Tools
  , DRagLint.CLI.EdgeMode { 2.2 LSPLINT: --dl-only and the edge census line every chart run prints }
  ;

const
  CRLF = #13#10;
  DRAG_DIR = '_D-RAG';
  SHELL_HTML = 'index.html';
  Q_ROUND_TRIP = 'round-trip';
  Q_LANDS_WHERE = 'lands-where';
  Q_CONSUMERS = 'consumers';
  Q_FEEDS_FROM = 'feeds-from';
  Q_CROSSES = 'crosses-boundary';
  Q_PATH = 'path';
  NOTE_TAG = 'note -- ';

type
  { Every refusal: the exit code travels with the message, as Ask-Report's Stop-Ask. The pairing
    unit's own refusal, so a pairing stop is an ask stop. }
  EAskStop = EReportPairStop;

/// <summary>The verb's usage text.</summary>
/// <returns>The lines --help prints for `ask`.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Charts.AskVerb.RunAskCore (DRagLint.Charts.AskVerb.pas), DRagLint.Charts.AskVerb.RunAskVerbFromCommandLine (DRagLint.Charts.AskVerb.pas)</para>
/// <para>Calls: DRagLint.Charts.Question.QuestionIds</para>
/// <seealso cref="DRagLint.Charts.Question.QuestionIds"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function AskUsage: TArray<string>;
begin
  Result:= [
    'Usage: drag-lint ask <question> --target <T> [--project <P.dproj> | --in <U.pas> | --db <index>]',
    '         [--to <routine B>] [--server-db <idx>] [--sql-db <idx>] [--counterpart-db <idx>]',
    '         [--depth N] [--cap N] [--surface-cap N] [--control <C>] [--max-rows N]',
    '         [--mode write|read|both|density|severity|full|data-flow]   (who-writes / who-reads; findings-map; round-trip: which picture)',
    '         [--since <rev|YYYY-MM-DD>] [--min-support N]   (change-coupling, knowledge-map: the history read; change-coupling: the least shared commits of a pair)',
    '         [--if-leaves <person>] [--no-names] [--html]   (knowledge-map: the units one person alone changed; letters for names; one page on stdout)',
    '         [--coverage-db <idx>]   (risk: the index that holds import-coverage / import-tests, the test project''s)',
    '         [--out-root <dir>] [--pairs-file <report-pairs.json>] [--allow-stale] [--plain] [--open] [--resolve-only] [--dl-only]',
    '         [--json] [--describe] [--describe-dry-run]   (an opt-in, labelled AI paragraph beside the chart; off unless aiDescribe.enabled; see drag-lint describe)',
    '  <question>: ' + string.Join(', ', QuestionIds),
    '  --question <id>: the same as the positional <question>.',
    '  Default output: the DocInsight /// <remarks> block; --plain: the plain answer (header, COMMAND, BUNDLE, INDEX, text).',
    '  who-calls, what-it-calls, path: name one overload as Unit.Class.Method(Integer) or Unit.Class.Method@<line>.',
    '  --json: one drag-lint/ask/1 document on stdout for exit 0 and 1 (found false + message); nothing for 2 and 3.',
    '  Exit: 0 answered, 1 refused, 2 usage/setup, 3 stale index (stderr names the reindex command).'];
end;

{ ---- parsing ---- }

type
  { Every flag `ask` takes; FLAG_NAMES spells them. }
  TAskFlag = (afQuestion, afTarget, afTo, afProject, afIn, afDb, afServerDb, afSqlDb, afCounterpartDb, afControl,
    afMode, afDepth, afCap, afSurfaceCap, afMaxRows, afSince, afMinSupport, afCoverageDb, afOutRoot, afPairsFile, afAllowStale, afPlain, afOpen,
    afDescribe, afDescribeDryRun, afResolveOnly, afJson, afIfLeaves, afNoNames, afHtml, afHelp, afHelpShort);

const
  FLAG_NAMES: array[TAskFlag] of string = ('--question', '--target', '--to', '--project', '--in', '--db', '--server-db',
    '--sql-db', '--counterpart-db', '--control', '--mode', '--depth', '--cap', '--surface-cap', '--max-rows', '--since', '--min-support', '--coverage-db', '--out-root',
    '--pairs-file', '--allow-stale', '--plain', '--open', '--describe', '--describe-dry-run', '--resolve-only', '--json', '--if-leaves', '--no-names', '--html', '--help', '-h');
  INT_FLAGS = [afDepth, afCap, afSurfaceCap, afMaxRows, afMinSupport];
  SWITCH_FLAGS = [afAllowStale, afPlain, afOpen, afDescribe, afDescribeDryRun, afResolveOnly, afJson, afNoNames, afHtml, afHelp, afHelpShort];

function FindFlag(const pText: string; out pFlag: TAskFlag): Boolean;
begin
  for var F:= Low(TAskFlag) to High(TAskFlag) do
    if FLAG_NAMES[F] = pText then
    begin
      pFlag:= F;
      Exit(True);
    end;
  pFlag:= afHelp;
  Result:= False;
end;

procedure ApplySwitch(var pArgs: TAskVerbArgs; pFlag: TAskFlag);
begin
  case pFlag of
    afAllowStale : pArgs.AllowStale:= True;
    afPlain      : pArgs.Plain:= True;
    afOpen       : pArgs.Open:= True;
    afDescribe   : pArgs.Describe:= True;
    afDescribeDryRun: pArgs.DescribeDryRun:= True;
    afResolveOnly: pArgs.ResolveOnly:= True;
    afJson       : pArgs.Json:= True;
    afNoNames    : pArgs.NoNames:= True;
    afHtml       : pArgs.Html:= True;
  else
    pArgs.Help:= True;
  end;
end;

procedure ApplyValue(var pArgs: TAskVerbArgs; pFlag: TAskFlag; const pValue: string);
begin
  case pFlag of
    afQuestion     : pArgs.Question:= pValue;
    afTarget       : pArgs.Target:= pValue;
    afTo           : pArgs.ToRoutine:= pValue;
    afProject      : pArgs.Project:= pValue;
    afIn           : pArgs.InFile:= pValue;
    afDb           : pArgs.DbPath:= pValue;
    afServerDb     : pArgs.ServerDb:= pValue;
    afSqlDb        : pArgs.SqlDb:= pValue;
    afCounterpartDb: pArgs.CounterpartDb:= pValue;
    afControl      : pArgs.Control:= pValue;
    afMode         : pArgs.Mode:= pValue;
    afDepth        : pArgs.Depth:= pValue;
    afCap          : pArgs.Cap:= pValue;
    afSurfaceCap   : pArgs.SurfaceCap:= pValue;
    afMaxRows      : pArgs.MaxRows:= pValue;
    afSince        : pArgs.Since:= pValue;
    afMinSupport   : pArgs.MinSupport:= pValue;
    afIfLeaves     : pArgs.IfLeaves:= pValue;
    afCoverageDb   : pArgs.CoverageDb:= pValue;
    afOutRoot      : pArgs.OutRoot:= pValue;
  else
    pArgs.PairsFile:= pValue;
  end;
end;

function ParseAskArgs(const pArgv: TArray<string>; out pArgs: TAskVerbArgs; out pError: string): Boolean;
const
  QUESTION_THREAD_MAP = 'thread-map';
  TARGET_ALL          = 'project';
var
  F: TAskFlag;
  N: Integer;
begin
  pArgs:= Default(TAskVerbArgs);
  pError:= '';
  var I:= 0;
  while I <= High(pArgv) do
  begin
    var A:= pArgv[I];
    if A = '--dl-only' then pArgs.DlOnly:= True { 2.2 LSPLINT }
    else if FindFlag(A, F) and (F in SWITCH_FLAGS) then
      ApplySwitch(pArgs, F)
    else if FindFlag(A, F) then
    begin
      if I = High(pArgv) then pError:= A + ' needs a value'
      else if (F in INT_FLAGS) and not TryStrToInt(pArgv[I + 1], N) then pError:= A + ' needs an integer, got "' + pArgv[I + 1] + '"'
      else ApplyValue(pArgs, F, pArgv[I + 1]);
      Inc(I);
    end
    else if A.StartsWith('-') then pError:= UnknownOptionText(A, 'ask')
    else if pArgs.Question = '' then pArgs.Question:= A
    else pError:= 'unexpected argument: ' + A + ' (the question is already ' + pArgs.Question + ')';
    if pError <> '' then Exit(False);
    Inc(I);
  end;
  { thread-map and knowledge-map are questions about the project: without a target they mean all of it }
  var Id: string;
  if NormaliseAskQuestion(pArgs.Question, Id) and ((Id = KNOWLEDGE_MAP_ID) or ((Id = QUESTION_THREAD_MAP) and (Trim(pArgs.Target) = ''))) then pArgs.Target:= TARGET_ALL;
  Result:= True;
end;

function NormaliseAskQuestion(const pTyped: string; out pId: string): Boolean;
begin
  pId:= '';
  for var Id in QuestionIds do
    if SameText(Id, pTyped) then
    begin
      pId:= Id.ToLower;
      Exit(True);
    end;
  Result:= False;
end;

procedure AddArg(var pCmd: TReportCommand; const pName, pValue: string);
var
  A: TCommandArg;
begin
  if pValue = '' then Exit;
  A.Name:= pName;
  A.Value:= pValue;
  pCmd.Args:= pCmd.Args + [A];
end;

function AskFactsCap(const pArgs: TAskVerbArgs; out pWarning: string): Integer;
begin
  Result:= pArgs.FactsMaxBytes;
  pWarning:= '';
  if Result > 0 then
    Exit;
  var Err: string;
  Result:= LoadAiDescribeSettingsCached(if pArgs.SettingsPath <> '' then pArgs.SettingsPath else DragLintSettingsPath, Err).MaxFactsBytes;
  pWarning:= AiSettingsWarning(Err);
end;

function AskCommandOf(const pArgs: TAskVerbArgs): TReportCommand;
begin
  Result:= Default(TReportCommand);
  Result.Question:= pArgs.Question;
  AddArg(Result, 'Target', pArgs.Target);
  AddArg(Result, 'To', pArgs.ToRoutine);
  if pArgs.Project <> '' then AddArg(Result, 'Project', ExpandFileName(pArgs.Project))
  else if pArgs.InFile <> '' then AddArg(Result, 'In', ExpandFileName(pArgs.InFile));
  AddArg(Result, 'Depth', pArgs.Depth);
  AddArg(Result, 'Cap', pArgs.Cap);
  AddArg(Result, 'SurfaceCap', pArgs.SurfaceCap);
  AddArg(Result, 'Control', pArgs.Control);
  AddArg(Result, 'Mode', pArgs.Mode);
  AddArg(Result, 'MaxRows', pArgs.MaxRows);
  AddArg(Result, 'Since', pArgs.Since);
  AddArg(Result, 'MinSupport', pArgs.MinSupport);
  AddArg(Result, ARG_IF_LEAVES, pArgs.IfLeaves);
  if pArgs.NoNames then
  begin
    var Switch: TCommandArg; { it has no value, which AddArg takes for not given }
    Switch.Name:= ARG_NO_NAMES;
    Switch.Value:= '';
    Result.Args:= Result.Args + [Switch];
  end;
  AddArg(Result, 'CoverageDb', if pArgs.CoverageDb <> '' then ExpandFileName(pArgs.CoverageDb) else '');
  if pArgs.FactsMaxBytes > 0 then
    AddArg(Result, 'FactsMaxBytes', IntToStr(pArgs.FactsMaxBytes));
end;

function AnswerLines(const pText: string): TArray<string>;
begin
  Result:= SplitAnswerLines(pText);
  if (Length(Result) > 0) and (Result[High(Result)] = '') then SetLength(Result, Length(Result) - 1);
end;

function UnindexedFileMessage(const pFile: string; pExit: Integer): string;
begin
  Result:= Format('no index covers %s (resolve-dbs --in, exit %d) -- register its project: drag-lint register-project <x.dproj> --apply, ' +
    'then build the index with the command it prints. If the project is registered already, pass --project <x.dproj>.', [pFile, pExit]);
end;

/// <summary>The text `drag-lint ask` prints for an answer.</summary>
/// <param name="pQuestion">The normalised question id.</param>
/// <param name="pShownTarget">The target; 'A -> B' for path.</param>
/// <param name="pPlainText">The producer's plain answer (CRLF, LF or CR line ends).</param>
/// <param name="pPlain">True: the plain answer itself. False: its DocInsight block.</param>
/// <param name="pAskedOn">When it was asked; the DocInsight form prints it only for a legacy
/// answer without a header.</param>
/// <returns>The lines to print, without line ends; a final empty line of the input is
/// dropped.</returns>
/// <remarks>
/// The DocInsight form is FormatAnswerAsDocInsight with the question's caption
/// phrase -- the bytes Ask-Report's default mode and the IDE's Reports menu produce. Pure.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Charts.AskVerb.RunAskCore (DRagLint.Charts.AskVerb.pas)</para>
/// <para>Calls: DRagLint.Charts.AskVerb.AnswerLines, DRagLint.Charts.DocInsight.FormatAnswerAsDocInsight, DRagLint.Charts.Question.QuestionPhrase</para>
/// <para>Returns: AnswerLines(FormatAnswerAsDocInsight(QuestionPhrase(pQuestion), pQuestion, pShownTarget, pAskedOn, pPlainText))</para>
/// <seealso cref="DRagLint.Charts.AskVerb.AnswerLines"/>
/// <seealso cref="DRagLint.Charts.DocInsight.FormatAnswerAsDocInsight"/>
/// <seealso cref="DRagLint.Charts.Question.QuestionPhrase"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function FormatAskAnswer(const pQuestion, pShownTarget, pPlainText: string; pPlain: Boolean;
  pAskedOn: TDateTime): TArray<string>;
begin
  if pPlain then Exit(AnswerLines(pPlainText));
  Result:= AnswerLines(FormatAnswerAsDocInsight(QuestionPhrase(pQuestion), pQuestion, pShownTarget, pAskedOn, pPlainText));
end;

{ ---- the run ---- }

type
  { One run's state: what Ask-Report keeps in script variables. }
  TAskRun = record
    Args      : TAskVerbArgs;
    Engine    : string;
    PairSet   : TReportPairs;
    NeedServer: Boolean;
    NeedSql   : Boolean;
    WantOther : Boolean;
    procedure Stop(pCode: Integer; const pMessage: string); noreturn;
    procedure ResolveProject;
    procedure ResolveOthers;
    function ReindexCommand(const pDb: string): string;
    procedure CheckFreshness(const pErr: TAskWriter);
  end;

procedure TAskRun.Stop(pCode: Integer; const pMessage: string);
begin
  raise EAskStop.CreateCode(pCode, pMessage);
end;

procedure TAskRun.ResolveProject;
var
  Code: Integer;
  P   : TReportPair;
begin
  if Args.DbPath <> '' then Exit;
  if Args.Project <> '' then
  begin
    var Db, Why: string;
    if not ResolveProjectIndex(Engine, Args.Project, Db, Why) then Stop(ASK_VERB_EXIT_SETUP, Why);
    Args.DbPath:= Db;
  end
  else if Args.InFile <> '' then
  begin
    if not TFile.Exists(Args.InFile) then Stop(ASK_VERB_EXIT_SETUP, 'file not found: ' + Args.InFile);
    var InFull:= ExpandFileName(Args.InFile);
    var J:= AskEngine(Engine, ['resolve-dbs', '--in', InFull, '--json'], Code);
    var Cands: TArray<string>;
    try
      Cands:= JsonStrings(J);
    finally
      J.Free;
    end;
    if Length(Cands) = 0 then
    begin
      var Beside:= IndexBesideUnit(InFull);
      if Beside = '' then Stop(ASK_VERB_EXIT_SETUP, UnindexedFileMessage(InFull, Code));
      Cands:= [Beside];
    end;
    if Length(Cands) = 1 then Args.DbPath:= Cands[0]
    else
    begin
      { several projects hold this unit: the one report-pairs.json names is the declared choice }
      var Paired: TArray<string>:= nil;
      for var C in Cands do
        if FindReportPair(PairSet.Pairs, C, P) then Paired:= Paired + [C];
      if Length(Paired) <> 1 then
        Stop(ASK_VERB_EXIT_SETUP, Format('%d indexes cover %s: %s -- pass --project <x.dproj> to pick one',
          [Length(Cands), InFull, string.Join(', ', Cands)]));
      Args.DbPath:= Paired[0];
    end;
  end
  else
    Stop(ASK_VERB_EXIT_SETUP, 'name the project: --project <x.dproj> or --in <any .pas/.dfm of it>. The target alone does not ' +
      'name a file -- a form instance, class or field maps to a unit only through an index, and ' +
      'choosing that index is the step being asked for.');
end;

{ Ask-Report's step 2, through the one shared implementation (DRagLint.Charts.Pairs). }
procedure TAskRun.ResolveOthers;
begin
  var Req:= Default(TPairRequest);
  Req.Question:= Args.Question;
  Req.Db:= Args.DbPath;
  Req.Engine:= Engine;
  Req.NeedServer:= NeedServer;
  Req.NeedSql:= NeedSql;
  Req.WantOther:= WantOther;
  Req.SqlFlag:= '--sql-db';
  var Ix:= Default(TPairedIndexes);
  Ix.Server:= Args.ServerDb;
  Ix.Sql:= Args.SqlDb;
  Ix.Other:= Args.CounterpartDb;
  PairOtherIndexes(PairSet, Req, Ix);
  Args.ServerDb:= Ix.Server;
  Args.SqlDb:= Ix.Sql;
  Args.CounterpartDb:= Ix.Other;
end;

function TAskRun.ReindexCommand(const pDb: string): string;
var
  Code: Integer;
begin
  { a database a manifest section writes is renewed by that section (the plugin parses this form too) }
  var Sections: TArray<string>:= SectionsWritingDb(pDb);
  if Length(Sections) = 1 then Exit(Format('& ''%s'' index --all --only %s', [ParamStr(0), Sections[0]]));
  for var P in PairSet.Pairs do
    if SameIndexPath(P.Sql, pDb) and (P.SqlSection <> '') then
      Exit(Format('& ''%s'' index --all --only %s', [Engine, P.SqlSection]));
  Result:= '';
  var Dir:= ExtractFileDir(pDb);
  if not SameText(ExtractFileName(Dir), DRAG_DIR) then Exit;
  var ProjDir:= ExtractFileDir(Dir);
  var Base:= ChangeFileExt(ExtractFileName(pDb), '');
  for var Ext in TArray<string>.Create('.dproj', '.dpr') do
  begin
    var Pf:= TPath.Combine(ProjDir, Base + Ext);
    if not TFile.Exists(Pf) then Continue;
    var J:= AskEngine(Engine, ['resolve-dbs', '--project', Pf, '--json'], Code);
    try
      { 2.8 D5FIX28: no answer = the project is in no manifest section, and pDb is the index beside it, where the convention puts it }
      if (J = nil) or ((J is TJSONObject) and SameIndexPath(TJSONObject(J).GetValue<string>('db', ''), pDb)) then
        Exit(Format('& ''%s'' index --project ''%s'' --db ''%s''', [Engine, Pf, pDb]));
    finally
      J.Free;
    end;
  end;
end;

{ The engine's own freshness sweep; the store is closed before the producer opens the index. }
function ProbeDb(const pDb: string): TFreshnessReport;
begin
  var Store: ISymbolStore:= TSQLiteSymbolStore.CreateReadable(pDb, True);
  Result:= ProbeIndexFreshness(Store);
end;

{ Ask-Report's step 3: every index this question reads, through the engine's own sweep. }
procedure TAskRun.CheckFreshness(const pErr: TAskWriter);
var
  Rep: TFreshnessReport;
begin
  var Dbs: TArray<string>:= [Args.DbPath];
  for var D in TArray<string>.Create(if NeedServer then Args.ServerDb else '', if NeedSql then Args.SqlDb else '',
                                     if WantOther then Args.CounterpartDb else '') do
  begin
    if D = '' then Continue;
    var Seen:= False;
    for var S in Dbs do
      if SameText(S, D) then Seen:= True;
    if not Seen then Dbs:= Dbs + [D];
  end;
  var Lines: TArray<string>:= nil;
  var Allowed: TArray<string>:= nil;
  for var Db in Dbs do
  begin
    if not TFile.Exists(Db) then Stop(ASK_VERB_EXIT_SETUP, 'index not found: ' + Db);
    try
      Rep:= ProbeDb(Db);
    except
      on E: Exception do
        Stop(ASK_VERB_EXIT_REFUSED, Format('the engine could not open %s (%s: %s)', [Db, E.ClassName, E.Message]));
    end;
    if Rep.Verdict = fvUnknown then  // dl:ok maybe-used-before-assignment@10b9 -- REVIEWED SLZ-S11 2026-11-22: Rep is assigned in the try; the except arm calls Stop(), which never returns, so the read is always after assignment (rule FP, SLZ\RULE-FP.tsv)
      pErr(ASK_VERB_ERR_PREFIX + 'note -- the engine reports no freshness for ' + Db + '; answering unchecked')
    else if Rep.Verdict = fvStale then  // dl:ok maybe-used-before-assignment@2a26 -- REVIEWED SLZ-S11 2026-11-22: Rep is assigned in the try; the except arm calls Stop(), which never returns, so the read is always after assignment (rule FP, SLZ\RULE-FP.tsv)
    begin
      var Cmd:= ReindexCommand(Db);
      Lines:= Lines + [Format('  %s: %d file(s) changed since it was indexed', [Db, Rep.Changed]),  // dl:ok maybe-used-before-assignment@f1fa -- REVIEWED SLZ-S11 2026-11-22: Rep is assigned in the try; the except arm calls Stop(), which never returns, so the read is always after assignment (rule FP, SLZ\RULE-FP.tsv)
        if Cmd <> '' then '    ' + Cmd
        else '    no reindex command can be derived for it (not a <project>\_D-RAG\<name>.sqlite the manifest resolves; ' +
          'a copy of an index is taken anew, not reindexed)'];
      Allowed:= Allowed + [Format('%s: %d file(s)', [Db, Rep.Changed])];  // dl:ok maybe-used-before-assignment@3a48 -- REVIEWED SLZ-S11 2026-11-22: Rep is assigned in the try; the except arm calls Stop(), which never returns, so the read is always after assignment (rule FP, SLZ\RULE-FP.tsv)
    end;
  end;
  if Length(Lines) = 0 then Exit;
  if Args.AllowStale then
    pErr(ASK_VERB_ERR_PREFIX + 'note -- stale index allowed by --allow-stale: ' + string.Join('; ', Allowed))
  else
    Stop(ASK_VERB_EXIT_STALE, 'stale index -- the answer would be short or wrong. Reindex incrementally, then ask again:' +
      CRLF + string.Join(CRLF, Lines));
end;

procedure WriteText(const pWriter: TAskWriter; const pText: string);
begin
  for var L in AnswerLines(pText) do pWriter(L);
end;

{ The producer of real use: every question in-process, on the live index. }
function DefaultAskProducer(const pOutRoot: string): IReportProducer;
begin
  Result:= TDelphiProducer.Create(True, pOutRoot);
end;

{ 2.9 KNOWMAP29: knowledge-map as page or as data. No bundle and no header with the time of the question, so the same index and history give
  the same bytes. }
function AnswerKnowledge(const pArgs: TAskVerbArgs; const pOut: TAskWriter): Integer;
begin
  Result:= ASK_VERB_EXIT_ANSWERED;
  var Report:= KnowledgeOf(pArgs.DbPath, AskCommandOf(pArgs));
  if pArgs.Html then
  begin
    WriteText(pOut, KnowledgeHtml(Report));
    Exit;
  end;
  WriteText(pOut, KnowledgeText(Report, StrToIntDef(pArgs.Cap, DEFAULT_CAP)));
  pArgs.OnReport(KnowledgeJson(Report));
end;

function RunAskCore(const pArgs: TAskVerbArgs; const pProducer: IReportProducer;
  const pOut, pErr: TAskWriter): Integer;
var
  Id: string;
  R : TAskRun;
begin
  if pArgs.Help then
  begin
    for var L in AskUsage do pOut(L);
    Exit(ASK_VERB_EXIT_ANSWERED);
  end;
  if pArgs.Question = '' then
    raise EAskStop.CreateCode(ASK_VERB_EXIT_SETUP, 'name the question: drag-lint ask <question> --target <T> ...' + CRLF +
      string.Join(CRLF, AskUsage));
  if not NormaliseAskQuestion(pArgs.Question, Id) then
    raise EAskStop.CreateCode(ASK_VERB_EXIT_SETUP, Format('unknown question ''%s'' -- one of: %s', [pArgs.Question, string.Join(', ', QuestionIds)]));
  if (Id <> KNOWLEDGE_MAP_ID) and (pArgs.Html or pArgs.NoNames or (pArgs.IfLeaves <> '')) then
    raise EAskStop.CreateCode(ASK_VERB_EXIT_SETUP, '--if-leaves, --no-names and --html belong to the question ' + KNOWLEDGE_MAP_ID);
  if pArgs.Html and pArgs.Json then
    raise EAskStop.CreateCode(ASK_VERB_EXIT_SETUP, 'choose --json or --html');
  if Trim(pArgs.Target) = '' then
    raise EAskStop.CreateCode(ASK_VERB_EXIT_SETUP, 'name the target: --target <T>');

  var DescribeCtx:= Default(TAiDescribeContext);
  if pArgs.Describe or pArgs.DescribeDryRun then
  begin
    { the settings are read BEFORE any work: off (the default) writes nothing and exits 2 naming the setting }
    var SettingsError: string;
    DescribeCtx.Settings:= LoadAiDescribeSettingsCached(if pArgs.SettingsPath <> '' then pArgs.SettingsPath else DragLintSettingsPath, SettingsError);
    DescribeCtx.Transport:= pArgs.DescribeTransport;
    DescribeCtx.Store:= pArgs.DescribeStore;
    if SettingsError <> '' then
      raise EAskStop.CreateCode(ASK_VERB_EXIT_SETUP, SettingsError);
    var Refusal:= AiDescribeRefusal(DescribeCtx.Settings);
    if (Refusal <> '') and not pArgs.DescribeDryRun then
      raise EAskStop.CreateCode(ASK_VERB_EXIT_SETUP, '--describe: ' + Refusal);
  end;

  R:= Default(TAskRun);
  R.Args:= pArgs;
  if R.Args.FactsMaxBytes = 0 then
  begin
    { the packet is built on every ask, so its byte cap is read whether or not --describe was given; a bad file keeps the default }
    var CapWarning: string;
    R.Args.FactsMaxBytes:= AskFactsCap(pArgs, CapWarning);
    { --describe already stops on a malformed file (exit 2, above); every other ask says so once and carries on }
    if (CapWarning <> '') and not (pArgs.Describe or pArgs.DescribeDryRun) then
      Writeln(ErrOutput, CapWarning);
  end;
  R.Args.Question:= Id;
  R.Engine:= if pArgs.Engine <> '' then pArgs.Engine else ParamStr(0);
  R.NeedServer:= MatchStr(Id, [Q_ROUND_TRIP, Q_LANDS_WHERE]);
  R.NeedSql:= MatchStr(Id, [Q_ROUND_TRIP, Q_LANDS_WHERE, Q_CONSUMERS, Q_FEEDS_FROM]);
  R.WantOther:= (Id = Q_CROSSES) or (Id = 'sent-not-handled') or (Id = 'architecture-delta');  { v156 CHB-2: the far side of G-71; G47: the before side of G-47 }
  R.PairSet:= LoadReportPairs(pArgs.PairsFile);


  R.ResolveProject;
  R.ResolveOthers;
  { full paths from here on: messages name the index exactly as the engine and the bundle will }
  R.Args.DbPath:= ExpandFileName(R.Args.DbPath);
  if R.Args.ServerDb <> '' then R.Args.ServerDb:= ExpandFileName(R.Args.ServerDb);
  if R.Args.SqlDb <> '' then R.Args.SqlDb:= ExpandFileName(R.Args.SqlDb);
  if R.Args.CounterpartDb <> '' then R.Args.CounterpartDb:= ExpandFileName(R.Args.CounterpartDb);
  if pArgs.ResolveOnly then
  begin
    pOut('PROJECT ' + R.Args.DbPath);
    if R.NeedServer then pOut('SERVER ' + R.Args.ServerDb);
    if R.NeedSql then pOut('SQL ' + R.Args.SqlDb);
    if R.WantOther and (R.Args.CounterpartDb <> '') then pOut('COUNTERPART ' + R.Args.CounterpartDb);
    Exit(ASK_VERB_EXIT_ANSWERED);
  end;
  R.CheckFreshness(pErr);
  if R.NeedServer and SameIndexPath(R.Args.ServerDb, R.Args.DbPath) then
    pErr(ASK_VERB_ERR_PREFIX + 'note -- one index: every part of the ' + (if Id = Q_ROUND_TRIP then 'round trip' else 'answer') + ' is read from ' + R.Args.DbPath + '. For a program that talks to ' +
      'a server of its own add --server-db; --sql-db adds the check of the column against the SQL scripts');
  { 2.2 LSPLINT: --dl-only hides the lsp edges from every reader of the chart; the census says which edges it read }
  SetDlOnlyEdges(pArgs.DlOnly);
  pErr(TakeEdgeCensus(R.Args.DbPath).Line);

  if (Id = KNOWLEDGE_MAP_ID) and (pArgs.Html or Assigned(pArgs.OnReport)) then
    Exit(AnswerKnowledge(R.Args, pOut));

  var Opts:= DefaultProduceOptions;
  Opts.EnginePath:= R.Engine;
  Opts.DbOverride:= R.Args.DbPath;
  Opts.AllowStale:= True;   { checked above, for every index the question reads }
  if R.NeedServer then Opts.ServerDbOverride:= R.Args.ServerDb;
  if R.NeedSql then Opts.SqlDbOverride:= R.Args.SqlDb;
  if R.WantOther then Opts.CounterpartDbOverride:= R.Args.CounterpartDb;
  Opts.OutRoot:= pArgs.OutRoot;
  Opts.PairsFile:= pArgs.PairsFile;
  var Producer:= if pProducer <> nil then pProducer else DefaultAskProducer(pArgs.OutRoot);
  var Prod:= Producer.Produce(AskCommandOf(R.Args), Opts);
  if not Prod.Ok then
    raise EAskStop.CreateCode(if Prod.ExitCode = ASK_VERB_EXIT_ANSWERED then ASK_VERB_EXIT_REFUSED else Prod.ExitCode, Prod.Reason);
  if MatchStr(Id, ['who-calls', 'what-it-calls', Q_PATH]) then
    for var Typed: string in TArray<string>.Create(pArgs.Target, if Id = Q_PATH then pArgs.ToRoutine else '') do
    begin
      var Note:= OverloadNote(R.Args.DbPath, Typed, Id = 'who-calls');
      if Note <> '' then pErr(ASK_VERB_ERR_PREFIX + NOTE_TAG + Note);
    end;
  if pArgs.Open and (Prod.BundlePath <> '') and TFile.Exists(TPath.Combine(Prod.BundlePath, SHELL_HTML)) then
    OpenInBrowser(TPath.Combine(Prod.BundlePath, SHELL_HTML));
  var Shown:= if (Id = Q_PATH) and (pArgs.ToRoutine <> '') then pArgs.Target + ' -> ' + pArgs.ToRoutine else pArgs.Target;
  for var L in FormatAskAnswer(Id, Shown, Prod.Text, pArgs.Plain, Now) do pOut(L);
  Result:= ASK_VERB_EXIT_ANSWERED;
  if (pArgs.Describe or pArgs.DescribeDryRun) and (Prod.BundlePath <> '') then
  begin
    var Problems: TArray<string>:= [];
    var Code:= DescribeBundle(Prod.BundlePath, DescribeCtx, pArgs.DescribeDryRun,
      procedure(pLine: string)
      begin
        pOut(pLine);
      end,
      procedure(pLine: string)
      begin
        Problems:= Problems + [pLine];
      end);
    if Code <> AI_EXIT_OK then
      raise EAskStop.CreateCode(Code, string.Join(CRLF, Problems));
  end;
end;

function RunAsk(const pArgs: TAskVerbArgs; const pProducer: IReportProducer;
  const pOut, pErr: TAskWriter): Integer;
begin
  try
    Result:= RunAskCore(pArgs, pProducer, pOut, pErr);
  except
    on E: EAskStop do
    begin
      WriteText(pErr, ASK_VERB_ERR_PREFIX + E.Message);
      Result:= E.Code;
      { A14 reason, after the prose so the 'ask-report: ' first line keeps its prefix contract. }
      if Result = ASK_VERB_EXIT_STALE then
      begin
        var First:= E.Message;
        var Cut:= Pos(#13, First);
        if Cut > 0 then SetLength(First, Cut - 1);
        pErr(CliErrorLine(CLI_ERR_STALE_INDEX, 'ask: ' + First, False, '', ''));
      end;
    end;
    on E: Exception do
    begin
      WriteText(pErr, ASK_VERB_ERR_PREFIX + E.ClassName + ': ' + E.Message);
      Result:= ASK_VERB_EXIT_REFUSED;
    end;
  end;
  SetDlOnlyEdges(False); { 2.2 LSPLINT: an in-process host's next run starts with every edge }
end;

{ 2.8 ASK28 --json: the run's stdout lines become the document; stderr stays as in text mode. }
function RunAskAsJson(const pArgs: TAskVerbArgs): Integer;
begin
  var Doc:= Default(TAskDocument);
  var Answer: TArray<string>:= nil;
  var Refusal: TArray<string>:= nil;
  var Args:= pArgs;
  Args.OnReport:=
    procedure(const pLine: string)
    begin
      Doc.Report:= pLine;
    end;
  Result:= RunAsk(Args, nil,
    procedure(const pLine: string)
    begin
      Answer:= Answer + [pLine];
    end,
    procedure(const pLine: string)
    begin
      Writeln(ErrOutput, pLine);
      if pLine.StartsWith(ASK_VERB_ERR_PREFIX + NOTE_TAG) then
        { the only note of a question that takes --no-names is about a stale index and names its folder }
        Doc.Notes:= Doc.Notes + [if pArgs.NoNames then 'the index is older than some of the sources' else pLine.Substring(Length(ASK_VERB_ERR_PREFIX))];
      { the refusal is the line with the prefix and, when it has more than one, the lines after it }
      if pLine.StartsWith(ASK_VERB_ERR_PREFIX) and not pLine.StartsWith(ASK_VERB_ERR_PREFIX + NOTE_TAG) then
        Refusal:= [pLine.Substring(Length(ASK_VERB_ERR_PREFIX))]
      else if Length(Refusal) > 0 then
        Refusal:= Refusal + [pLine];
    end);
  if Result not in [ASK_VERB_EXIT_ANSWERED, ASK_VERB_EXIT_REFUSED] then Exit;
  Doc.Question:= pArgs.Question;
  Doc.Target:= pArgs.Target;
  Doc.ToRoutine:= pArgs.ToRoutine;
  Doc.ExitCode:= Result;
  Doc.Answer:= Answer;
  if Result = ASK_VERB_EXIT_REFUSED then Doc.Message:= string.Join(CRLF, Refusal);
  Writeln(AskDocumentText(Doc));
end;

function RunAskVerbFromCommandLine: Integer;
var
  Args : TAskVerbArgs;
  Error: string;
begin
  var Argv: TArray<string>:= nil;
  for var I:= 2 to ParamCount do Argv:= Argv + [ParamStr(I)];
  if not ParseAskArgs(Argv, Args, Error) then
  begin
    Writeln(ErrOutput, ASK_VERB_ERR_PREFIX + Error);
    for var L in AskUsage do Writeln(ErrOutput, L);
    Exit(ASK_VERB_EXIT_SETUP);
  end;
  if Args.Json and not Args.Help then Exit(RunAskAsJson(Args));
  Result:= RunAsk(Args, nil,
    procedure(const pLine: string)
    begin
      Writeln(pLine);
    end,
    procedure(const pLine: string)
    begin
      Writeln(ErrOutput, pLine);
    end);
end;

end.
