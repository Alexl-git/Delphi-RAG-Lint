unit DragLint.Plugin.ReportText;

{ The IDE-free half of the drag-lint > Reports submenu.

  WHY IT IS ITS OWN UNIT. DragLint.Plugin.Reports builds the menu, reads the
  caret and runs `drag-lint ask`; all of that is ToolsAPI-bound and
  cannot be compiled into a console test. Everything that decides WHAT is sent
  and WHAT the user is handed back lives here instead, with no ToolsAPI and no
  VCL, so tests\reportstext\ReportTextTests.dpr (DUnitX) can pin it:

    the question catalog -- every question the chart pipeline accepts, with
      a human caption and the kind of selection it is asked of;
    the DocInsight formatter -- the stdout answer as a /// <remarks> block
      that is strict 7-bit ASCII, wrapped, and NEVER carries the autodoc
      provenance marker (autodoc keeps unmarked content byte-for-byte, so a
      pasted answer survives Auto Doc runs only while it stays unmarked).
      The formatter itself lives in src\charts\DRagLint.Charts.DocInsight
      (the engine must not link a plugin unit); this unit only adds the
      catalog caption and forwards;
    the small parsers -- typeat JSON, a DFM root object line, the ask verb's
      refusal reason and its stale-index reindex commands. }

interface

uses
  System.SysUtils
  , DRagLint.Charts.DocInsight
  ;

type
  /// <summary>What the user has to select before a report question can be
  /// asked. It decides how the menu groups the question and where the target
  /// comes from.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DragLint.Plugin.ReportText.pas) ?, DragLint.Plugin.Reports.BuildReportsMenu (DragLint.Plugin.Reports.pas), DragLint.Plugin.ReportText.ReportGroupCaption (DragLint.Plugin.ReportText.pas) ?</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TReportTargetKind = (
    rtkRoutine,   { the routine at the caret }
    rtkMember,    { the field, property or DFM control at the caret }
    rtkType,      { the type at the caret }
    rtkUnit,      { the active unit }
    rtkProject,   { the whole project: no target to choose }
    rtkName);     { a typed table or column name }

  /// <summary>One question of `drag-lint ask` as the menu offers it.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DragLint.Plugin.ReportText.pas) ?, DragLint.Plugin.Reports.PromptTarget (DragLint.Plugin.Reports.pas) ?, DragLint.Plugin.ReportText.FindReportQuestion (DragLint.Plugin.ReportText.pas), DragLint.Plugin.ReportText.FormatReportAsDocInsight (DragLint.Plugin.ReportText.pas) ?, DragLint.Plugin.ReportText.ReportClickQuestion (DragLint.Plugin.ReportText.pas) (+3 more)</para>
  /// <para>Used in units: DragLint.Plugin.Reports, DragLint.Plugin.ReportText</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TReportQuestion = record
    /// <summary>The -Question value, e.g. 'who-writes'.</summary>
    Id     : string;
    /// <summary>The menu caption: a human phrase ending in '...'.</summary>
    Caption: string;
    /// <summary>What the user selects for this question.</summary>
    Kind   : TReportTargetKind;
  end;

  /// <summary>The two incremental reindex shapes `drag-lint ask` prints for a
  /// stale index.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DragLint.Plugin.ReportText.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TReindexKind = (
    rikProject,   { index --project '<x.dproj>' --db '<db>' }
    rikSection);  { index --all --only <Section> }

  /// <summary>One reindex command parsed from the ask verb's stale-index
  /// message (exit 3).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DragLint.Plugin.ReportText.pas) ?, DragLint.Plugin.Reports.OfferReindex (DragLint.Plugin.Reports.pas) ?, DragLint.Plugin.ReportText.ParseReindexCommands (DragLint.Plugin.ReportText.pas)</para>
  /// <para>Used in units: DragLint.Plugin.Reports, DragLint.Plugin.ReportText</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TReindexCommand = record
    /// <summary>Which of the two shapes it is.</summary>
    Kind       : TReindexKind;
    /// <summary>The project file, for rikProject.</summary>
    ProjectFile: string;
    /// <summary>The index database, for rikProject.</summary>
    Db         : string;
    /// <summary>The manifest section name, for rikSection.</summary>
    Section    : string;
  end;

