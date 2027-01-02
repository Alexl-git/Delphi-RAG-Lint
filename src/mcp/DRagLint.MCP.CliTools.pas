unit DRagLint.MCP.CliTools;

{ The MCP tools that ARE a command-line verb: find_unit, search_text, outline, get_unit_usage,
  find_callees, index_status and reindex, lsp_stats (read-only, runs lsp-stats --no-record), uses_audit, unit_cycles, call_tree,
  type_ancestors, helpers_of, happens_before, flow, repair_order, run_order, and ten plan-only refactoring tools (rename_unit, safe_delete, extract_method,
  extract_interface, lazy_init, narrow_param, unwith, create_enum_helper, create_overload, extract_superclass) that return refactor-preview/1.

  Each one runs this same engine as a child process with the verb's own switches and hands back the
  verb's own --json document. That is deliberate: the verbs write to the console, and a second
  implementation beside them would drift from the answer the command line gives. The tool table
  (TOOLS / ARGS) is the only place a tool or an argument is declared; the JSON schema a client sees,
  the argument check and the command line are all derived from it.

  No tool here can write a source file: --apply is never passed (a refactoring tool passes --preview-json), and a value holding a double quote
  goes out only when the engine's own reader (DRagLint.Core.CmdArgs) gives exactly this value back: any other one is refused,
  because it could end the argument early and smuggle in a switch. Only reindex writes, and only an index. }

interface

uses
  System.SysUtils // dl:unit System.SysUtils accepted -- MSecsPerSec is the time-unit const that travels with the TDateTime / TStopwatch arithmetic this unit does
  , System.JSON
  , DRagLint.Core.Model
  ;

type
  /// <summary>A command-line verb behind a tool that did not finish: a crash, a timeout or a refused reindex.</summary>
  /// <remarks>
  /// The server answers it as that call's isError result and keeps serving.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.MCP.CliTools.CheckReindexTarget (DRagLint.MCP.CliTools.pas), DRagLint.MCP.CliTools.RunLintTool (DRagLint.MCP.CliTools.pas), DRagLint.MCP.CliTools.RunReindex (DRagLint.MCP.CliTools.pas), DRagLint.MCP.CliTools.RunVerb (DRagLint.MCP.CliTools.pas)</para>
  /// <para>Used in units: DRagLint.MCP.CliTools</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  ECliToolError = class(Exception);

  /// <summary>What a tool call produced.</summary>
  TCliToolAnswer = record
    /// <summary>'' when the call was answered; else why its arguments were refused (JSON-RPC -32602).</summary>
    ArgError: string;
    /// <summary>The verb's stdout: one JSON document, except reindex, which returns the run's log tail.</summary>
    Text    : string;
    /// <summary>What the verb said beside its answer (stale index, rows cut, "already in the uses clause"), or ''.</summary>
    Note    : string;
  end;

/// <summary>Whether a tool is one of this unit's.</summary>
/// <param name="pTool">The tool name of a tools/call.</param>
/// <returns>True for a name of the tool table (exact case, as every MCP tool name).</returns>
function IsCliTool(const pTool: string): Boolean;

/// <summary>Whether an index the server holds is a library index, of whatever file name: a library section of drag-lint.json, or the
/// name every library index gets.</summary>
/// <param name="pDb">The index file.</param>
/// <returns>True for a library. Reads drag-lint.json once per process; one that cannot be read leaves the name to decide.</returns>
function IsServedLibrary(const pDb: string): Boolean;

/// <summary>The text a client shows its model for a tool.</summary>
/// <param name="pTool">A name IsCliTool accepts.</param>
/// <returns>The description, '' for another name.</returns>
function CliToolDescription(const pTool: string): string;

/// <summary>The inputSchema of a tool, generated from the argument table.</summary>
/// <param name="pTool">A name IsCliTool accepts.</param>
/// <returns>A JSON object schema with additionalProperties false.</returns>
function CliToolSchema(const pTool: string): string;

/// <summary>Checks the arguments, runs the verb and bounds its answer.</summary>
/// <param name="pTool">A name IsCliTool accepts.</param>
/// <param name="pArgs">The call's arguments; must not be nil.</param>
/// <param name="pServed">The databases the server was started with, the project's own first. May be
/// empty when the call carries "db".</param>
/// <returns>The answer, or ArgError when an argument is missing, unknown, of the wrong type, or refused
/// by the verb itself (exit code 2).</returns>
/// <exception cref="ECliToolError">The verb could not be started, timed out or failed, or the reindex
/// was refused.</exception>
/// <remarks>
/// Read tools never write an index. An array answer holds at most `limit` rows (default 100,
/// at most 500) and stops at about 100,000 characters; an object answer loses the end of its longest lists until it is
/// that short. Note says what was left out.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.MCP.Server.TMCPServer.DispatchToolsCall (DRagLint.MCP.Server.pas)</para>
/// <para>Calls: Copy, Default, DRagLint.MCP.AnswerCut.CutDocument, DRagLint.MCP.CliTools.ArgsError, DRagLint.MCP.CliTools.Bounded, DRagLint.MCP.CliTools.IsDocument, DRagLint.MCP.CliTools.LimitOf, DRagLint.MCP.CliTools.RunPreview, DRagLint.MCP.CliTools.RunReindex, DRagLint.MCP.CliTools.RunVerb, DRagLint.MCP.CliTools.SpecOf, DRagLint.MCP.CliTools.VerbLine, System.SysUtils.Format/2, System.SysUtils.Trim, System.SysUtils.TStringHelper.Contains/1</para>
/// <para>Returns: Default(TCliToolAnswer)</para>
/// <para>Complexity: 12 (cyclomatic, outer body), 29 lines (full implementation)</para>
/// <seealso cref="DRagLint.MCP.AnswerCut.CutDocument"/>
/// <seealso cref="DRagLint.MCP.CliTools.ArgsError"/>
/// <seealso cref="DRagLint.MCP.CliTools.Bounded"/>
/// <seealso cref="DRagLint.MCP.CliTools.IsDocument"/>
/// <seealso cref="DRagLint.MCP.CliTools.LimitOf"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function RunCliTool(const pTool: string; pArgs: TJSONObject; const pServed: TArray<string>): TCliToolAnswer;

/// <summary>The tool lint: what `lint PATH --json` of the command line reports, with the same settings, review markers (dl:ok) and
/// rules switched off by default.</summary>
/// <param name="pPath">An existing file or folder.</param>
/// <param name="pDb">The served index that holds the file or files of the folder; '' = the verb looks for one itself.</param>
/// <param name="pLibraryDb">The served library index; '' = the verb takes the one of the manifest.</param>
/// <param name="pNote">What the verb said beside its answer, or ''.</param>
/// <returns>The findings, then the notices about rules that did not answer and files that could not be read.</returns>
/// <exception cref="ECliToolError">The verb could not be started, timed out or gave no answer.</exception>
/// <remarks>Never writes an index: a stale one is only reported.</remarks>
function RunLintTool(const pPath, pDb, pLibraryDb: string; out pNote: string): TArray<TLintFinding>;

implementation

uses
  DRagLint.Core.CmdArgs, { how the engine reads its command line }
  DRagLint.CLI.RenewHint,
  DRagLint.MCP.AnswerCut,
  DRagLint.CLI.Unreadable,
  System.Classes
  , System.IOUtils
  , System.StrUtils
  , System.Generics.Collections
  , System.Math
  , DRagLint.Core.Interfaces
  , DRagLint.Storage.SQLite
  , DRagLint.Charts.Process
  , DRagLint.Query.PlaceRows
  , DRagLint.Index.Manifest
  , DRagLint.Index.Plan
  , DRagLint.Project.Resolver
  ;

type
  TArgKind = (akText, akFlag, akCount, akLine);

  TToolSpec = record
    Name: string;
    Verb: string; { the command line up to the arguments, already split by blanks }
    Preview: Boolean; { a plan-only refactoring: runs the verb with --preview-json, answers refactor-preview/1 }
    Help: string;
  end;

  TArgSpec = record
    Tool    : string  ;
    Name    : string  ;
    Switch  : string  ;
    Kind    : TArgKind;
    Required: Boolean ;
    Choices : string  ; { '' or the accepted words, comma separated }
    Help    : string  ;
  end;