const
  /// <summary>Longest line FormatReportAsDocInsight emits, '/// ' included --
  /// except a report header's COMMAND line, which is never wrapped. An alias of
  /// DRagLint.Charts.DocInsight.DOCINSIGHT_MAX_LINE, kept for existing callers.</summary>
  REPORT_DOC_MAX_LINE = DOCINSIGHT_MAX_LINE;

  /// <summary>Number of questions in REPORT_QUESTIONS.</summary>
  REPORT_QUESTION_COUNT = 47;

  /// <summary>Every question of charts\src\New-DiagramArtifact.ps1's
  /// ValidateSet, in menu order within each group. Grouping follows the "You
  /// select" section of docs\wiki\ask-&lt;question&gt;.md.</summary>
  /// <remarks>tests\plugin\run_reports_text.ps1 compares this list two-way
  /// against the ValidateSet, so the two cannot drift silently. 'implementors'
  /// (1.40) is answered in-process only; it is in the ValidateSet as a catalog entry.</remarks>
  REPORT_QUESTIONS: array[0..REPORT_QUESTION_COUNT - 1] of TReportQuestion = (
    (Id: 'butterfly'       ; Caption: 'Callers and callees (butterfly chart)...'              ; Kind: rtkRoutine),
    (Id: 'who-calls'       ; Caption: 'Who calls this routine...'                             ; Kind: rtkRoutine),
    (Id: 'what-it-calls'   ; Caption: 'What this routine calls...'                            ; Kind: rtkRoutine),
    (Id: 'path'            ; Caption: 'Call path from this routine to another...'             ; Kind: rtkRoutine),
    (Id: 'effects'         ; Caption: 'What this routine changes (side effects)...'           ; Kind: rtkRoutine),
    (Id: 'touches-tables'  ; Caption: 'Which tables this routine touches...'                  ; Kind: rtkRoutine),
    (Id: 'exception-paths' ; Caption: 'Which exceptions escape this routine...'               ; Kind: rtkRoutine),
    (Id: 'crosses-boundary'; Caption: 'Does this routine leave the process...'                ; Kind: rtkRoutine),
    (Id: 'protocol-trace'  ; Caption: 'Where this protocol command travels...'                ; Kind: rtkRoutine),
    (Id: 'change-impact'   ; Caption: 'What a change here would break...'                     ; Kind: rtkRoutine),
    (Id: 'tested-by'       ; Caption: 'Which tests reach this code...'                        ; Kind: rtkRoutine),
    (Id: 'who-writes'      ; Caption: 'Who writes this field...'                              ; Kind: rtkMember ),
    (Id: 'who-reads'       ; Caption: 'Who reads this field...'                               ; Kind: rtkMember ),
    (Id: 'feeds-from'      ; Caption: 'What feeds this control (back to the column)...'       ; Kind: rtkMember ),
    (Id: 'lands-where'     ; Caption: 'Where this field lands in the database...'             ; Kind: rtkMember ),
    (Id: 'round-trip'      ; Caption: 'Field round-trip (grid -> server -> SQL)...'           ; Kind: rtkMember ),
    (Id: 'class-surface'   ; Caption: 'What this type exposes (class surface)...'             ; Kind: rtkType   ),
    (Id: 'hierarchy'       ; Caption: 'Ancestors and descendants (hierarchy)...'              ; Kind: rtkType   ),
    (Id: 'wiring'          ; Caption: 'Who registers and resolves this interface...'          ; Kind: rtkType   ),
    (Id: 'implementors'    ; Caption: 'Who implements this interface (implementors)...'       ; Kind: rtkType   ),
    (Id: 'event-wiring'    ; Caption: 'Which handler runs on which event (form)...'           ; Kind: rtkType   ),
    (Id: 'lifecycle'       ; Caption: 'Form lifecycle (create -> show -> destroy)...'         ; Kind: rtkType   ),
    (Id: 'deps'            ; Caption: 'Dependencies of this unit...'                          ; Kind: rtkUnit   ),
    (Id: 'architecture'    ; Caption: 'Project architecture (layered zones)...'               ; Kind: rtkProject),
    (Id: 'cycles'          ; Caption: 'Circular unit dependencies...'                         ; Kind: rtkProject),
    (Id: 'consumers'       ; Caption: 'Who uses this table or column...'                      ; Kind: rtkName   ),
    (Id: 'shown-where'     ; Caption: 'Where this database column is shown...'                ; Kind: rtkName   ),
    (Id: 'value-origin'    ; Caption: 'Where this value comes from...'                       ; Kind: rtkMember ),
    (Id: 'value-use'       ; Caption: 'Where this value goes...'                             ; Kind: rtkMember ),
    (Id: 'class-diagram'   ; Caption: 'Class diagram of this type...'                        ; Kind: rtkType   ),
    (Id: 'sequence'        ; Caption: 'Sequence of calls in this routine...'                 ; Kind: rtkRoutine),
    (Id: 'control-flow'    ; Caption: 'Control flow of this routine...'                      ; Kind: rtkRoutine),
    (Id: 'sent-not-handled'; Caption: 'Commands sent but never handled...'                   ; Kind: rtkProject),
    (Id: 'dependency-matrix'; Caption: 'Unit dependency matrix...'                           ; Kind: rtkProject),
    (Id: 'main-sequence'   ; Caption: 'Abstractness and instability (main sequence)...'      ; Kind: rtkProject),
    (Id: 'architecture-delta'; Caption: 'What changed in the unit dependencies (before and after)...'; Kind: rtkProject),
    (Id: 'risk'            ; Caption: 'Risky untested routines (complexity x missing coverage)...'; Kind: rtkProject),
    (Id: 'hotspots'        ; Caption: 'Hotspots: size and complexity (treemap)...'           ; Kind: rtkProject),
    (Id: 'change-coupling' ; Caption: 'Units that change together...'                        ; Kind: rtkProject),
    (Id: 'container-map'   ; Caption: 'DI container map (registrations and resolves)...'     ; Kind: rtkProject),
    (Id: 'field-journey'   ; Caption: 'Field journey: column to save path...'                ; Kind: rtkName   ),
    (Id: 'table-relations' ; Caption: 'Table relations (foreign keys and lookups)...'        ; Kind: rtkProject),
    (Id: 'form-data-map'   ; Caption: 'Form data map (datasets, sources, bound controls)...' ; Kind: rtkType   ),
    (Id: 'findings-map'    ; Caption: 'Findings map: lint findings per unit (treemap)...'   ; Kind: rtkProject),
    (Id: 'thread-map'      ; Caption: 'Thread map: what thread code touches...'             ; Kind: rtkProject),
    (Id: 'datamodule-map'  ; Caption: 'Data module map (components, connections, consumers)...' ; Kind: rtkType   ),
    (Id: 'knowledge-map'   ; Caption: 'Units at risk: few people know them (knowledge map)...' ; Kind: rtkProject));

/// <summary>The section header the menu shows above a group of questions.</summary>
/// <param name="pKind">The selection kind the group is asked of.</param>
/// <returns>A non-empty, human header such as 'Routine at the cursor'.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.Reports.BuildReportsMenu (DragLint.Plugin.Reports.pas)</para>
/// <para>Returns: 'Routine at the cursor'; 'Field, property or grid column at the cursor'; 'Type at the cursor'; 'This unit'; 'This project'; 'Table or column (typed name)'</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ReportGroupCaption(pKind: TReportTargetKind): string;

/// <summary>Looks a question up by its -Question id.</summary>
/// <param name="pId">The id, e.g. 'round-trip'; compared case-insensitively.</param>
/// <param name="pQuestion">Receives the catalog entry; a default record when
/// not found.</param>
/// <returns>True when the id is in REPORT_QUESTIONS.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.ReportText.FormatReportAsDocInsight (DragLint.Plugin.ReportText.pas)</para>
/// <para>Calls: Default, SameText</para>
/// <para>Returns: True; False</para>
/// <para>Mutates: pQuestion (out)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function FindReportQuestion(const pId: string; out pQuestion: TReportQuestion): Boolean;

/// <summary>Turns a `drag-lint ask --plain` stdout answer into a DocInsight remarks
/// block ready to paste above a declaration.</summary>
/// <param name="pQuestionId">The question that was asked.</param>
/// <param name="pTarget">The target that was sent.</param>
/// <param name="pDate">When it was asked; only the date part is printed.</param>
/// <param name="pAnswer">The captured output of a run that exited 0.</param>
/// <returns>CRLF-separated lines, each starting with '///', opening with
/// '/// &lt;remarks&gt;' and closing with '/// &lt;/remarks&gt;'. The first
/// sentence names the question, the target and the date.</returns>
/// <remarks>
/// Guarantees, each pinned by a test: strict 7-bit ASCII (dashes and
/// arrows become -- and ->, anything else unknown becomes '?'); no line longer
/// than REPORT_DOC_MAX_LINE (an over-long token is split); the autodoc
/// provenance marker never appears; '&lt;' and '&amp;' are XML-escaped; a
/// row's '@File.pas:line' anchor is rendered '(File.pas:line)'; the
/// '... +N more ... not shown' disclosure is kept. Dropped: the BUNDLE and
/// top-level INDEX header lines, a trace's REGENERATE line, and any
/// 'ask-report:' or 'WARNING:' line that reached the shared stdout/stderr
/// pipe. An answer with nothing left says so in a sentence.
/// An answer whose first line is the report header sentence
/// (charts\src\Ask-Report.ps1, spec section 3) keeps it, and its COMMAND line is
/// emitted on ONE line, unwrapped -- the only line allowed past
/// REPORT_DOC_MAX_LINE, because the line must rerun as typed.
/// A thin forwarder: looks pQuestionId's caption up in REPORT_QUESTIONS
/// (case-insensitive) and calls DRagLint.Charts.DocInsight.FormatAnswerAsDocInsight,
/// which owns the format.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.Reports.HandleReportDone (DragLint.Plugin.Reports.pas)</para>
/// <para>Calls: DRagLint.Charts.DocInsight.FormatAnswerAsDocInsight, DragLint.Plugin.ReportText.FindReportQuestion</para>
/// <para>Returns: FormatAnswerAsDocInsight(Phrase, pQuestionId, pTarget, pDate, pAnswer)</para>
/// <seealso cref="DRagLint.Charts.DocInsight.FormatAnswerAsDocInsight"/>
/// <seealso cref="DragLint.Plugin.ReportText.FindReportQuestion"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function FormatReportAsDocInsight(const pQuestionId, pTarget: string; pDate: TDateTime; const pAnswer: string): string;

/// <summary>Reads the "resolved" field of `drag-lint typeat --format json`.</summary>
/// <param name="pOutput">The captured output; notes printed before or after
/// the JSON document are tolerated.</param>
/// <returns>The resolved qualified name, or '' when there is none.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.Reports.CaretTargetThen (DragLint.Plugin.Reports.pas)</para>
/// <para>Calls: Copy, LastDelimiter, Pos, TJSONObject, Trim</para>
/// <para>Returns: ''; Trim(TJSONObject(V).GetValue&lt;string&gt;('resolved', ''))</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ParseTypeAtResolved(const pOutput: string): string;

/// <summary>What the target box of a routine question opens with.</summary>
/// <param name="pResolved">typeat's resolved name at the caret ('' = none).</param>
/// <param name="pEnclosing">The routine whose body holds the caret line ('' = none or unknown).</param>
/// <param name="pBare">The identifier at the caret ('' = none; may be a keyword such as raise).</param>
/// <returns>pResolved when set, else pEnclosing, else pBare (each trimmed).</returns>
/// <remarks>Pure. 1.70: with the caret on `raise`, a blank or a local, the box opened with the keyword or empty;
/// a routine question is about the routine around the caret then.</remarks>
function RoutineQuestionTarget(const pResolved, pEnclosing, pBare: string): string;

/// <summary>The --db arguments of a plugin command that reads symbols by name: the project index, then the platform library.</summary>
/// <param name="pProjDb">The project index; '' leaves it out.</param>
/// <param name="pLibraryDb">The platform library index; '' (no library resolved) or the same file as pProjDb leaves it out.</param>
/// <returns>' --db "proj" --db "lib"' with a leading blank, or fewer parts; '' when both are empty.</returns>
/// <remarks>Only for questions about a NAME (which unit declares X, what X descends from, what is under the caret).
/// A "who calls X" question stays on the project index alone: a library DB holds no caller of project code.
/// Pure; the caller checks that the library file exists.</remarks>
function DbArgsWithLibrary(const pProjDb, pLibraryDb: string): string;

/// <summary>The typeat command (without the exe) the Type at Cursor report, the Reports caret lookup and Rename send.</summary>
/// <param name="pFile">The source file.</param>
/// <param name="pRow">1-based line.</param>
/// <param name="pCol">1-based column.</param>
/// <param name="pProjDb">The project index.</param>
/// <param name="pLibraryDb">The platform library index ('' = none).</param>
/// <param name="pFormat">'text' or 'json'.</param>
/// <returns>`typeat "file:row:col"` plus the --db arguments of DbArgsWithLibrary and `--format`.</returns>
function TypeAtCmdTail(const pFile: string; pRow, pCol: Integer; const pProjDb, pLibraryDb, pFormat: string): string;

/// <summary>The find-unit command (without the exe) of Find Unit for Symbol.</summary>
/// <param name="pSym">The symbol to find the declaring unit of.</param>
/// <param name="pPas">The unit whose uses clause is edited when pApplyArg is --apply.</param>
/// <param name="pApplyArg">'' (preview) or ' --apply'.</param>
/// <param name="pProjDb">The project index.</param>
/// <param name="pLibraryDb">The platform library index ('' = none); an RTL / VCL symbol is declared there.</param>
/// <returns>`find-unit --name .. --in ..` plus the --db arguments of DbArgsWithLibrary.</returns>
function FindUnitCmdTail(const pSym, pPas, pApplyArg, pProjDb, pLibraryDb: string): string;

/// <summary>The `query ancestors` command (without the exe) of Ancestors of Type.</summary>
/// <param name="pType">The type name.</param>
/// <param name="pProjDb">The project index.</param>
/// <param name="pLibraryDb">The platform library index ('' = none); the chain of a project class ends in the library.</param>
/// <returns>`query ancestors --name ..` plus the --db arguments of DbArgsWithLibrary.</returns>
function AncestorsCmdTail(const pType, pProjDb, pLibraryDb: string): string;