const
  T_FIND_UNIT    = 'find_unit'     ;
  T_SEARCH_TEXT  = 'search_text'   ;
  T_OUTLINE      = 'outline'       ;
  T_UNIT_USAGE   = 'get_unit_usage';
  T_FIND_CALLEES = 'find_callees'  ;
  T_INDEX_STATUS = 'index_status'  ;
  T_REINDEX      = 'reindex'       ;
  T_CHG_SIG      = 'change_signature';
  T_SAFE_DELETE  = 'safe_delete'   ;
  T_EXTRACT_METHOD = 'extract_method';
  T_EXTRACT_INTF = 'extract_interface';
  T_LAZY_INIT    = 'lazy_init'     ;
  T_NARROW_PARAM = 'narrow_param'  ;
  T_UNWITH       = 'unwith'        ;
  T_ENUM_HELPER  = 'create_enum_helper';
  T_MOVE_MEMBER  = 'move_member'   ;
  T_RENAME_UNIT  = 'rename_unit'   ; { 2.13 RENUNIT314 }
  T_CREATE_OVERLOAD = 'create_overload';
  T_EXTRACT_SUPER = 'extract_superclass';

  { The extract_interface options of several classes (--class TA,TB) and of the interface in its own unit (--own-unit). }
  A_CLASSES  = 'classes'  ;
  A_OWN_UNIT = 'own_unit' ;
  T_SPLIT_PLAN   = 'datamodule_split_plan';
  T_SPLIT_PREVIEW = 'datamodule_split_preview';
  T_LSP_STATS    = 'lsp_stats'    ;
  { 2.7 MCPCLI27: read-only verbs as tools }
  T_USES_AUDIT   = 'uses_audit'    ;
  T_UNIT_CYCLES  = 'unit_cycles'   ;
  T_CALL_TREE    = 'call_tree'     ;
  T_TYPE_ANCESTORS = 'type_ancestors';
  T_HELPERS_OF   = 'helpers_of'    ;
  T_HAPPENS_BEFORE = 'happens_before';
  T_FLOW         = 'flow'          ; { 2.7 FLOW28 }
  T_REPAIR_ORDER = 'repair_order'  ; { 2.8 RISK28 }
  T_BORDER_LINKS = 'border_links'  ;
  T_RUN_ORDER    = 'run_order'     ; { 2.15 THREADEND315 }
  T_FIND_DEADCODE = 'find_deadcode' ; { 2.9 W3-6 }
  T_METRICS       = 'metrics'       ; { 2.9 W3-6 }

  { A TArgSpec.Switch: the value is the verb's positional argument, placed right after the verb. }
  POSITIONAL = '<>';

  A_DB     = 'db'   ;
  A_LIMIT  = 'limit';
  A_NAME   = 'name' ;
  A_QNAME  = 'qname';

  LIMIT_DEFAULT = 100;
  LIMIT_MAX     = 500;

  TOOLS: array[0..33] of TToolSpec = (
    (Name: T_FIND_UNIT; Verb: 'find-unit';
     Help: 'USE FOR "which unit must I add to uses for X". Names the unit that declares a symbol and the edit that adds it '
       + 'to the uses clause of one file. Read-only: the edit is returned, never applied. An empty array with a note means the '
       + 'unit is already used, or no index declares the symbol. Returns the JSON of drag-lint find-unit --json.'),
    (Name: T_SEARCH_TEXT; Verb: 'query';
     Help: 'USE FOR "where does this message / caption / SQL text come from" -- instead of grep. Full-text search in the string '
       + 'literals of Pascal code, the captions and properties of forms, and SQL. Default: the exact phrase. Returns the JSON '
       + 'of drag-lint query --text --json: file, line, text, and the routine or component holding it.'),
    (Name: T_OUTLINE; Verb: 'outline';
     Help: 'USE FOR "what does this file contain" -- instead of reading the whole file. Every symbol of one source file with its '
       + 'kind, line and body span, in file order. Pass no_locals true to leave out parameters and local variables. Returns the '
       + 'JSON of drag-lint outline --json.'),
    (Name: T_UNIT_USAGE; Verb: 'query unit-usage';
     Help: 'USE FOR "who uses unit U". With unit alone: every file whose uses clause names it, and whether the file really '
       + 'references anything of it. With in: which symbols of the unit that one file uses. Returns the JSON of '
       + 'drag-lint query unit-usage --json.'),
    (Name: T_FIND_CALLEES; Verb: 'find-callees';
     Help: 'USE FOR "what does X call" -- the opposite of find_callers. The resolved outgoing calls of a routine, one row per call '
       + 'site, calls into the served library included. Returns the JSON of drag-lint find-callees --json.'),
    (Name: T_INDEX_STATUS; Verb: 'info';
     Help: 'Is the index up to date. The verdict (current, files-changed, reparse-owed, resolve-owed, missing ...), the number '
       + 'of files changed since the build and the command that repairs it, in "indexes". Read-only. Returns the JSON of '
       + 'drag-lint info --json.'),
    (Name: T_REINDEX; Verb: 'index';
     Help: 'WRITES THE INDEX (never a source file). Brings the index of one project up to date: an incremental run that parses only '
       + 'the files that changed. Call it when index_status says files-changed, or after editing. It refuses an index that '
       + 'belongs to another project or is not a project index, and one that needs a full rebuild; the refusal names the command. '
       + 'Returns the end of the run''s log.'),
    (Name: T_CHG_SIG; Verb: 'change-signature --plan';
     Help: 'USE FOR "what must change if I add, remove or reorder a parameter of routine R". Plans one parameter change at the '
       + 'declaration, the implementation header and every certain call site. PLAN ONLY: the edits are returned, never written (apply with the command line). '
       + 'Give exactly one of add ("decl=default", e.g. "pTag: string=''x''"), remove (a parameter name) or order (all names, comma list). '
       + 'A refusal (ambiguous caller, method pointer, .dfm handler, overload collision, override or interface family, caller outside the '
       + 'project, parameter the body reads) comes back as the refusal code and reason, never a guess. Returns the JSON of drag-lint change-signature --plan --json.'),
    (Name: T_SAFE_DELETE; Verb: 'safe-delete'; Preview: True;
     Help: 'PLAN ONLY, never applies. USE FOR "can I delete this symbol, and what would change". Safe Delete previews removing '
       + 'a symbol that has zero references. Returns a refactor-preview/1 document (verb, target, files with unified hunks, '
       + 'apply_cmd, or refused with a named code). To apply, run the apply_cmd on the command line.'),
    (Name: T_EXTRACT_METHOD; Verb: 'extract-method'; Preview: True;
     Help: 'PLAN ONLY, never applies. USE FOR "pull these lines into a new method". Previews extracting a statement run '
       + '(from_line..to_line of one file) into a new method named name. Returns a refactor-preview/1 document '
       + '(files with unified hunks, apply_cmd, or refused with a named code). To apply, run the apply_cmd on the command line.'),
    (Name: T_EXTRACT_INTF; Verb: 'extract-interface'; Preview: True;
     Help: 'PLAN ONLY, never applies. USE FOR "make an interface out of this class". Previews extracting an interface from '
       + 'one class (all its public members or the ones named in members), or from several (classes, with name: the members '
       + 'they declare alike); own_unit names a new unit to hold the interface. Returns a '
       + 'refactor-preview/1 document. To apply, run the apply_cmd on the command line.'),
    (Name: T_LAZY_INIT; Verb: 'lazy-init'; Preview: True;
     Help: 'PLAN ONLY, never applies. USE FOR "make this field lazily initialised". Previews lazy initialisation of the '
       + 'fields of one unit (unit) or of every unit (all). Returns a refactor-preview/1 document. To apply, run the '
       + 'apply_cmd on the command line.'),
    (Name: T_NARROW_PARAM; Verb: 'narrow-param'; Preview: True;
     Help: 'PLAN ONLY, never applies. USE FOR "can this parameter have a more general type". Previews narrowing the type of '
       + 'one parameter of a routine (routine, param) or of every routine (all). Returns a refactor-preview/1 document. '
       + 'To apply, run the apply_cmd on the command line.'),
    (Name: T_UNWITH; Verb: 'unwith'; Preview: True;
     Help: 'PLAN ONLY, never applies. USE FOR "remove this with statement". Previews removing with blocks, proved binding by '
       + 'binding, in one file (in, optionally one line) or the whole index. Returns a refactor-preview/1 document. '
       + 'To apply, run the apply_cmd on the command line.'),
    (Name: T_ENUM_HELPER; Verb: 'create-enum-helper'; Preview: True;
     Help: 'PLAN ONLY, never applies. USE FOR "generate a helper for this enum". Previews a Byte-family record helper for one '
       + 'enum type (qname). Returns a refactor-preview/1 document. To apply, run the apply_cmd on the command line.'),
    (Name: T_RENAME_UNIT; Verb: 'rename --kind unit'; Preview: True;
     Help: 'PLAN ONLY, never applies. USE FOR "rename this unit" or "move it to another unit scope": the .pas with its form and include '
       + 'files, the heading, every uses entry with its path, the .dpr / .dpk / .dproj entries, unit aliases and the unit name before a '
       + 'dot in code, in every project that compiles it. Returns a refactor-preview/1 document (a file with a new name has moved_to; notes '
       + 'name projects that are not changed), or refused with file and line of what cannot be proved. To apply, run the apply_cmd on the command line.'),
    (Name: T_MOVE_MEMBER; Verb: 'move-member'; Preview: True;
     Help: 'PLAN ONLY, never applies. USE FOR "move this routine, constant or type to another unit". Previews moving one unit-level '
       + 'routine, const or type (name, as unit.Name) to another unit of the project (to_unit): its declaration and body move, '
       + 'every unit that uses it gains the target in its uses clause. A class member (field, method, property) moves to another class '
       + '(to_class): up to an ancestor, or to the class of a field with a delegate left behind. Refuses with a named code when it cannot prove the move '
       + '(uses-cycle, name-clash, not-visible, self-use, virtual-chain, ...). Returns a refactor-preview/1 document. To apply, run the apply_cmd on the command line.'),
    (Name: T_CREATE_OVERLOAD; Verb: 'create-overload'; Preview: True;
     Help: 'PLAN ONLY, never applies. USE FOR "add an overload of this routine". Previews a new overload of one routine (name) with the parameter list signature, whose body calls the existing routine with the values body_args. Refuses, with a named code, whenever the new overload could change what an existing call means or the routine is published, a message method, an interface method or external. Returns a refactor-preview/1 document. To apply, run the apply_cmd on the command line.'),
    (Name: T_EXTRACT_SUPER; Verb: 'extract-superclass'; Preview: True;
     Help: 'PLAN ONLY, never applies. USE FOR "pull these members of a class up into a new base class". Previews extracting a base class (name) '
       + 'in the same unit (or in the unit base_unit: new, or an existing unit of the index) from the named members of one class (class); the class then inherits from it. Returns a refactor-preview/1 '
       + 'document (files with unified hunks, apply_cmd, or refused with a named code such as reads-staying-member). To apply, run the apply_cmd on the command line.'),
    (Name: T_SPLIT_PLAN; Verb: 'datamodule split --plan';
     Help: 'USE FOR "how would I cut this data module into smaller ones". PLAN ONLY, writes nothing: proposes the parts of one data module '
       + '(components, event handlers, routines, the units and forms to rewrite), the core that stays, and the refusals (single-part, '
       + 'shared-handler, cross-part-code, inherited-module, has-descendants, not-a-datamodule) that say why it cannot be cut as asked. A refused '
       + 'plan is still an answer: read ok and refusals. Returns the JSON of drag-lint datamodule split --plan --json.'),
    (Name: T_SPLIT_PREVIEW; Verb: 'datamodule split'; Preview: True;
     Help: 'PLAN ONLY, never applies. USE FOR "show me the edits of moving part N of this data module into a new one". Previews one part of the split plan (name, part, project): the new unit and .dfm, the module and its .dfm without the part, the consumers, the .dpr and the .dproj. '
       + 'Returns a refactor-preview/1 document (files with unified hunks, apply_cmd, or refused with a named code such as no-such-part, dynamic-reference, stale-plan). To apply, run the apply_cmd on the command line.'),
    (Name: T_LSP_STATS; Verb: 'lsp-stats --no-record';
     Help: 'USE FOR "where does DL bind less than DelphiLSP, and where do the two disagree". READ-ONLY: runs drag-lint lsp-stats with --no-record, so it writes nothing '
       + '(no trend row, no table, no source file). Compares the index with the typefacts sidecar <index base>.typefacts.sqlite (made by the typefacts verb on the command line): '
       + 'GAPS (DL bound nothing, DelphiLSP resolved) by site kind, CONFLICTS (both answers), counts and file:line examples; trend true lists the counts stored per DL version instead. '
       + 'Exit 2 of the verb (no sidecar, bad flag) comes back as a refused argument. Returns the JSON of drag-lint lsp-stats --no-record --json.'),
    (Name: T_USES_AUDIT; Verb: 'uses-audit --format json';
     Help: 'USE FOR "which entries of this uses clause can move to the implementation section or go". READ-ONLY. One row per '
       + 'candidate of one source file (in): unit, verdict (move-to-implementation or unused), section, line. Candidates only: '
       + 'verify by compiling. Returns the JSON of drag-lint uses-audit --format json.'),
    (Name: T_UNIT_CYCLES; Verb: 'cycles --format json';
     Help: 'USE FOR "which units use each other in a circle". READ-ONLY: one row per circular unit group of the index: units, size, '
       + 'interface_cycle. Returns the JSON of drag-lint cycles --format json.'),
    (Name: T_CALL_TREE; Verb: 'callgraph';
     Help: 'USE FOR "who calls X, and who calls those" -- the resolved call tree of one routine (qname) over several levels. '
       + 'Give direction: callers (who calls it) or callees (what it calls, the default). Returns the JSON of drag-lint callgraph --json.'),
    (Name: T_TYPE_ANCESTORS; Verb: 'query ancestors';
     Help: 'USE FOR "what does class or interface T descend from or implement" -- the transitive ancestor list of one type (name). '
       + 'Returns the JSON of drag-lint query ancestors --json.'),
    (Name: T_HELPERS_OF; Verb: 'helpers-of';
     Help: 'USE FOR "which class or record helpers extend type T". The helper declarations of the served indexes that target name. '
       + 'Returns the JSON of drag-lint helpers-of --json.'),
    (Name: T_HAPPENS_BEFORE; Verb: 'happens-before';
     Help: 'USE FOR "has event A happened before event B on every execution". READ-ONLY, computed on demand: YES, NO or MAY with the '
       + 'sites and reasons. An event is write:Q, read:Q, call:Q, extcall:Name, extwrite:Name, app-run:program, app-modal:program '
       + 'or site:file:line. Give a and b, or preset. Returns the JSON of drag-lint happens-before --json.'),
    (Name: T_FLOW; Verb: 'flow';
     Help: 'USE FOR "what can run after routine X", also when no direct call leads there: calls, PostMessage / SendMessage / Perform to message '
       + 'methods, timers to their OnTimer handler, event properties, painting (Invalidate to OnPaint), Application.OnMessage, form, thread and dataset events. READ-ONLY, computed on demand. Each link has kind, file, line, confidence, '
       + 'the condition around it and the timer delay; a target only known at run time is listed as unknown. With from and to: the shortest way there. '
       + 'With to alone: USE FOR "what starts routine X" -- the chain backward, to the click, timer or message that begins it. '
       + 'Returns the JSON of drag-lint flow --json (schema flow/1).'),
    (Name: T_REPAIR_ORDER; Verb: 'metrics --repair-order';
     Help: 'USE FOR "there are many lint findings, where do I start". READ-ONLY. Orders the units and routines that have findings by '
       + 'findings (severity, automatic fix), how often and how recently the file changed (git or hg), callers, complexity and tests. '
       + 'Each entry says why it stands there and lists its findings, its commits and the commands for the next step; the formula is in the answer. '
       + 'An order to begin with, not a grade. Without findings it runs lint-all first, which can take minutes on a large project: pass the '
       + 'file of an earlier lint-all --json then. Returns the JSON of drag-lint metrics --repair-order --json (schema repair-order/1).'),
    (Name: T_BORDER_LINKS; Verb: 'query border-links';
     Help: 'USE FOR "which program handles the command this one sends", and for commands nobody handles or nobody sends. No call leads over a '
       + 'process border: the link is the constant both programs share. READ-ONLY, asks the indexes of a group of projects. Each constant has '
       + 'a state (linked, no-handler, no-sender, same-side), its senders and its handlers with file and line; an index that cannot answer is '
       + 'named. A link does not prove that a message arrives. Returns the JSON of drag-lint query border-links --json.'),
    (Name: T_FIND_DEADCODE; Verb: 'find-deadcode';
     Help: 'USE FOR "which routines, methods and fields does nothing in this index use". READ-ONLY. Candidates, not a verdict: a use by RTTI, ' +
       'by another project or by code outside the index is not seen. Each has kind, name, file, line; count is the number found, also when ' +
       'the list was shortened. Returns the JSON of drag-lint find-deadcode --json.'),
    (Name: T_METRICS; Verb: 'metrics';
     Help: 'USE FOR "how large and how complex is this project, folder, unit, class or routine". READ-ONLY. A total, then folders, units, ' +
       'classes and routines with cyclomatic complexity, body lines, comment lines, parameters, fan-in and fan-out. On a large project pass ' +
       'level and in: an answer over the size limit loses the end of its longest lists. For "where do I start with many findings" use ' +
       'repair_order. Returns the JSON of drag-lint metrics --json (schema metrics/1).'),
    (Name: T_RUN_ORDER; Verb: 'run-order';
     Help: 'USE FOR "what does this program run before its window is there", "in which order do units start and end", and for a crash or a hang when ' +
       'the program ends. READ-ONLY, reads the sources of one program, needs no index. side start or end. Steps in the order of the run ' +
       '(initialization and finalization sections, class constructors and destructors, the main block, exit procedures) with file and line and ' +
       'what each one does. The end also has marks: a variable used after its unit freed it, a thread nobody waits for, a hook that stays. ' +
       'not_followed and limits say what was not looked at. Pass own on a large program. Returns the JSON of drag-lint run-order --json (schema run-order/1).')
  );

  ARGS: array[0..116] of TArgSpec = (
    (Tool: T_RUN_ORDER; Name: 'side'; Switch: POSITIONAL; Kind: akText; Required: True; Choices: 'start,end'; Help: 'start = up to Application.Run, end = after it'),
    (Tool: T_RUN_ORDER; Name: 'project'; Switch: '--project'; Kind: akText; Required: True; Help: 'The .dproj or .dpr of the program'),
    (Tool: T_RUN_ORDER; Name: 'platform'; Switch: '--platform'; Kind: akText; Choices: 'win32,win64'; Help: 'The platform it is built for (optional, default: that of the project)'),
    (Tool: T_RUN_ORDER; Name: 'config'; Switch: '--config'; Kind: akText; Help: 'The build configuration, e.g. Release (optional, default: that of the project)'),
    (Tool: T_RUN_ORDER; Name: 'define'; Switch: '--define'; Kind: akText; Help: 'More conditional symbols, separated by ; (optional)'),
    (Tool: T_RUN_ORDER; Name: 'depth'; Switch: '--depth'; Kind: akLine; Help: 'Calls to follow, 1 to 10 (optional, default 3)'),
    (Tool: T_RUN_ORDER; Name: 'own'; Switch: '--own'; Kind: akFlag; Help: 'Only the units of the project itself (optional)'),
    (Tool: T_FIND_DEADCODE; Name: 'kind'; Switch: '--kind'; Kind: akText; Help: 'Only this kind of symbol, e.g. method, function, field (optional)'),
    (Tool: T_FIND_DEADCODE; Name: 'include_private'; Switch: '--include-private'; Kind: akFlag; Help: 'Private members too (optional)'),
    (Tool: T_METRICS; Name: 'level'; Switch: '--level'; Kind: akText; Help: 'Comma list of routine, class, unit, folder, or all (optional, default all)'),
    (Tool: T_METRICS; Name: 'in'; Switch: '--in'; Kind: akText; Help: 'Only the files under this path (optional)'),
    (Tool: T_METRICS; Name: 'halstead'; Switch: '--halstead'; Kind: akFlag; Help: 'Add Halstead volume and the maintainability index per routine (optional)'),
    (Tool: T_BORDER_LINKS; Name: 'group'; Switch: '--group'; Kind: akText; Required: True; Help: 'A group of the manifest, a .groupproj file, or all'),
    (Tool: T_BORDER_LINKS; Name: A_QNAME; Switch: '--qname'; Kind: akText; Help: 'A protocol of the manifest, an enum (Unit.TType), one constant (Unit.CONSTANT, Unit.TType.Value) or constants (Unit.PREFIX*); optional, default all declared protocols'),
    (Tool: T_BORDER_LINKS; Name: A_NAME; Switch: '--name'; Kind: akText; Help: 'Only this constant (optional)'),
    (Tool: T_BORDER_LINKS; Name: 'candidates'; Switch: '--candidates'; Kind: akFlag; Help: 'List likely protocols with evidence and the manifest line instead; not with qname, name or only (optional)'),
    (Tool: T_BORDER_LINKS; Name: 'only'; Switch: '--only'; Kind: akText; Help: 'Comma list of linked, no-handler, no-sender, same-side, unused (optional, default all but unused)'),
    (Tool: T_USES_AUDIT; Name: 'in'; Switch: POSITIONAL; Kind: akText; Required: True; Help: 'The source file whose uses clauses are checked'),
    (Tool: T_CALL_TREE; Name: A_QNAME; Switch: '--qname'; Kind: akText; Required: True; Help: 'Qualified routine name (e.g. Unit.TClass.Method)'),
    (Tool: T_CALL_TREE; Name: 'direction'; Switch: '--direction'; Kind: akText; Choices: 'callers,callees'; Help: 'callers or callees (optional, default callees)'),
    (Tool: T_CALL_TREE; Name: 'depth'; Switch: '--depth'; Kind: akLine; Help: 'Levels to walk (optional)'),
    (Tool: T_CALL_TREE; Name: 'calls_only'; Switch: '--calls-only'; Kind: akFlag; Help: 'Leave out address edges: a handler assigned or passed (optional)'),
    (Tool: T_TYPE_ANCESTORS; Name: A_NAME; Switch: '--name'; Kind: akText; Required: True; Help: 'The class or interface, bare name'),
    (Tool: T_HELPERS_OF; Name: A_NAME; Switch: '--name'; Kind: akText; Required: True; Help: 'The type the helpers extend, bare name'),
    (Tool: T_HAPPENS_BEFORE; Name: 'a'; Switch: '--a'; Kind: akText; Help: 'The first event; a and b, or preset'),
    (Tool: T_HAPPENS_BEFORE; Name: 'b'; Switch: '--b'; Kind: akText; Help: 'The second event'),
    (Tool: T_HAPPENS_BEFORE; Name: 'preset'; Switch: '--preset'; Kind: akText; Help: 'A named question instead of a and b (optional)'),
    (Tool: T_REPAIR_ORDER; Name: 'findings'; Switch: '--findings'; Kind: akText; Help: 'A file written by lint-all --json (optional, default: run lint-all now)'),
    (Tool: T_REPAIR_ORDER; Name: 'top'; Switch: '--top'; Kind: akLine; Help: 'Entries per list (optional, default 10)'),
    (Tool: T_REPAIR_ORDER; Name: 'sort'; Switch: '--sort'; Kind: akText; Help: 'priority (default), count, findings, change, callers or complexity'),
    (Tool: T_REPAIR_ORDER; Name: 'in'; Switch: '--in'; Kind: akText; Help: 'Only the files under this path (optional)'),
    (Tool: T_REPAIR_ORDER; Name: 'since'; Switch: '--since'; Kind: akText; Help: 'Read the history from this day (YYYY-MM-DD) or after this revision (optional)'),
    (Tool: T_REPAIR_ORDER; Name: 'coverage_db'; Switch: '--coverage-db'; Kind: akText; Help: 'The index of the test project (optional)'),
    (Tool: T_FLOW; Name: 'from'; Switch: '--from'; Kind: akText; Help: 'The routine to start at (e.g. Unit.TClass.Method), or a component or event (TfrmMain.Timer1). Give from, to, or both'),
    (Tool: T_FLOW; Name: 'to'; Switch: '--to'; Kind: akText; Help: 'With from: only the shortest way to this routine. Alone: what starts this routine'),
    (Tool: T_FLOW; Name: 'depth'; Switch: '--depth'; Kind: akLine; Help: 'Steps to follow (optional, default 6; with to 20)'),
    (Tool: T_FLOW; Name: 'only_project'; Switch: '--only-project'; Kind: akFlag; Help: 'Leave out library calls and messages without a handler (optional)'),
    (Tool: T_FLOW; Name: 'min_confidence'; Switch: '--min-confidence'; Kind: akText; Choices: 'high,medium,low'; Help: 'Lowest confidence to list; medium leaves out the candidates (optional, default low)'),
    (Tool: T_FIND_UNIT; Name: A_NAME; Switch: '--name'; Kind: akText; Required: True; Help: 'The symbol, bare name (e.g. TStringList)'),
    (Tool: T_FIND_UNIT; Name: 'in'; Switch: '--in'; Kind: akText; Required: True; Help: 'The source file that needs the symbol'),
    (Tool: T_FIND_UNIT; Name: 'place'; Switch: '--place'; Kind: akText; Help: 'Comma list of library, project, repository: where the unit may be declared (optional, default all)'),

    (Tool: T_SEARCH_TEXT; Name: 'text'; Switch: '--text'; Kind: akText; Required: True; Help: 'The phrase to find; a double quote only in a pair around words'),
    (Tool: T_SEARCH_TEXT; Name: 'any_order'; Switch: '--any-order'; Kind: akFlag; Help: 'All the words, in any order (optional)'),
    (Tool: T_SEARCH_TEXT; Name: 'substring'; Switch: '--substring'; Kind: akFlag; Help: 'Match inside words, at least 3 characters (optional)'),
    (Tool: T_SEARCH_TEXT; Name: 'source'; Switch: '--source'; Kind: akText; Choices: 'pas,dfm,sql,md'; Help: 'Only this kind of source (optional)'),
    (Tool: T_SEARCH_TEXT; Name: 'kind'; Switch: '--kind'; Kind: akText; Help: 'Only this kind of text row (optional)'),
    (Tool: T_SEARCH_TEXT; Name: 'place'; Switch: '--place'; Kind: akText; Help: 'Comma list of library, project, repository (optional, default all)'),
    (Tool: T_SEARCH_TEXT; Name: A_LIMIT; Switch: '--limit'; Kind: akCount),

    (Tool: T_OUTLINE; Name: 'in'; Switch: '--in'; Kind: akText; Required: True; Help: 'The source file'),
    (Tool: T_OUTLINE; Name: 'kind'; Switch: '--kind'; Kind: akText; Help: 'Comma list of symbol kinds, e.g. class,method (optional)'),
    (Tool: T_OUTLINE; Name: 'no_locals'; Switch: '--no-locals'; Kind: akFlag; Help: 'Leave out parameters and local variables (optional)'),
    (Tool: T_OUTLINE; Name: A_LIMIT; Switch: '--limit'; Kind: akCount),

    (Tool: T_UNIT_USAGE; Name: 'unit'; Switch: '--unit'; Kind: akText; Required: True; Help: 'The unit name, without path or extension'),
    (Tool: T_UNIT_USAGE; Name: 'in'; Switch: '--in'; Kind: akText; Help: 'One using file: list what it uses of the unit (optional)'),
    (Tool: T_UNIT_USAGE; Name: A_LIMIT; Switch: '--limit'; Kind: akCount),

    (Tool: T_FIND_CALLEES; Name: A_QNAME; Switch: '--qname'; Kind: akText; Help: 'Qualified routine name (e.g. Unit.TClass.Method); qname or name is required'),
    (Tool: T_FIND_CALLEES; Name: A_NAME; Switch: '--name'; Kind: akText; Help: 'Bare routine name: every routine of that name'),
    (Tool: T_FIND_CALLEES; Name: 'calls_only'; Switch: '--calls-only'; Kind: akFlag; Help: 'Leave out routines that are only assigned or passed (optional)'),

    (Tool: T_CHG_SIG; Name: A_NAME; Switch: '--name'; Kind: akText; Required: True; Help: 'Qualified routine name, e.g. Unit.TClass.Method; add /N (the parameter count) to pick one overload'),
    (Tool: T_CHG_SIG; Name: 'add'; Switch: '--add'; Kind: akText; Help: 'Add a parameter: "declaration=value" -- the value is written at every call site; use single quotes in Pascal strings'),
    (Tool: T_CHG_SIG; Name: 'remove'; Switch: '--remove'; Kind: akText; Help: 'Remove this parameter (refused when the body reads it)'),
    (Tool: T_CHG_SIG; Name: 'order'; Switch: '--order'; Kind: akText; Help: 'Reorder: every parameter name once, comma separated, in the new order'),
    (Tool: T_CHG_SIG; Name: 'position'; Switch: '--position'; Kind: akText; Help: 'With add: the new parameter''s 1-based place (optional, default last)'),
    (Tool: T_CHG_SIG; Name: 'keep_default'; Switch: '--keep-default'; Kind: akFlag; Help: 'With add: also declare the parameter with its default; only when it is last (optional)'),
    (Tool: T_REINDEX; Name: 'project'; Switch: '--project'; Kind: akText; Required: True; Help: 'The .dproj (or .dpr) whose index is brought up to date'),
    (Tool: T_REINDEX; Name: 'dry_run'; Switch: '--dry-run'; Kind: akFlag; Help: 'Report what would be indexed, write nothing (optional)'),

    (Tool: T_SAFE_DELETE; Name: A_NAME; Switch: '--name'; Kind: akText; Required: True; Help: 'The qualified name of the symbol to delete (e.g. Unit.TClass.Method)'),

    (Tool: T_EXTRACT_METHOD; Name: 'in'; Switch: '--in'; Kind: akText; Required: True; Help: 'The source file'),
    (Tool: T_EXTRACT_METHOD; Name: 'from_line'; Switch: '--from-line'; Kind: akLine; Required: True; Help: 'First line of the statement run'),
    (Tool: T_EXTRACT_METHOD; Name: 'to_line'; Switch: '--to-line'; Kind: akLine; Required: True; Help: 'Last line of the statement run'),
    (Tool: T_EXTRACT_METHOD; Name: A_NAME; Switch: '--name'; Kind: akText; Required: True; Help: 'The name of the new method'),

    (Tool: T_EXTRACT_INTF; Name: 'class'; Switch: '--class'; Kind: akText; Help: 'The class to extract an interface from; class or classes is required'),
    (Tool: T_EXTRACT_INTF; Name: 'members'; Switch: '--members'; Kind: akText; Help: 'Comma list of the members to put in the interface (optional, default all public ones)'),
    (Tool: T_EXTRACT_INTF; Name: A_NAME; Switch: '--name'; Kind: akText; Help: 'The interface name, e.g. IFoo (optional)'),
    (Tool: T_EXTRACT_INTF; Name: 'reparent_interfaced'; Switch: '--reparent-interfaced'; Kind: akFlag; Help: 'Also derive the class from TInterfacedObject (optional)'),
    (Tool: T_EXTRACT_INTF; Name: 'reparent_norefcount'; Switch: '--reparent-interfaced=norefcount'; Kind: akFlag; Help: 'Derive from a base without reference counting (optional)'),
    (Tool: T_EXTRACT_INTF; Name: 'retype_consumer'; Switch: '--retype-consumer'; Kind: akText; Help: 'Routine.param whose type becomes the interface (optional)'),
    (Tool: T_EXTRACT_INTF; Name: A_CLASSES; Switch: '--class'; Kind: akText; Help: 'Comma list of several source classes, instead of class; needs name (optional)'),
    (Tool: T_EXTRACT_INTF; Name: A_OWN_UNIT; Switch: '--own-unit'; Kind: akText; Help: 'The name of a NEW unit to hold the interface; the source units and the project files gain it (optional)'),

    (Tool: T_LAZY_INIT; Name: 'unit'; Switch: '--unit'; Kind: akText; Help: 'The unit to plan; unit or all is required'),
    (Tool: T_LAZY_INIT; Name: 'all'; Switch: '--all'; Kind: akFlag; Help: 'Every unit of the index (optional)'),
    (Tool: T_LAZY_INIT; Name: A_NAME; Switch: '--name'; Kind: akText; Help: 'Only this routine (optional)'),
    (Tool: T_LAZY_INIT; Name: 'defer'; Switch: '--defer'; Kind: akFlag; Help: 'Defer the initialisation to first use (optional)'),

    (Tool: T_NARROW_PARAM; Name: 'routine'; Switch: '--routine'; Kind: akText; Help: 'Qualified routine name; routine or all is required'),
    (Tool: T_NARROW_PARAM; Name: 'param'; Switch: '--param'; Kind: akText; Help: 'Only this parameter of the routine (optional)'),
    (Tool: T_NARROW_PARAM; Name: 'all'; Switch: '--all'; Kind: akFlag; Help: 'Every routine of the index (optional)'),
    (Tool: T_NARROW_PARAM; Name: 'show_bound'; Switch: '--show-bound'; Kind: akFlag; Help: 'Also list the parameters that are already as narrow as they can be (optional)'),

    (Tool: T_UNWITH; Name: 'in'; Switch: '--in'; Kind: akText; Help: 'Only this source file (optional)'),
    (Tool: T_UNWITH; Name: 'line'; Switch: '--line'; Kind: akLine; Help: 'Only the with block at this line of in (optional)'),

    (Tool: T_ENUM_HELPER; Name: A_QNAME; Switch: '--qname'; Kind: akText; Required: True; Help: 'The qualified name of the enum type'),
    (Tool: T_ENUM_HELPER; Name: 'methods'; Switch: '--methods'; Kind: akText; Help: 'Comma list of helper methods to generate (optional)'),
    (Tool: T_ENUM_HELPER; Name: 'tostring'; Switch: '--tostring'; Kind: akText; Choices: 'rtti,case'; Help: 'How ToString is generated (optional)'),

    (Tool: T_RENAME_UNIT; Name: 'unit'; Switch: '--name'; Kind: akText; Required: True; Help: 'The unit, with its unit scope (e.g. Shop.Orders)'),
    (Tool: T_RENAME_UNIT; Name: 'to'; Switch: '--to'; Kind: akText; Required: True; Help: 'The new name, with its unit scope'),
    (Tool: T_RENAME_UNIT; Name: 'project'; Switch: '--project'; Kind: akText; Required: True; Help: 'The .dproj that compiles the unit; it is built before and after the apply'),
    (Tool: T_RENAME_UNIT; Name: 'also_projects'; Switch: '--also-project'; Kind: akText; Help: 'Other .dproj files that change too although they have no index, separated by ; (optional)'),
    (Tool: T_MOVE_MEMBER; Name: A_NAME; Switch: '--name'; Kind: akText; Required: True; Help: 'The qualified name of the unit-level routine, const or type (e.g. uShapes.Area), or of the class member (e.g. uShapes.TCircle.Area), to move'),
    (Tool: T_MOVE_MEMBER; Name: 'to_unit'; Switch: '--to-unit'; Kind: akText; Required: False; Help: 'A unit-level symbol: the unit it moves to, by name (no path, no extension); a unit of the same project. Give to_unit or to_class'),
    (Tool: T_MOVE_MEMBER; Name: 'to_class'; Switch: '--to-class'; Kind: akText; Required: False; Help: 'A class member: the class it moves to -- an ancestor (pull-up) or the type of a field (the member stays as a delegate)'),
    (Tool: T_MOVE_MEMBER; Name: 'via'; Switch: '--via'; Kind: akText; Required: False; Help: 'With to_class, delegate mode: the field that holds the target class, when several fields have its type'),
    (Tool: T_MOVE_MEMBER; Name: 'widen_visibility'; Switch: '--widen-visibility'; Kind: akFlag; Help: 'With to_class: a private or protected member that a user in another unit could no longer see is declared public in the target instead of refusing with visibility (optional)'),
    (Tool: T_CREATE_OVERLOAD; Name: A_NAME; Switch: '--name'; Kind: akText; Required: True; Help: 'The qualified name of the routine (e.g. Unit.TClass.Method); add /N when several overloads exist (N = parameter count)'),
    (Tool: T_CREATE_OVERLOAD; Name: 'signature'; Switch: '--signature'; Kind: akText; Required: True; Help: 'The new overload''s parameter list as declared, without parentheses (e.g. A: Integer)'),
    (Tool: T_CREATE_OVERLOAD; Name: 'body_args'; Switch: '--body-args'; Kind: akText; Help: 'The values the new body passes, one per parameter of the existing routine, comma separated; an empty entry = the new parameter of the same name (optional)'),
    (Tool: T_EXTRACT_SUPER; Name: 'class'; Switch: '--class'; Kind: akText; Required: True; Help: 'The class to pull members out of (Unit.TFoo, or a bare name unique in the index)'),
    (Tool: T_EXTRACT_SUPER; Name: A_NAME; Switch: '--name'; Kind: akText; Required: True; Help: 'The new base class name, e.g. TFooBase'),
    (Tool: T_EXTRACT_SUPER; Name: 'members'; Switch: '--members'; Kind: akText; Required: True; Help: 'Comma list of the members (fields, methods, properties) to pull up'),
    (Tool: T_EXTRACT_SUPER; Name: 'base_unit'; Switch: '--base-unit'; Kind: akText; Help: 'The unit TBase goes into, next to the class''s unit: a NEW unit name is created, an EXISTING unit of the index gets TBase in its interface (refused with base-unit-cycle when it would close a uses cycle) (optional, default the class''s own unit)'),
    (Tool: T_SPLIT_PLAN; Name: A_NAME; Switch: '--name'; Kind: akText; Required: True; Help: 'The data module: root object name (dmMain), class (TdmMain) or unit / .dfm base name'),
    (Tool: T_SPLIT_PLAN; Name: 'threshold'; Switch: '--threshold'; Kind: akText; Help: 'Similarity from 0 to 1 above which two groups of components stay together, as a string, e.g. "0.5" (optional, default 0.5)'),
    (Tool: T_SPLIT_PREVIEW; Name: A_NAME; Switch: '--name'; Kind: akText; Required: True; Help: 'The data module: root object name (dmMain), class (TdmMain) or unit / .dfm base name'),
    (Tool: T_SPLIT_PREVIEW; Name: 'part'; Switch: '--part'; Kind: akLine; Required: True; Help: 'The part of the plan to move, from 1 (see datamodule_split_plan)'),
    (Tool: T_SPLIT_PREVIEW; Name: 'project'; Switch: '--project'; Kind: akText; Required: True; Help: 'The .dproj of the project: its .dpr and .dproj get the new module'),
    (Tool: T_SPLIT_PREVIEW; Name: 'threshold'; Switch: '--threshold'; Kind: akText; Help: 'The plan''s similarity from 0 to 1, as a string, e.g. "0.5" (optional, default 0.5)'),
    (Tool: T_LSP_STATS; Name: 'facts'; Switch: '--facts'; Kind: akText; Help: 'The typefacts sidecar to compare (optional, default the one beside the index)'),
    (Tool: T_LSP_STATS; Name: 'examples'; Switch: '--examples'; Kind: akLine; Help: 'Examples listed per gap kind, from 1 (optional, default 3)'),
    (Tool: T_LSP_STATS; Name: 'trend'; Switch: '--trend'; Kind: akFlag; Help: 'List the counts stored per DL version instead of comparing (optional)')
  );
  { Every tool takes db; find_callees has a row cap of this unit's own (the verb has no --limit). }
  DB_HELP        = 'Path to .sqlite database (optional, default: the served one)';
  DB_HELP_UNIT   = 'Path to the .sqlite database of the project (optional); the served library databases are still asked';
  LIMIT_HELP     = 'Most rows returned, 1..500 (optional, default 100); the rows left out are counted in a note';

  QUOTE = '"';
  BACKSLASH = '\';
  EMPTY_ARRAY     = '[]';
  EXIT_EMPTY      = 1; { the verb found nothing }
  EXIT_USAGE      = 2; { the verb refused its arguments or a database }
  READ_TIMEOUT_MS = 120000;
  LINT_TIMEOUT_MS = 30 * 60 * 1000; { a tool that runs lint-all first }
  NO_TIMEOUT      = 0; { a reindex is never killed half-way; it ends by itself }
  ANSWER_MAX_CHARS = 100000;
  NOTE_MAX_CHARS   = 2000;
  LOG_TAIL_LINES   = 25;

  { schema_meta scan_type, as DRagLint.CLI.Common writes it (this unit cannot use the CLI unit). }
  SCAN_TYPE_KEY     = 'scan_type';
  SCAN_TYPE_PROJECT = 'project'  ;

function CliToolNames: TArray<string>;
begin
  Result:= nil;
  for var T: TToolSpec in TOOLS do Result:= Result + [T.Name];
end;

function IsCliTool(const pTool: string): Boolean;
begin
  Result:= MatchStr(pTool, CliToolNames);
end;

var
  { The library sections of drag-lint.json, read by the first question. }
  GLibraries    : TArray<string>;
  GLibrariesRead: Boolean;

{ The same sections as DRagLint.CLI.Common.LibrarySectionDbs, for the reason of SCAN_TYPE_KEY not taken from there. }
procedure ReadLibraries;
begin
  GLibrariesRead:= True;
  try
    var Manifest: TIndexManifest:= TManifestIO.Load(ExtractFilePath(ParamStr(0)), GetCurrentDir);
    var Resolver: TProjectResolver:= TProjectResolver.Create;
    try
      for var Section: TPlanSection in ResolvePlan(Manifest, nil, Resolver).Items do
        if Section.Mode = smLibrary then GLibraries:= GLibraries + [Section.DbPath];
    finally
      Resolver.Free;
    end;
  except
    on Exception do GLibraries:= nil; { the lookup of the indexes has reported it; a tool call must not end for it }
  end;
end;

function IsServedLibrary(const pDb: string): Boolean;
begin
  if not GLibrariesRead then ReadLibraries;
  Result:= PlaceOfDb(pDb, GLibraries) = spLibrary;
end;

function SpecOf(const pTool: string): TToolSpec;
begin
  for var T: TToolSpec in TOOLS do
    if T.Name = pTool then Exit(T);
  Result:= Default(TToolSpec);
end;

function CliToolDescription(const pTool: string): string;
begin
  Result:= SpecOf(pTool).Help;
end;

{ The arguments of one tool: its table rows, then the ones this unit adds. }
function ArgsOf(const pTool: string): TArray<TArgSpec>;
var
  Extra: TArgSpec;
begin
  Result:= nil;
  for var A: TArgSpec in ARGS do
    if A.Tool = pTool then Result:= Result + [A];
  Extra:= Default(TArgSpec);
  if pTool = T_FIND_CALLEES then
  begin
    Extra.Name:= A_LIMIT;
    Extra.Kind:= akCount;
    Result:= Result + [Extra];
  end;
  Extra.Name:= A_DB;
  Extra.Kind:= akText;
  Extra.Help:= if pTool = T_FIND_UNIT then DB_HELP_UNIT else DB_HELP;
  Result:= Result + [Extra];
end;

function CliToolSchema(const pTool: string): string;
const
  TYPE_WORDS: array[TArgKind] of string = ('string', 'boolean', 'integer', 'integer');
var
  Root, Props, Prop: TJSONObject;
  Required, Words  : TJSONArray ;
begin
  Root:= TJSONObject.Create;
  try
    Root.AddPair('type', 'object');
    Props:= TJSONObject.Create;
    Root.AddPair('properties', Props);
    Required:= TJSONArray.Create;
    Root.AddPair('required', Required);
    for var A: TArgSpec in ArgsOf(pTool) do
    begin
      Prop:= TJSONObject.Create;
      Props.AddPair(A.Name, Prop);
      Prop.AddPair('type', TYPE_WORDS[A.Kind]);
      if A.Kind in [akCount, akLine] then Prop.AddPair('minimum', TJSONNumber.Create(1));
      if A.Kind = akCount then Prop.AddPair('maximum', TJSONNumber.Create(LIMIT_MAX));
      if A.Choices <> '' then
      begin
        Words:= TJSONArray.Create;
        Prop.AddPair('enum', Words);
        for var W: string in A.Choices.Split([',']) do Words.Add(W);
      end;
      Prop.AddPair('description', (if A.Kind = akCount then LIMIT_HELP else A.Help));
      if A.Required then Required.Add(A.Name);
    end;
    Root.AddPair('additionalProperties', TJSONBool.Create(False));
    Result:= Root.ToJSON;
  finally
    Root.Free;
  end;
end;

{ The argument in double quotes. A value without a quote is not escaped: the engine reads such an argument as ParamStr does,
  which keeps every backslash. A value with quotes is escaped for CommandLineToArgvW; ValueError lets only those through that
  SplitCommandLine gives back unchanged. }
function Quoted(const pValue: string): string;
begin
  if not pValue.Contains(QUOTE) then Exit(QUOTE + pValue + QUOTE);
  var Line: TStringBuilder:= TStringBuilder.Create;
  try
    Line.Append(QUOTE);
    var Slashes: Integer:= 0;
    for var C: Char in pValue do
    begin
      if C = QUOTE then Line.Append(BACKSLASH, Slashes + 1);
      Slashes:= if C = BACKSLASH then Slashes + 1 else 0;
      Line.Append(C);
    end;
    Line.Append(BACKSLASH, Slashes).Append(QUOTE);
    Result:= Line.ToString;
  finally
    Line.Free;
  end;
end;

{ True when the engine reads the quoted value back as one argument with this text, and the switch behind it as the next one. }
function SurvivesTheLine(const pValue: string): Boolean;
const
  NEXT_SWITCH = '--next';
var
  Escaped: Boolean;
begin
  var Args: TArray<string>:= SplitCommandLine('exe ' + Quoted(pValue) + ' ' + NEXT_SWITCH, Escaped);
  Result:= (High(Args) = 2) and (Args[1] = pValue) and (Args[2] = NEXT_SWITCH);
end;
{ Why one given value does not fit its argument; '' when it does. }
function ValueError(const pArg: TArgSpec; pValue: TJSONValue): string;
var
  Count: Integer;
begin
  Result:= '';
  case pArg.Kind of
    akText:
      { TJSONNumber descends from TJSONString }
      if (pValue is not TJSONString) or (pValue is TJSONNumber) then Result:= pArg.Name + ' must be a string'
      else if Trim(pValue.Value) = '' then Result:= pArg.Name + ' must not be empty'
      else if pValue.Value.Contains(QUOTE) and not SurvivesTheLine(pValue.Value) then
        Result:= pArg.Name + ' has a double quote a command line cannot carry: only a pair around words, "like this", is possible'
      { a positional value is read as a switch when it starts like one, quoted or not }
      else if (pArg.Switch = POSITIONAL) and pValue.Value.StartsWith('-') then Result:= pArg.Name + ' must not start with -'
      else if (pArg.Choices <> '') and not MatchStr(pValue.Value, pArg.Choices.Split([','])) then
        Result:= Format('%s must be one of: %s', [pArg.Name, pArg.Choices.Replace(',', ', ')]);
    akFlag:
      if pValue is not TJSONBool then Result:= pArg.Name + ' must be true or false';
    akCount:
      if (pValue is not TJSONNumber) or not TryStrToInt(pValue.Value, Count) or not InRange(Count, 1, LIMIT_MAX) then
        Result:= Format('%s must be a whole number from 1 to %d', [pArg.Name, LIMIT_MAX]);
    akLine:
      if (pValue is not TJSONNumber) or not TryStrToInt(pValue.Value, Count) or (Count < 1) then
        Result:= pArg.Name + ' must be a whole number from 1';
  end;
end;

{ Why the arguments are refused; '' when they are complete and well formed. }
function ArgsError(const pTool: string; pArgs: TJSONObject): string;
var
  Known: TArray<string>;
begin
  Result:= '';
  Known:= nil;
  for var A: TArgSpec in ArgsOf(pTool) do
  begin
    Known:= Known + [A.Name];
    var V: TJSONValue:= pArgs.GetValue(A.Name);
    if V <> nil then Result:= ValueError(A, V)
    else if A.Required then Result:= 'requires ' + A.Name;
    if Result <> '' then Exit;
  end;
  for var P: TJSONPair in pArgs do
    if not MatchStr(P.JsonString.Value, Known) then
      Exit(Format('unknown argument "%s"; it accepts: %s', [P.JsonString.Value, string.Join(', ', Known)]));
  if (pTool = T_CHG_SIG) and (Ord(pArgs.GetValue('add') <> nil) + Ord(pArgs.GetValue('remove') <> nil) + Ord(pArgs.GetValue('order') <> nil) <> 1) then
    Exit('requires exactly one of add, remove, order');
  if (pTool = T_FIND_CALLEES) and (pArgs.GetValue(A_QNAME) = nil) and (pArgs.GetValue(A_NAME) = nil) then
    Result:= 'requires qname or name'
  else if (pTool = T_EXTRACT_INTF) and (pArgs.GetValue('class') = nil) and (pArgs.GetValue(A_CLASSES) = nil) then
    Result:= 'requires class or classes'
  else if (pTool = T_EXTRACT_INTF) and (pArgs.GetValue('class') <> nil) and (pArgs.GetValue(A_CLASSES) <> nil) then
    Result:= 'class and classes exclude each other'
  else if (pTool = T_LAZY_INIT) and (pArgs.GetValue('unit') = nil) and (pArgs.GetValue('all') is not TJSONTrue) then
    Result:= 'requires unit or all'
  else if (pTool = T_NARROW_PARAM) and (pArgs.GetValue('routine') = nil) and (pArgs.GetValue('all') is not TJSONTrue) then
    Result:= 'requires routine or all'
  else if (pTool = T_UNWITH) and (pArgs.GetValue('line') <> nil) and (pArgs.GetValue('in') = nil) then
    Result:= 'line requires in';
end;

{ The --db / --library-db part of the command line. }
function DbSwitches(const pTool: string; pArgs: TJSONObject; const pServed: TArray<string>): string;
var
  Dbs: TArray<string>;
begin
  Dbs:= pServed;
  var Given: string:= pArgs.GetValue<string>(A_DB, '');
  if Given <> '' then
  begin
    Dbs:= [Given];
    if pTool = T_FIND_UNIT then
      for var S: string in pServed do
        if IsServedLibrary(S) and not SameText(S, Given) then Dbs:= Dbs + [S];
  end;
  if MatchStr(pTool, [T_INDEX_STATUS, T_REINDEX, T_SAFE_DELETE, T_ENUM_HELPER, T_CREATE_OVERLOAD, T_EXTRACT_SUPER, T_LSP_STATS,
    T_USES_AUDIT, T_UNIT_CYCLES, T_CALL_TREE, T_TYPE_ANCESTORS, T_HAPPENS_BEFORE, T_FLOW, T_REPAIR_ORDER,
    T_FIND_DEADCODE, T_METRICS]) then Dbs:= Copy(Dbs, 0, 1);
  if MatchStr(pTool, [T_EXTRACT_METHOD, T_BORDER_LINKS, T_RUN_ORDER]) then Dbs:= nil; { the verb takes no --db }
  Result:= '';
  for var D: string in Dbs do
    if not MatchStr(pTool, [T_FIND_CALLEES, T_EXTRACT_INTF, T_LAZY_INIT, T_NARROW_PARAM, T_UNWITH]) then Result:= Result + ' --db ' + Quoted(D)
    else if Result = '' then Result:= ' --db ' + Quoted(D)
    else if IsServedLibrary(D) then
    begin
      Result:= Result + ' --library-db ' + Quoted(D);
      Break; { the verb opens one library }
    end;
end;

function LimitOf(pArgs: TJSONObject): Integer;
begin
  Result:= pArgs.GetValue<Integer>(A_LIMIT, LIMIT_DEFAULT);
end;

{ The verb's command line after the executable, without the output switches. }
function VerbLine(const pTool: string; pArgs: TJSONObject; const pServed: TArray<string>): string;
begin
  Result:= SpecOf(pTool).Verb;
  for var A: TArgSpec in ArgsOf(pTool) do
  begin
    if A.Switch = '' then Continue; { db and the cap this unit applies itself }
    var V: TJSONValue:= pArgs.GetValue(A.Name);
    case A.Kind of
      akText : if V <> nil then Result:= Result + (if A.Switch = POSITIONAL then '' else ' ' + A.Switch) + ' ' + Quoted(V.Value);  // dl:ok concat-in-loop@d0a5 -- REVIEWED 2026-12-24 MCPCLI27: a command line of a handful of switches
      akFlag : if V is TJSONTrue then Result:= Result + ' ' + A.Switch;
      akCount: Result:= Result + ' ' + A.Switch + ' ' + IntToStr(LimitOf(pArgs));
      akLine : if V <> nil then Result:= Result + ' ' + A.Switch + ' ' + V.Value;
    end;
  end;
  Result:= Result + DbSwitches(pTool, pArgs, pServed);
end;

{ Runs this engine; raises when it cannot start, is killed on the timeout or crashes. }
function RunVerb(const pLine: string; pTimeoutMs: Cardinal): TProcessResult;
const
  EXIT_LAST_ORDERLY = EXIT_USAGE;
begin
  if not RunCapture(Quoted(ParamStr(0)) + ' ' + pLine + ' --output-encoding utf8', '', pTimeoutMs, Result) then
    raise ECliToolError.Create('the engine could not be started: ' + SysErrorMessage(GetLastError));
  if Result.TimedOut then
    raise ECliToolError.CreateFmt('no answer within %d seconds', [pTimeoutMs div MSecsPerSec]);
  if not InRange(Result.ExitCode, 0, EXIT_LAST_ORDERLY) then
    raise ECliToolError.CreateFmt('exit code %d: %s', [Result.ExitCode, Trim(Result.StdErr + sLineBreak + Result.StdOut)]);
end;

{ At most pLimit rows and about ANSWER_MAX_CHARS characters of a JSON array; the first row is always kept.
  Any other document, and an array within the bounds, comes back as the verb wrote it; a long one loses its layout. }
function Bounded(const pJson: string; pLimit: Integer; out pLeftOut: Integer): string;
var
  Doc : TJSONValue;
  Rows: TStringBuilder;
begin
  Result:= pJson;
  pLeftOut:= 0;
  Doc:= TJSONObject.ParseJSONValue(pJson);
  try
    if Doc is not TJSONArray then Exit;
    var All: TJSONArray:= TJSONArray(Doc);
    var Kept: Integer:= 0;
    Rows:= TStringBuilder.Create;
    try
      while (Kept < Min(All.Count, pLimit)) do
      begin
        var Row: string:= All[Kept].ToJSON;
        if (Kept > 0) and (Rows.Length + Length(Row) > ANSWER_MAX_CHARS) then Break;
        if Kept > 0 then Rows.Append(',');
        Rows.Append(Row);
        Inc(Kept);
      end;
      pLeftOut:= All.Count - Kept;
      if (pLeftOut > 0) or (Length(pJson) > ANSWER_MAX_CHARS) then Result:= '[' + Rows.ToString + ']';
    finally
      Rows.Free;
    end;
  finally
    Doc.Free;
  end;
end;

{ The last lines of a run's log. }
function LogTail(const pLog: string): string;
var
  Lines: TStringList;
begin
  Lines:= TStringList.Create;
  try
    Lines.Text:= Trim(pLog);
    while Lines.Count > LOG_TAIL_LINES do Lines.Delete(0);
    Result:= Trim(Lines.Text);
  finally
    Lines.Free;
  end;
end;

{ Raises unless pDb is the up-to-date-able index of a project: a missing, foreign-scope or
  wrong-version index means hours of parsing or a widened database, never a tool call's side effect.
  Another PROJECT's index is refused by the index verb itself, before it writes. }
procedure CheckReindexTarget(const pDb, pProject: string);
const
  REBUILD = '%s. Run it from a command line: drag-lint %s';
var
  Info: TJSONValue;
begin
  if not TFile.Exists(pDb) then raise ECliToolError.CreateFmt(REBUILD, ['there is no index ' + pDb + ' yet', RenewIndexArgs(pDb, nil, '', pProject)]);
  var Status: TProcessResult:= RunVerb('info --json --db ' + Quoted(pDb), READ_TIMEOUT_MS);
  var Verdict: string:= '';
  Info:= TJSONObject.ParseJSONValue(Status.StdOut);
  try
    if Info <> nil then Verdict:= Info.GetValue<string>('indexes[0].verdict', '');
  finally
    Info.Free;
  end;
  if not MatchStr(Verdict, ['current', 'files-changed', 'resolve-owed', 'library-resolve-owed', 'incomplete']) then
    raise ECliToolError.CreateFmt(REBUILD, ['the index needs more than an incremental run (' + Verdict + ')', RenewIndexArgs(pDb, nil, '', pProject)]);
  var Store: ISymbolStore:= TSQLiteSymbolStore.Create(pDb, {AReadOnly=}True);
  if not SameText(Store.GetMetaValue(SCAN_TYPE_KEY), SCAN_TYPE_PROJECT) then
    raise ECliToolError.Create(pDb + ' is not a project index; indexing a project into it would replace what it holds');
  var Gone: string:= LibraryGone(Store);
  if Gone <> '' then raise ECliToolError.Create('the index was not renewed: ' + Gone);
end;

function RunReindex(pArgs: TJSONObject; const pServed: TArray<string>): TCliToolAnswer;
begin
  Result:= Default(TCliToolAnswer);
  var Project: string:= pArgs.GetValue<string>('project', '');
  if not MatchText(TPath.GetExtension(Project), ['.dproj', '.dpr']) or not TFile.Exists(Project) then
  begin
    Result.ArgError:= 'project must name an existing .dproj or .dpr file: ' + Project;
    Exit;
  end;
  var Db: string:= pArgs.GetValue<string>(A_DB, (if pServed = nil then '' else pServed[0]));
  if not pArgs.GetValue<Boolean>('dry_run', False) then
    CheckReindexTarget(Db, Project);
  var Run: TProcessResult:= RunVerb(VerbLine(T_REINDEX, pArgs, pServed) + BuildArgsOfDb(Db), NO_TIMEOUT);
  if Run.ExitCode <> 0 then raise ECliToolError.Create(LogTail(Run.StdOut + sLineBreak + Run.StdErr));
  Result.Text:= LogTail(Run.StdOut);
  Result.Note:= LogTail(Run.StdErr);
end;

{ A plan-only refactoring: the verb with --preview-json, never --apply. Exit 2 is the verb's own refusal and prints a
  document too; a text that is not a document is a refused argument as for every other tool. }
function RunPreview(const pTool: string; pArgs: TJSONObject; const pServed: TArray<string>): TCliToolAnswer;
begin
  Result:= Default(TCliToolAnswer);
  var Run: TProcessResult:= RunVerb(VerbLine(pTool, pArgs, pServed) + ' --preview-json', READ_TIMEOUT_MS);
  Result.Text:= Trim(Run.StdOut);
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(Result.Text);
  try
    if Doc is not TJSONObject then
    begin
      Result.ArgError:= Trim(Trim(Run.StdErr) + sLineBreak + Result.Text);
      Result.Text:= '';
      Exit;
    end;
  finally
    Doc.Free;
  end;
  Result.Note:= Copy(Trim(Run.StdErr), 1, NOTE_MAX_CHARS);
end;

{ Is pText a JSON array or object? }
function IsDocument(const pText: string): Boolean;
begin
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(pText);
  try
    Result:= (Doc is TJSONArray) or (Doc is TJSONObject);
  finally
    Doc.Free;
  end;
end;

function RunLintTool(const pPath, pDb, pLibraryDb: string; out pNote: string): TArray<TLintFinding>;
begin
  if pPath.Contains(QUOTE) then raise ECliToolError.Create('a path holds no double quote: ' + pPath);
  var Line: string:= 'lint ' + Quoted(pPath) + ' --json --notices-in-findings --no-reindex';
  if pDb <> '' then Line:= Line + ' --db ' + Quoted(pDb);
  if pLibraryDb <> '' then Line:= Line + ' --library-db ' + Quoted(pLibraryDb);
  var Run: TProcessResult:= RunVerb(Line, LINT_TIMEOUT_MS);
  pNote:= Copy(Trim(Run.StdErr), 1, NOTE_MAX_CHARS);
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(Run.StdOut);
  try
    if Doc is not TJSONArray then raise ECliToolError.Create('lint gave no answer: ' + Trim(Run.StdErr + sLineBreak + Run.StdOut));
    SetLength(Result, TJSONArray(Doc).Count);
    for var I: Integer:= 0 to High(Result) do
    begin
      var Row: TJSONValue:= TJSONArray(Doc)[I];
      Result[I]:= Default(TLintFinding);
      Result[I].RuleId   := Row.GetValue<string>('rule', '');
      Result[I].Severity := Row.GetValue<string>('severity', '');
      Result[I].FilePath := Row.GetValue<string>('file_path', '');
      Result[I].StartLine:= Row.GetValue<Integer>('start_line', 0);
      Result[I].StartCol := Row.GetValue<Integer>('start_col', 0);
      Result[I].EndLine  := Row.GetValue<Integer>('end_line', 0);
      Result[I].EndCol   := Row.GetValue<Integer>('end_col', 0);
      Result[I].Message  := Row.GetValue<string>('message', '');
    end;
  finally
    Doc.Free;
  end;
end;

function RunCliTool(const pTool: string; pArgs: TJSONObject; const pServed: TArray<string>): TCliToolAnswer;
var
  LeftOut: Integer;
begin
  Result:= Default(TCliToolAnswer);
  Result.ArgError:= ArgsError(pTool, pArgs);
  if Result.ArgError <> '' then Exit;
  if pTool = T_REINDEX then Exit(RunReindex(pArgs, pServed));
  if SpecOf(pTool).Preview then Exit(RunPreview(pTool, pArgs, pServed));
  var Run: TProcessResult:= RunVerb(VerbLine(pTool, pArgs, pServed) + ' --json',
    if pTool = T_REPAIR_ORDER then LINT_TIMEOUT_MS else READ_TIMEOUT_MS);
  var Said: string:= Trim(Run.StdErr);
  { 2.7 LOCK27: exit 2 with a document and a named unread file = answered without a file that another program holds.
    A refused plan is a document with exit 2 too, but no answer. }
  if (Run.ExitCode = EXIT_USAGE) and not (Said.Contains(NOT_READ_LINE_END) and IsDocument(Run.StdOut)) then
  begin
    Result.ArgError:= Trim(Said + sLineBreak + Trim(Run.StdOut));
    Exit;
  end;
  Result.Text:= Trim(Run.StdOut);
  { Nothing found: the verb says so on stderr and may print no document. }
  if (Run.ExitCode = EXIT_EMPTY) and (Result.Text = '') then Result.Text:= EMPTY_ARRAY;
  Result.Text:= Bounded(Result.Text, LimitOf(pArgs), LeftOut);
  var Cut: string;
  Result.Text:= CutDocument(Result.Text, ANSWER_MAX_CHARS, Cut);
  if Cut <> '' then Said:= Trim('answer shortened; entries kept: ' + Cut + '; narrow the question for the rest' + sLineBreak + Said);
  if LeftOut > 0 then
    Said:= Trim(Format('%d more row(s) left out; narrow the question or raise limit (at most %d)', [LeftOut, LIMIT_MAX]) + sLineBreak + Said);
  Result.Note:= Copy(Said, 1, NOTE_MAX_CHARS);
end;

end.