/// <summary>The `query descendants` command (without the exe) of Descendants of Type.</summary>
/// <param name="pType">The ancestor type name.</param>
/// <param name="pProjDb">The project index.</param>
/// <param name="pLibraryDb">The platform library index ('' = none); an RTL / VCL class has library descendants.</param>
/// <returns>`query descendants --of ..` plus the --db arguments of DbArgsWithLibrary.</returns>
/// <remarks>The engine merges the names of every --db and drops repeats, so a project type lists the same rows with or without the library.</remarks>
function DescendantsCmdTail(const pType, pProjDb, pLibraryDb: string): string;

/// <summary>The `helpers-of` command (without the exe) of Helpers of Type.</summary>
/// <param name="pType">The helped type name.</param>
/// <param name="pProjDb">The project index.</param>
/// <param name="pLibraryDb">The platform library index ('' = none); an RTL / VCL type has helpers declared there.</param>
/// <returns>`helpers-of ..` plus the --db arguments of DbArgsWithLibrary.</returns>
/// <remarks>The engine reads every --db and drops a helper listed twice, so a project type lists the same rows with or without the library.</remarks>
function HelpersOfCmdTail(const pType, pProjDb, pLibraryDb: string): string;

/// <summary>Parses the first line of a text DFM ('object frmX: TfrmX').</summary>
/// <param name="pFirstLine">The line; 'object', 'inherited' and 'inline' are
/// accepted.</param>
/// <param name="pName">Receives the root component (form instance) name.</param>
/// <param name="pClass">Receives the root class name.</param>
/// <returns>False for anything else, including a binary DFM.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.Reports.ControlTargetFromDfm (DragLint.Plugin.Reports.pas)</para>
/// <para>Returns: M.Success</para>
/// <para>Mutates: pName (out), pClass (out)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ParseDfmRootObject(const pFirstLine: string; out pName, pClass: string): Boolean;

/// <summary>Rewrites a typeat answer for a DFM control into the
/// &lt;FormInstance&gt;.&lt;Control&gt; form the control questions take.</summary>
/// <param name="pQName">Typically Unit.TForm.Control, as typeat resolves a
/// component field.</param>
/// <param name="pRootName">The DFM root instance name, '' when unknown.</param>
/// <param name="pRootClass">The DFM root class name, '' when unknown.</param>
/// <returns>pRootName + '.' + Control when the owning class equals pRootClass
/// (case-insensitive); otherwise pQName unchanged.</returns>
/// <remarks>
/// Measured 2026-10-05 on the frozen ORM3 clones: feeds-from and
/// lands-where refuse Blueprint4.TfrmBlueprint4.dxDBGrid1OperationVName (exit
/// 1) and answer frmBlueprint4.dxDBGrid1OperationVName (exit 0); round-trip
/// accepts both. An ORM property (uCAUSFAIL.TmcCAUSFAIL.REASON) is not on the
/// form's class and is left alone.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.Reports.ControlTargetFromDfm (DragLint.Plugin.Reports.pas)</para>
/// <para>Calls: SameText</para>
/// <para>Returns: pQName; pRootName + '.' + Parts[High(Parts)]</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function FormControlTarget(const pQName, pRootName, pRootClass: string): string;

/// <summary>The unit part of a member qualified name -- where its DFM is.</summary>
/// <param name="pQName">Unit.Class.Member; the unit name may itself be dotted.</param>
/// <returns>Everything before the last two parts, or '' when the name has
/// fewer than three parts (an instance target such as frmX.Edit1 names no
/// unit).</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.Reports.ControlTargetFromDfm (DragLint.Plugin.Reports.pas)</para>
/// <para>Returns: ''; string.Join('.', Parts, 0, Length(Parts) - (QNAME_MEMBER_PARTS - 1))</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function QNameUnitName(const pQName: string): string;

/// <summary>True for the questions whose target is a form control and so
/// should go through FormControlTarget.</summary>
/// <param name="pQuestionId">The question id.</param>
/// <returns>True for feeds-from, lands-where and round-trip.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.Reports.ChooseTargetThen (DragLint.Plugin.Reports.pas)</para>
/// <para>Calls: MatchText</para>
/// <para>Returns: MatchText(pQuestionId, ['feeds-from', 'lands-where', 'round-trip'])</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function QuestionTakesFormControl(const pQuestionId: string): Boolean;

/// <summary>True for the questions that need a second routine (-To) besides
/// the target.</summary>
/// <param name="pQuestionId">The question id.</param>
/// <returns>True for path (routine A is the target, routine B is -To).</returns>
/// <remarks>
/// The caret supplies routine A only; the menu prompts for B.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.Reports.InvokeReportQuestionAt (DragLint.Plugin.Reports.pas)</para>
/// <para>Calls: SameText</para>
/// <para>Returns: SameText(pQuestionId, 'path')</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function QuestionTakesSecondRoutine(const pQuestionId: string): Boolean;

/// <summary>Whether a typed target may be sent at all.</summary>
/// <param name="pTarget">The target from the prompt.</param>
/// <returns>False for an empty or blank target and for one containing a double
/// quote, which would break the quoted command-line argument.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.Reports.PromptSecondRoutine (DragLint.Plugin.Reports.pas), DragLint.Plugin.Reports.PromptTarget (DragLint.Plugin.Reports.pas)</para>
/// <para>Calls: Pos, Trim</para>
/// <para>Returns: (Trim(pTarget) &lt;&gt; '') and (Pos('"', pTarget) = 0)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsValidReportTarget(const pTarget: string): Boolean;

/// <summary>Decides which catalog question a drag-lint &gt; Reports menu click asks.</summary>
/// <param name="pSender">The click's Sender; only named in pProblem, never
/// consulted for the question. May be nil.</param>
/// <param name="pBoundIndex">The REPORT_QUESTIONS index bound to the item's click
/// handler when the menu was built.</param>
/// <param name="pQuestion">Receives the catalog entry; a default record when refused.</param>
/// <param name="pProblem">Why no question is asked; '' when one is.</param>
/// <returns>True when pBoundIndex names a catalog question.</returns>
/// <remarks>
/// 1.51.2 RPT: the click used to read the question from TMenuItem(Sender).Tag
/// and returned silently when Sender was not a TMenuItem or the Tag was out of
/// range, so a click in the IDE's main menu did nothing and logged nothing. The
/// index is now bound to the click handler itself, so neither the Sender's class
/// nor the item's Tag can change or drop the question.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.Reports.InvokeReportQuestionAt (DragLint.Plugin.Reports.pas)</para>
/// <para>Calls: Default, Format, InRange</para>
/// <para>Returns: InRange(pBoundIndex, Low(REPORT_QUESTIONS), High(REPORT_QUESTIONS))</para>
/// <para>Mutates: pProblem (out), pQuestion (out)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ReportClickQuestion(pSender: TObject; pBoundIndex: Integer; out pQuestion: TReportQuestion;
  out pProblem: string): Boolean;

/// <summary>The command line that runs one question through the engine's `ask` verb.</summary>
/// <param name="pEngine">The drag-lint.exe the plugin uses.</param>
/// <param name="pQuestionId">The question id, e.g. 'who-writes'.</param>
/// <param name="pTarget">The --target value; must pass IsValidReportTarget.</param>
/// <param name="pInFile">The active file, passed as --in so the engine resolves the
/// project index itself.</param>
/// <param name="pTo">Routine B for a question that takes one (see
/// QuestionTakesSecondRoutine), passed as --to; '' omits --to. Must pass
/// IsValidReportTarget when given.</param>
/// <param name="pOpen">True (default) adds --open, so the engine opens the bundle in the browser; False (1.60:
/// the drag-lint Chart panel shows it, DragLint.Plugin.ChartFrame) leaves it out.</param>
/// <returns>"engine" ask &lt;id&gt; --target "t" [--to "b"] --in "f" --plain [--open], so a
/// chart opens in the browser (or, without --open, in the panel). Every value is quoted the way CommandLineToArgvW splits it (an
/// embedded quote becomes \", backslashes before a quote or the closing quote are doubled), so
/// the engine receives each value exactly.</returns>
/// <remarks>
/// --plain is load-bearing: HandleReportDone wraps the answer in its
/// own DocInsight block (FormatReportAsDocInsight), and without --plain the
/// verb would print a block of its own, wrapped twice. No pwsh and no
/// Ask-Report.ps1 are needed here: the engine answers every question
/// in-process (all 26 since the CHARTS port).
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.Reports.InvokeReportQuestionAt (DragLint.Plugin.Reports.pas), DragLint.Plugin.Reports.RecentreFromChart (DragLint.Plugin.Reports.pas)</para>
/// <para>Calls: DragLint.Plugin.CmdQuote.QuoteCmdArgAlways, Format, Trim</para>
/// <seealso cref="DragLint.Plugin.CmdQuote.QuoteCmdArgAlways"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function BuildAskCmdLine(const pEngine, pQuestionId, pTarget, pInFile: string; const pTo: string = '';
  pOpen: Boolean = True): string;
/// <summary>The reason `drag-lint ask` gave for a non-zero exit.</summary>
/// <param name="pOutput">The captured stdout+stderr.</param>
/// <returns>Everything from the first 'ask-report:' line on, with that prefix
/// removed; the trimmed output when there is no such line.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.Reports.HandleReportDone (DragLint.Plugin.Reports.pas), DragLint.Plugin.Reports.OfferReindex (DragLint.Plugin.Reports.pas)</para>
/// <para>Calls: Copy, DragLint.Plugin.ReportText.SplitLines, StartsText, Trim, TrimLeft, TrimRight</para>
/// <para>Returns: SB.ToString</para>
/// <seealso cref="DragLint.Plugin.ReportText.SplitLines"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function AskReportReason(const pOutput: string): string;
/// <summary>The message for an engine that predates the `ask` verb.</summary>
/// <param name="pExit">The exit code of the ask run.</param>
/// <param name="pOutput">The captured stdout+stderr.</param>
/// <returns>'The drag-lint engine is too old for the Reports menu (no "ask" command) --
/// update the engine.' when pExit is 2 and a line of pOutput reads 'unknown command: ask'
/// (any case, any prefix such as 'ERROR: '); '' otherwise.</returns>
/// <remarks>
/// An old engine answers `ask` with that line followed by its whole help banner,
/// which AskReportReason would otherwise put into the dialog.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.Reports.HandleReportDone (DragLint.Plugin.Reports.pas)</para>
/// <para>Calls: DragLint.Plugin.ReportText.SplitLines, EndsText, Trim</para>
/// <para>Returns: ''; 'The drag-lint engine is too old for the Reports menu (no "ask" command) -- update the engine.'</para>
/// <seealso cref="DragLint.Plugin.ReportText.SplitLines"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function AskEngineTooOldMessage(pExit: Integer; const pOutput: string): string;

/// <summary>The unit `drag-lint ask` names when no index covers it.</summary>
/// <param name="pOutput">The captured stdout+stderr of a run that exited 2.</param>
/// <returns>The file of the 'no index covers ...' reason; '' for every other setup problem.</returns>
/// <remarks>The engine's advice is a command line, so the plugin offers the same remedy itself (Reports.OfferIndexForFile).</remarks>
function UnindexedFileOf(const pOutput: string): string;

/// <summary>The indexes `drag-lint ask` lists when more than one covers the unit and it cannot choose.</summary>
/// <param name="pOutput">The captured stdout+stderr of a run that exited 2.</param>
/// <returns>The index files of the 'N indexes cover ...' reason, in order; nil for every other setup problem.</returns>
/// <remarks>The engine then asks for --project on the command line; the plugin decides with ActiveIndexAmong or asks the user, and runs
/// the question again (AskCmdLineOnIndex).</remarks>
function CoveringIndexesOf(const pOutput: string): TArray<string>;

/// <summary>The index of the active project, when it is one of those that cover the unit.</summary>
/// <param name="pIndexes">What CoveringIndexesOf returned.</param>
/// <param name="pActiveDb">The index of the active project; '' = there is none.</param>
/// <returns>That entry of pIndexes; '' = the active project does not decide it.</returns>
function ActiveIndexAmong(const pIndexes: TArray<string>; const pActiveDb: string): string;

/// <summary>The same question on one chosen index.</summary>
/// <param name="pCmdLine">A command line of BuildAskCmdLine.</param>
/// <param name="pDb">The index file.</param>
/// <returns>pCmdLine with --db added.</returns>
function AskCmdLineOnIndex(const pCmdLine, pDb: string): string;

/// <summary>What the user is asked when `drag-lint ask` refused a question that compares two indexes.</summary>
/// <param name="pOutput">The captured stdout+stderr of a run that exited 1.</param>
/// <returns>The question; '' when the refusal has another reason.</returns>
function OtherIndexQuestion(const pOutput: string): string;

/// <summary>The same question with the index it is compared with.</summary>
/// <param name="pCmdLine">A command line of BuildAskCmdLine.</param>
/// <param name="pDb">The other index file.</param>
/// <returns>pCmdLine with --counterpart-db added.</returns>
function AskCmdLineWithOtherIndex(const pCmdLine, pDb: string): string;

/// <summary>The name `drag-lint ask` refused because several symbols carry it.</summary>
/// <param name="pOutput">The captured stdout+stderr of a run that exited 1.</param>
/// <param name="pName">The name as the user typed it: the target, or the second routine of a path question.</param>
/// <param name="pPlaces">Unit.Class.Member with file and line, one per symbol the engine lists.</param>
/// <param name="pMore">How many more there are that it does not list.</param>
/// <returns>The qualified names, in the order of pPlaces; nil for every other refusal, and when all of them are one and the same
/// name (overloads), since asking again could not tell them apart.</returns>
function AmbiguousTargetsOf(const pOutput: string; out pName: string; out pPlaces: TArray<string>; out pMore: Integer): TArray<string>;

/// <summary>The same question about the symbol the user picked.</summary>
/// <param name="pCmdLine">A command line of BuildAskCmdLine.</param>
/// <param name="pName">What AmbiguousTargetsOf returned in pName.</param>
/// <param name="pPicked">The qualified name that replaces it.</param>
/// <returns>pCmdLine with that value of --target or --to replaced.</returns>
function AskCmdLineOnTarget(const pCmdLine, pName, pPicked: string): string;

/// <summary>Says that no index covers a unit.</summary>
/// <param name="pFile">The unit; only its file name is shown.</param>
/// <returns>One sentence.</returns>
function NoIndexSentence(const pFile: string): string;

/// <summary>The question before a project is registered with drag-lint and indexed.</summary>
/// <param name="pWhy">The first sentence: why it is asked; '' = no index section owns the project yet.</param>
/// <param name="pProject">The project file, named in the text.</param>
/// <param name="pManifest">The manifest that Yes writes to, named in the text.</param>
/// <returns>The text of a Yes / No box. It says that nothing was changed yet and names no command line.</returns>
function RegisterProjectQuestion(const pWhy, pProject, pManifest: string): string;

/// <summary>The question for a unit that is missing from the index of the active, registered project.</summary>
/// <param name="pFile">The unit.</param>
/// <param name="pProject">The active project file.</param>
/// <returns>The text of a Yes / No box: rebuild that index now?</returns>
function NotInProjectIndexQuestion(const pFile, pProject: string): string;

/// <summary>The incremental reindex commands in a stale-index message.</summary>
/// <param name="pOutput">The captured output of a run that exited 3.</param>
/// <returns>One entry per recognised command, in order.</returns>
/// <remarks>
/// Accepts exactly the two shapes `drag-lint ask` prints -- `index
/// --project '&lt;p&gt;' --db '&lt;db&gt;'` and `index --all --only
/// &lt;Section&gt;` -- and nothing else: a folder target (which would widen a
/// project DB into a directory DB) and a --rebuild are never returned.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.Reports.OfferReindex (DragLint.Plugin.Reports.pas)</para>
/// <para>Calls: Default, DragLint.Plugin.ReportText.SplitLines</para>
/// <seealso cref="DragLint.Plugin.ReportText.SplitLines"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ParseReindexCommands(const pOutput: string): TArray<TReindexCommand>;

implementation

uses
  System.Classes
  , System.Math
  , System.StrUtils
  , System.JSON
  , System.RegularExpressions
  , DragLint.Plugin.CmdQuote
  ;

const
  CRLF = #13#10;
  ASK_PREFIX = 'ask-report:';
  { Unit + Class + Member: the fewest dotted parts a member qname has }
  QNAME_MEMBER_PARTS = 3;

function ReportGroupCaption(pKind: TReportTargetKind): string;
begin
  case pKind of
    rtkRoutine: Result:= 'Routine at the cursor';
    rtkMember : Result:= 'Field, property or grid column at the cursor';
    rtkType   : Result:= 'Type at the cursor';
    rtkUnit   : Result:= 'This unit';
    rtkProject: Result:= 'This project';
  else
    Result:= 'Table or column (typed name)';
  end;
end;

function FindReportQuestion(const pId: string; out pQuestion: TReportQuestion): Boolean;
begin
  pQuestion:= Default(TReportQuestion);
  for var Q: TReportQuestion in REPORT_QUESTIONS do
    if SameText(Q.Id, pId) then
    begin
      pQuestion:= Q;
      Exit(True);
    end;
  Result:= False;
end;

{ ---- formatter: forwards to DRagLint.Charts.DocInsight ---- }

function SplitLines(const pText: string): TArray<string>;
begin
  Result:= StringReplace(StringReplace(pText, #13#10, #10, [rfReplaceAll]), #13, #10, [rfReplaceAll]).Split([#10]);
end;

function FormatReportAsDocInsight(const pQuestionId, pTarget: string; pDate: TDateTime; const pAnswer: string): string;
var
  Q     : TReportQuestion;
  Phrase: string;
begin
  Phrase:= '';
  if FindReportQuestion(pQuestionId, Q) then Phrase:= Q.Caption.TrimRight(['.']);
  Result:= FormatAnswerAsDocInsight(Phrase, pQuestionId, pTarget, pDate, pAnswer);
end;

{ ---- glue parsers ---- }

function ParseTypeAtResolved(const pOutput: string): string;
var
  B, E: Integer;
  V   : TJSONValue;
begin
  Result:= '';
  B:= Pos('{', pOutput);
  E:= LastDelimiter('}', pOutput);
  if (B = 0) or (E <= B) then Exit;
  V:= TJSONObject.ParseJSONValue(Copy(pOutput, B, E - B + 1));
  if V = nil then Exit;
  try
    if V is TJSONObject then Result:= Trim(TJSONObject(V).GetValue<string>('resolved', ''));
  finally
    V.Free;
  end;
end;

function RoutineQuestionTarget(const pResolved, pEnclosing, pBare: string): string;
begin
  Result:= Trim(pResolved);
  if Result = '' then Result:= Trim(pEnclosing);
  if Result = '' then Result:= Trim(pBare);
end;

function DbArgsWithLibrary(const pProjDb, pLibraryDb: string): string;
begin
  Result:= '';
  if pProjDb <> '' then Result:= Format(' --db "%s"', [pProjDb]);
  if (pLibraryDb <> '') and not SameText(pLibraryDb, pProjDb) then Result:= Result + Format(' --db "%s"', [pLibraryDb]);
end;

function TypeAtCmdTail(const pFile: string; pRow, pCol: Integer; const pProjDb, pLibraryDb, pFormat: string): string;
begin
  Result:= Format('typeat "%s:%d:%d"%s --format %s', [pFile, pRow, pCol, DbArgsWithLibrary(pProjDb, pLibraryDb), pFormat]);
end;

function FindUnitCmdTail(const pSym, pPas, pApplyArg, pProjDb, pLibraryDb: string): string;
begin
  Result:= Format('find-unit --name "%s" --in "%s"%s%s', [pSym, pPas, pApplyArg, DbArgsWithLibrary(pProjDb, pLibraryDb)]);
end;

function AncestorsCmdTail(const pType, pProjDb, pLibraryDb: string): string;
begin
  Result:= Format('query ancestors --name "%s"%s', [pType, DbArgsWithLibrary(pProjDb, pLibraryDb)]);
end;

function DescendantsCmdTail(const pType, pProjDb, pLibraryDb: string): string;
begin
  Result:= Format('query descendants --of "%s"%s', [pType, DbArgsWithLibrary(pProjDb, pLibraryDb)]);
end;

function HelpersOfCmdTail(const pType, pProjDb, pLibraryDb: string): string;
begin
  Result:= Format('helpers-of "%s"%s', [pType, DbArgsWithLibrary(pProjDb, pLibraryDb)]);
end;

function ParseDfmRootObject(const pFirstLine: string; out pName, pClass: string): Boolean;
var
  M: TMatch;
begin
  pName:= '';
  pClass:= '';
  M:= TRegEx.Match(pFirstLine, '^\s*(?:object|inherited|inline)\s+([A-Za-z_]\w*)\s*:\s*([A-Za-z_][\w.]*)', [roIgnoreCase]);
  Result:= M.Success;
  if Result then
  begin
    pName:= M.Groups[1].Value;
    pClass:= M.Groups[2].Value;
  end;
end;

function FormControlTarget(const pQName, pRootName, pRootClass: string): string;
var
  Parts: TArray<string>;
begin
  Result:= pQName;
  if (pRootName = '') or (pRootClass = '') then Exit;
  Parts:= pQName.Split(['.']);
  { Unit.TForm.Control at least: the owning class is the second-to-last part }
  if Length(Parts) < QNAME_MEMBER_PARTS then Exit;
  if SameText(Parts[High(Parts) - 1], pRootClass) then
    Result:= pRootName + '.' + Parts[High(Parts)];
end;

function QNameUnitName(const pQName: string): string;
var
  Parts: TArray<string>;
begin
  Result:= '';
  Parts:= pQName.Split(['.']);
  if Length(Parts) >= QNAME_MEMBER_PARTS then
    Result:= string.Join('.', Parts, 0, Length(Parts) - (QNAME_MEMBER_PARTS - 1));
end;

function QuestionTakesFormControl(const pQuestionId: string): Boolean;
begin
  Result:= MatchText(pQuestionId, ['feeds-from', 'lands-where', 'round-trip']);
end;

function QuestionTakesSecondRoutine(const pQuestionId: string): Boolean;
begin
  Result:= SameText(pQuestionId, 'path');
end;

function IsValidReportTarget(const pTarget: string): Boolean;
begin
  Result:= (Trim(pTarget) <> '') and (not pTarget.Contains('"'));
end;

function ReportClickQuestion(pSender: TObject; pBoundIndex: Integer; out pQuestion: TReportQuestion;
  out pProblem: string): Boolean;
begin
  pProblem:= '';
  pQuestion:= Default(TReportQuestion);
  Result:= InRange(pBoundIndex, Low(REPORT_QUESTIONS), High(REPORT_QUESTIONS));
  if Result then
    pQuestion:= REPORT_QUESTIONS[pBoundIndex]
  else
    pProblem:= Format('menu item bound to question index %d, outside the catalog (0..%d); sender %s.',
      [pBoundIndex, High(REPORT_QUESTIONS), if pSender = nil then 'nil' else pSender.ClassName]);
end;

function BuildAskCmdLine(const pEngine, pQuestionId, pTarget, pInFile: string; const pTo: string = '';
  pOpen: Boolean = True): string;
begin
  var ToArg: string:= if Trim(pTo) = '' then '' else ' --to ' + QuoteCmdArgAlways(Trim(pTo));
  Result:= Format('%s ask %s --target %s%s --in %s --plain',
    [QuoteCmdArgAlways(pEngine), pQuestionId, QuoteCmdArgAlways(Trim(pTarget)), ToArg, QuoteCmdArgAlways(pInFile)]);
  if pOpen then Result:= Result + ' --open';
end;
function AskReportReason(const pOutput: string): string;
var
  SB     : TStringBuilder;
  Started: Boolean;
begin
  SB:= TStringBuilder.Create;
  try
    Started:= False;
    for var Line: string in SplitLines(pOutput) do
    begin
      var T: string:= TrimLeft(Line);
      if StartsText(ASK_PREFIX, T) then
      begin
        Started:= True;
        if SB.Length > 0 then SB.Append(CRLF);
        SB.Append(Trim(Copy(T, Length(ASK_PREFIX) + 1, MaxInt)));
      end
      else if Started and (Trim(Line) <> '') then
        SB.Append(CRLF).Append(TrimRight(Line));
    end;
    if Started then Result:= SB.ToString else Result:= Trim(pOutput);
  finally
    SB.Free;
  end;
end;

function AskEngineTooOldMessage(pExit: Integer; const pOutput: string): string;
const
  UNKNOWN_ASK = 'unknown command: ask';
  EXIT_SETUP = 2;  { the engine's exit code for an unknown command }
begin
  Result:= '';
  if pExit <> EXIT_SETUP then
    Exit;
  for var Line: string in SplitLines(pOutput) do
    if EndsText(UNKNOWN_ASK, Trim(Line)) then
      Exit('The drag-lint engine is too old for the Reports menu (no "ask" command) -- update the engine.');
end;

function UnindexedFileOf(const pOutput: string): string;
begin
  var M: TMatch:= TRegEx.Match(AskReportReason(pOutput), '^no index covers (.+?) \(resolve-dbs --in');
  Result:= if M.Success then M.Groups[1].Value else '';
end;

function CoveringIndexesOf(const pOutput: string): TArray<string>;
begin
  { the unit's own path holds a ': ' never, a drive letter's colon has no blank after it; a path may hold ', ' }
  var M: TMatch:= TRegEx.Match(AskReportReason(pOutput), '^\d+ indexes cover .+?: (.+) -- pass --project');
  if not M.Success then Exit(nil);
  Result:= TRegEx.Split(M.Groups[1].Value, '(?<=\.sqlite), ', [roIgnoreCase]);
end;

function ActiveIndexAmong(const pIndexes: TArray<string>; const pActiveDb: string): string;
begin
  Result:= '';
  if pActiveDb = '' then Exit;
  for var Db: string in pIndexes do
    if SameFileName(ExpandFileName(Db), ExpandFileName(pActiveDb)) then Exit(Db);
end;

function AskCmdLineOnIndex(const pCmdLine, pDb: string): string;
begin
  Result:= pCmdLine + ' --db ' + QuoteCmdArgAlways(pDb);
end;

function OtherIndexQuestion(const pOutput: string): string;
const
  WANTS_OTHER = 'give --counterpart-db';
  EARLIER     = 'needs the before side';
begin
  Result:= '';
  if not ContainsText(pOutput, WANTS_OTHER) then Exit;
  Result:= if ContainsText(pOutput, EARLIER) then
      'This question compares the project with an earlier state of it: a copy of its index that was kept at that time.'
    else
      'This question compares two programs that talk to each other. It needs the index of the other one, for example the server of this client.';
  Result:= Result + sLineBreak + sLineBreak + 'Choose that index file (.sqlite) now?';
end;

function AskCmdLineWithOtherIndex(const pCmdLine, pDb: string): string;
begin
  Result:= pCmdLine + ' --counterpart-db ' + QuoteCmdArgAlways(pDb);
end;

function AmbiguousTargetsOf(const pOutput: string; out pName: string; out pPlaces: TArray<string>; out pMore: Integer): TArray<string>;
const
  REST_GROUP = 4;
begin
  Result:= nil;
  pName:= '';
  pPlaces:= nil;
  pMore:= 0;
  var M: TMatch:= TRegEx.Match(AskReportReason(pOutput),
    '^(.+?) is ambiguous -- (\d+) symbols share that name: (.+?)(?:; \+(\d+) more)?\. (?:Pass|They) ');
  if not M.Success then Exit;
  pName:= M.Groups[1].Value;
  { the collection ends at the last group that took part in the match }
  if M.Groups.Count > REST_GROUP then pMore:= StrToIntDef(M.Groups[REST_GROUP].Value, 0);
  pPlaces:= TRegEx.Split(M.Groups[3].Value, '; ');
  var OneName: Boolean:= True;
  { 'Unit.Class<T> at File.pas:12': the qualified name of the index has no generic parameters }
  var Tail: TRegEx:= TRegEx.Create('(<.*>)? at .+:\d+$');
  for var Place: string in pPlaces do
  begin
    Result:= Result + [Tail.Replace(Place, '')];
    OneName:= OneName and SameText(Result[0], Result[High(Result)]);
  end;
  if OneName then Result:= nil;
end;

function AskCmdLineOnTarget(const pCmdLine, pName, pPicked: string): string;
begin
  Result:= pCmdLine;
  for var Flag: string in TArray<string>.Create(' --target ', ' --to ') do
    Result:= StringReplace(Result, Flag + QuoteCmdArgAlways(pName) + ' ', Flag + QuoteCmdArgAlways(pPicked) + ' ', [rfIgnoreCase]);
end;

function NoIndexSentence(const pFile: string): string;
begin
  Result:= 'no drag-lint index covers ' + ExtractFileName(pFile) + '.';
end;

function RegisterProjectQuestion(const pWhy, pProject, pManifest: string): string;
begin
  Result:= 'drag-lint: ' + (if pWhy <> '' then pWhy else 'no index section owns this project yet, so there is nothing to rebuild.') + CRLF + CRLF +
    'Project: ' + pProject + CRLF +
    'Manifest: ' + pManifest + CRLF + CRLF +
    'The project is not registered with drag-lint yet. Register it now as its own index section, then build its index?' + CRLF + CRLF +
    'Nothing has been changed yet. If the unit belongs to another project, answer No and make that project the active one first.';
end;

function NotInProjectIndexQuestion(const pFile, pProject: string): string;
begin
  Result:= NoIndexSentence(pFile) + CRLF + CRLF +
    'Project: ' + pProject + CRLF + CRLF +
    'The active project is registered with drag-lint, but its index does not know this unit. Rebuild the index now, in the ' +
    'background? Ask the question again when it finishes.' + CRLF + CRLF +
    'If the unit belongs to another project, answer No and make that project the active one first.';
end;

function ParseReindexCommands(const pOutput: string): TArray<TReindexCommand>;
var
  M  : TMatch;
  Cmd: TReindexCommand;
begin
  Result:= nil;
  for var Line: string in SplitLines(pOutput) do
  begin
    Cmd:= Default(TReindexCommand);
    M:= TRegEx.Match(Line, '\sindex\s+--project\s+''([^'']+)''\s+--db\s+''([^'']+)''\s*$');
    if M.Success then
    begin
      Cmd.Kind:= rikProject;
      Cmd.ProjectFile:= M.Groups[1].Value;
      Cmd.Db:= M.Groups[2].Value;
    end
    else
    begin
      M:= TRegEx.Match(Line, '\sindex\s+--all\s+--only\s+([A-Za-z0-9_.\-]+)\s*$');
      if not M.Success then Continue;
      Cmd.Kind:= rikSection;
      Cmd.Section:= M.Groups[1].Value;
    end;
    Result:= Result + [Cmd];
  end;
end;

end.
