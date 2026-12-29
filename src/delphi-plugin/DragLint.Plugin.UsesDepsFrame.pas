unit DragLint.Plugin.UsesDepsFrame;

{ TUsesDepsFrame -- the "Uses & Deps" dock tab: reviewed, per-item FIXES for the
  two Uses & Dependencies actions that the engine can actually apply.

  WHY THIS TAB EXISTS
  -------------------
  The `drag-lint > Uses && Dependencies` submenu carried fourteen items with
  nothing on screen distinguishing a report from an action. Exactly two of them
  had an apply path in the engine that the IDE deliberately declined to expose:

    uses-fix           (--apply --remove-unused)  -- this unit
    reconcile-project  (--apply)                  -- this project

  It declined for a good reason. Both were all-or-nothing, and a button that
  rewrites a unit's uses clause, or two project files, with changes nobody has
  reviewed one by one is not a button worth shipping. `--only <unit,...>` on
  both verbs is what made a reviewed, partial apply expressible; this tab is
  the review surface for it.

  THE RULE THIS FRAME MUST NOT BREAK: the ENGINE owns the edit. This tab never
  rewrites a uses clause or a .dpr itself -- it collects ticks and passes them
  as --only. That is what keeps uses-fix's per-candidate compiler verification
  in the loop, and what stops the plugin growing a second, divergent rewriter.

  WHY NOT CALL IT "Uses". The dock already has a `Find Usages` tab. "Uses"
  beside "Find Usages" puts two similar words on adjacent tabs for unrelated
  ideas -- who REFERENCES a symbol, versus uses-clause hygiene -- which is the
  "organised by how the answer is computed" confusion this whole change exists
  to remove, reintroduced in the tab strip.

  NOTHING RUNS ON ACTIVATION. Both sections start empty behind their own
  Refresh button. `uses-fix` shadow-compiles once per candidate, so an
  automatic refresh on every tab click would make the dock feel broken; and a
  panel that starts work the user did not ask for is how the IDE acquires a
  reputation for stalling.

  SHAPE: ONE SECTION CLASS, USED TWICE. The first cut put both sections in the
  frame and the linter was right to call it a god class (21 methods, 19 fields,
  RFC 67) with a duplicated 128-token apply tail. The two sections differ in
  exactly three things -- which verb they run, how a row is captioned, and
  which files to reload afterwards -- so they are one class parameterised by
  TUsesVerb, and the frame is only a host.

  THE THIRD SECTION (E18 Task 15): "Circular uses" drives `cycles --fix`, whose
  unit of work is ONE strongly connected component rather than a set of ticked
  names, so it is a small descendant (TCircularUsesSection) with radio-like
  ticks and Dry run / Apply buttons. Its command lines, rows and outcome text
  live in the pure DragLint.Plugin.CycleFix, which a console harness tests.

  Code-built (no .dfm) -- see the CreateNew note on the frame constructor. }

interface

uses
  System.Classes
  , Winapi.Messages
  , System.SysUtils
  , Vcl.Controls
  , Vcl.Forms
  , Vcl.StdCtrls
  , Vcl.ExtCtrls
  , Vcl.CheckLst
  , System.Generics.Collections
  , DragLint.Plugin.CliAsync
  , DragLint.Plugin.CycleFix // dl:unit DragLint.Plugin.CycleFix accepted -- CYCLE_FIX_TIMEOUT_MS is the one plugin cycle-fix time limit; a second copy here is what let it drift (see StructureForm)
  ;

type
  /// <summary>Which engine verb a section drives.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DragLint.Plugin.UsesDepsFrame.pas), DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.Create (DragLint.Plugin.UsesDepsFrame.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TUsesVerb = (uvUnitCleanup, uvProjectMembers, uvCircularUses);

  /// <summary>How a section reports a user-visible message to its host.</summary>
  /// <param name="AText"><!-- drag-lint:auto type -->const string</param>
  /// <remarks>
  /// A METHOD POINTER, not TProc&lt;string&gt;: Delphi will not
  /// implicitly convert a method to an anonymous-method reference, and the
  /// closure that would be needed captures Self for the life of a child
  /// control. A plain `of object` pointer has neither problem.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DragLint.Plugin.UsesDepsFrame.pas), DragLint.Plugin.UsesDepsFrame.TCircularUsesSection.Create (DragLint.Plugin.UsesDepsFrame.pas), DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.Create (DragLint.Plugin.UsesDepsFrame.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TUsesReportProc = procedure (const AText: string) of object;

  /// <summary>One reviewable row. Mirrors an `items[]` entry of the uses-fix/1
  /// document, or one MISSING entry of the reconcile-project document.</summary>
  /// <remarks>
  /// A RECORD, not a class: a pure data carrier held in a list
  /// parallel to the TCheckListBox, so a row's identity never depends on
  /// parsing its rendered caption back out.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DragLint.Plugin.UsesDepsFrame.pas) ?, DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.FillFromDryRun (DragLint.Plugin.UsesDepsFrame.pas), DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.Render (DragLint.Plugin.UsesDepsFrame.pas) ?</para>
  /// <para>Used in units: DragLint.Plugin.UsesDepsFrame</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TUsesDepsRow = record
    /// <summary>What --only is given for this row.</summary>
    UnitName  : string ;
    /// <summary>uses-fix: 'move' or 'remove'. reconcile-project: 'missing'.</summary>
    Kind      : string ;
    /// <summary>Source line of the uses entry; 0 when the verb reports none.</summary>
    Line      : Integer;
    /// <summary>Why a 'skipped' row was skipped; empty otherwise.</summary>
    Reason    : string ;
    /// <summary>reconcile-project only -- what the .dpr entry will say.</summary>
    RelPath   : string ;
    /// <summary>False for 'skipped': the row is shown, disabled, never ticked.</summary>
    Actionable: Boolean;
  end;

  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DragLint.Plugin.UsesDepsFrame.pas) ?, DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.Create (DragLint.Plugin.UsesDepsFrame.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TUsesDepsRows = TList<TUsesDepsRow>;

  /// <summary>One reviewable section: a checklist of candidates for ONE engine
  /// verb, with Refresh / Tick all / Apply selected.</summary>
  /// <remarks>
  /// Not thread-safe; VCL, main thread only. Reports progress through
  /// the callback given at construction rather than owning a status label, so
  /// two sections can share one status line without either knowing about the
  /// other.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DragLint.Plugin.UsesDepsFrame.pas) ?, DragLint.Plugin.UsesDepsFrame.TUsesDepsFrame.BuildControls (DragLint.Plugin.UsesDepsFrame.pas)</para>
  /// <para>Used in units: DragLint.Plugin.UsesDepsFrame</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TUsesDepsSection = class(TGroupBox)
    private
      FTitle     : string       ; { the whole caption; Caption is what fits }
      FVerb      : TUsesVerb    ;
      FBtnRefresh: TButton      ;
      FRows      : TUsesDepsRows;
      FReport    : TUsesReportProc;
      FApplying  : Boolean      ;
      FAfterRefresh: TProc      ;
      procedure FitTitle;
      procedure CMFontChanged(var pMsg: TMessage); message CM_FONTCHANGED;
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.Create (DragLint.Plugin.UsesDepsFrame.pas)</para>
      /// <para>Calls: ButtonWidth, DragLint.Plugin.UsesDepsFrame.BarHeight, DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.BuildControls.MakeButton, FitHeight, ScaleValue</para>
      /// <para>Reads: FBar, FList   Writes: FBar, FBtnRefresh, FBtnTickAll, FBtnApply, FList</para>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.BarHeight"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.BuildControls.MakeButton"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.ApplyArgs"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.CMFontChanged"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.Create"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure BuildControls;
      /// <summary><!-- drag-lint:auto sum -->The ticked rows as a --only value. Only
      /// ACTIONABLE rows can contribute: a disabled row cannot be ticked through the UI,
      /// but this is the gate the apply actually passes through, so it is enforced here
      /// too rather than trusted.</summary>
      /// <returns><!-- drag-lint:auto -->string -- Observed: string.Join(',', Names).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.HandleApply (DragLint.Plugin.UsesDepsFrame.pas)</para>
      /// <para>Reads: FList, FRows</para>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.ApplyArgs"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.BuildControls"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.CMFontChanged"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.Create"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.Destroy"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function  TickedNames: string;
      /// <summary><!-- drag-lint:auto sum -->The dry-run query. --remove-unused IS PASSED
      /// ON THE DRY RUN TOO: without it the engine never emits a single `remove`
      /// candidate, so the unused half of the unit section would be permanently empty and
      /// read as a clean unit. It writes nothing without --apply; only the verification
      /// compiles.</summary>
      /// <param name="APas"><!-- drag-lint:auto type -->const string</param>
      /// <param name="AProj"><!-- drag-lint:auto type -->const string</param>
      /// <param name="ADb"><!-- drag-lint:auto type -->const string</param>
      /// <returns><!-- drag-lint:auto -->string -- Observed: Format('reconcile-project
      /// "%s" --json', [AProj]).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.StartRefresh (DragLint.Plugin.UsesDepsFrame.pas)</para>
      /// <para>Calls: Format</para>
      /// <para>Reads: FVerb</para>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.ApplyArgs"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.BuildControls"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.CMFontChanged"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.Create"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.Destroy"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function  DryRunArgs (const APas, AProj, ADb: string): string;
      /// <summary><!-- drag-lint:auto sum -->--only carries the review. The engine still
      /// decides what is safe -- uses-fix re-verifies every selected candidate by
      /// compiling it -- so a tick is a request, never an instruction to skip
      /// verification.</summary>
      /// <param name="APas"><!-- drag-lint:auto type -->const string</param>
      /// <param name="AProj"><!-- drag-lint:auto type -->const string</param>
      /// <param name="ADb"><!-- drag-lint:auto type -->const string</param>
      /// <param name="AOnly"><!-- drag-lint:auto type -->const string</param>
      /// <returns><!-- drag-lint:auto -->string -- Observed: Format('reconcile-project
      /// "%s" --only %s --apply --json', [AProj, AOnly]).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.HandleApply (DragLint.Plugin.UsesDepsFrame.pas)</para>
      /// <para>Calls: Format</para>
      /// <para>Reads: FVerb</para>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.BuildControls"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.CMFontChanged"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.Create"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.Destroy"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.DryRunArgs"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function  ApplyArgs  (const APas, AProj, ADb, AOnly: string): string;
      /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.BuildControls (DragLint.Plugin.UsesDepsFrame.pas)</para>
      /// <para>Calls: DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.Refresh</para>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.Refresh"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.ApplyArgs"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.BuildControls"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.CMFontChanged"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.Create"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure HandleRefresh(Sender: TObject);
      /// <summary><!-- drag-lint:auto sum -->Ticks every ACTIONABLE row and leaves the
      /// rest alone. It is a selection helper, not a second apply mode -- "Apply
      /// selected" stays the only thing that writes, so a mis-click here costs a click to
      /// undo and nothing else.</summary>
      /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.BuildControls (DragLint.Plugin.UsesDepsFrame.pas)</para>
      /// <para>Reads: FList, FRows</para>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.ApplyArgs"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.BuildControls"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.CMFontChanged"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.Create"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.Destroy"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure HandleTickAll(Sender: TObject);
      /// <param name="AExitCode"><!-- drag-lint:auto type -->Integer</param>
      /// <param name="AOutput"><!-- drag-lint:auto type -->const string</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.StartRefresh (DragLint.Plugin.UsesDepsFrame.pas)</para>
      /// <para>Calls: DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.FillFromDryRun, DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.FinishRefresh, DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.Report</para>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.FillFromDryRun"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.FinishRefresh"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.Report"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.ApplyArgs"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.BuildControls"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure ShowDryRun(AExitCode: Integer; const AOutput: string);
      /// <param name="AOutput"><!-- drag-lint:auto type -->const string</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.ShowDryRun (DragLint.Plugin.UsesDepsFrame.pas)</para>
      /// <para>Calls: Default, DragLint.Plugin.UsesDepsFrame.ParseDoc, DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.Render, DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.Report, Format, SameText</para>
      /// <para>Reads: FVerb, FRows</para>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.ParseDoc"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.Render"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.Report"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.ApplyArgs"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.BuildControls"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure FillFromDryRun(const AOutput: string);
      /// <param name="AValue"><!-- drag-lint:auto type -->Boolean</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.FinishApply (DragLint.Plugin.UsesDepsFrame.pas), DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.HandleApply (DragLint.Plugin.UsesDepsFrame.pas)</para>
      /// <para>Reads: FBtnApply, FBtnRefresh, FBtnTickAll   Writes: FApplying</para>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.ApplyArgs"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.BuildControls"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.CMFontChanged"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.Create"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.Destroy"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure SetApplying(AValue: Boolean);
      /// <param name="AExitCode"><!-- drag-lint:auto type -->Integer</param>
      /// <param name="AOutput"><!-- drag-lint:auto type -->const string</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.HandleApply (DragLint.Plugin.UsesDepsFrame.pas)</para>
      /// <para>Calls: DragLint.Plugin.UsesDepsFrame.DescribeOutcome, DragLint.Plugin.UsesDepsFrame.ReadOutcome, DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.Refresh, DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.Report, DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.SetApplying</para>
      /// <para>Reads: FVerb</para>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.DescribeOutcome"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.ReadOutcome"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.Refresh"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.Report"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.SetApplying"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure FinishApply(AExitCode: Integer; const AOutput: string);
    protected
      { The list query in flight; an apply or a newer refresh supersedes it. }
      FRun       : TCliRunSlot  ;
      FList      : TCheckListBox;
      FBar       : TPanel       ;
      { The middle button: "Tick all" here, "Dry run" in TCircularUsesSection. }
      FBtnTickAll: TButton      ;
      FBtnApply  : TButton      ;
      /// <summary>Forwards AText to the host's status line (dropped when the
      /// constructor was given nil).</summary>
      /// <param name="AText">The message, shown verbatim.</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.UsesDepsFrame.TCircularUsesSection.FinishFix (DragLint.Plugin.UsesDepsFrame.pas), DragLint.Plugin.UsesDepsFrame.TCircularUsesSection.RunFix (DragLint.Plugin.UsesDepsFrame.pas), DragLint.Plugin.UsesDepsFrame.TCircularUsesSection.ShowCycles (DragLint.Plugin.UsesDepsFrame.pas), DragLint.Plugin.UsesDepsFrame.TCircularUsesSection.StartRefresh (DragLint.Plugin.UsesDepsFrame.pas), DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.FillFromDryRun (DragLint.Plugin.UsesDepsFrame.pas) (+4 more)</para>
      /// <para>Calls: FReport</para>
      /// <para>Reads: FReport</para>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.ApplyArgs"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.BuildControls"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.CMFontChanged"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.Create"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.Destroy"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure Report(const AText: string);
      /// <summary>Repaints the checklist from the section's rows.</summary>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.FillFromDryRun (DragLint.Plugin.UsesDepsFrame.pas), DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.StartRefresh (DragLint.Plugin.UsesDepsFrame.pas)</para>
      /// <para>Calls: Format</para>
      /// <para>Overridden by: DragLint.Plugin.UsesDepsFrame.TCircularUsesSection.Render</para>
      /// <para>virtual</para>
      /// <para>Reads: FList, FRows, FVerb</para>
      /// <para>Directives: virtual</para>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.ApplyArgs"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.BuildControls"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.CMFontChanged"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.Create"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.Destroy"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure Render; virtual;
      /// <summary>The Apply button: runs the verb's --apply for the ticked rows.</summary>
      /// <param name="Sender">The button; unused.</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.BuildControls (DragLint.Plugin.UsesDepsFrame.pas)</para>
      /// <para>Calls: DragLint.Plugin.CliAsync.RunCliAsync, DragLint.Plugin.CliAsync.TCliRunSlot.Cancel, DragLint.Plugin.ModuleReload.OpenFileStamps, DragLint.Plugin.ModuleReload.ReloadAfterRun, DragLint.Plugin.UsesDepsFrame.EngineCmdLine, DragLint.Plugin.UsesDepsFrame.ReadOutcome, DragLint.Plugin.UsesDepsFrame.ResolveScope, DragLint.Plugin.UsesDepsFrame.SaveAllModules, DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.ApplyArgs, DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.FinishApply, DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.Report, DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.SetApplying, DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.TickedNames</para>
      /// <para>Overridden by: DragLint.Plugin.UsesDepsFrame.TCircularUsesSection.HandleApply</para>
      /// <para>virtual</para>
      /// <para>Reads: FApplying, FRun</para>
      /// <para>Directives: virtual</para>
      /// <seealso cref="DragLint.Plugin.CliAsync.RunCliAsync"/>
      /// <seealso cref="DragLint.Plugin.CliAsync.TCliRunSlot.Cancel"/>
      /// <seealso cref="DragLint.Plugin.ModuleReload.OpenFileStamps"/>
      /// <seealso cref="DragLint.Plugin.ModuleReload.ReloadAfterRun"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.EngineCmdLine"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure HandleApply(Sender: TObject); virtual;
      /// <summary>Starts this section's query off the main thread.</summary>
      /// <returns>True when a run started and its answer will call
      /// FinishRefresh; False when there is nothing to wait for.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.Refresh (DragLint.Plugin.UsesDepsFrame.pas)</para>
      /// <para>Calls: DragLint.Plugin.CliAsync.TCliRunSlot.Cancel, DragLint.Plugin.CliAsync.TCliRunSlot.Start, DragLint.Plugin.UsesDepsFrame.EngineCmdLine, DragLint.Plugin.UsesDepsFrame.ResolveScope, DragLint.Plugin.UsesDepsFrame.SaveAllModules, DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.DryRunArgs, DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.Render, DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.Report</para>
      /// <para>Returns: False; True</para>
      /// <para>Overridden by: DragLint.Plugin.UsesDepsFrame.TCircularUsesSection.StartRefresh</para>
      /// <para>virtual</para>
      /// <para>Reads: FApplying, FRun, FRows, FVerb</para>
      /// <para>Directives: virtual</para>
      /// <seealso cref="DragLint.Plugin.CliAsync.TCliRunSlot.Cancel"/>
      /// <seealso cref="DragLint.Plugin.CliAsync.TCliRunSlot.Start"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.EngineCmdLine"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.ResolveScope"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.SaveAllModules"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function StartRefresh: Boolean; virtual;
      /// <summary>Hands over to the next section of a "Refresh all", if any.</summary>
      /// <remarks>
      /// Every run StartRefresh started must end here.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.UsesDepsFrame.TCircularUsesSection.ShowCycles (DragLint.Plugin.UsesDepsFrame.pas), DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.Refresh (DragLint.Plugin.UsesDepsFrame.pas), DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.ShowDryRun (DragLint.Plugin.UsesDepsFrame.pas)</para>
      /// <para>Calls: Next</para>
      /// <para>Reads: FAfterRefresh   Writes: FAfterRefresh</para>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.ApplyArgs"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.BuildControls"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.CMFontChanged"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.Create"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.Destroy"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure FinishRefresh;
      /// <summary>Shortens the caption to the new width.</summary>
      procedure Resize; override;
    public
      /// <summary>Builds the section into AParent for AVerb.</summary>
      /// <param name="AOwner">Component owner; frees the section and its controls.</param>
      /// <param name="AParent">Control the section is parented into -- the frame.</param>
      /// <param name="AVerb">Which engine verb this section drives.</param>
      /// <param name="ACaption">Group-box caption; names the scope to the user.</param>
      /// <param name="AOnReport">Receives every user-visible message this section
      /// produces. May be nil, in which case messages are dropped.</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.UsesDepsFrame.TCircularUsesSection.Create (DragLint.Plugin.UsesDepsFrame.pas), DragLint.Plugin.UsesDepsFrame.TUsesDepsFrame.BuildControls (DragLint.Plugin.UsesDepsFrame.pas)</para>
      /// <para>Calls: DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.BuildControls, DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.FitTitle, ScaleValue</para>
      /// <para>Overridden by: DragLint.Plugin.UsesDepsFrame.TCircularUsesSection.Create</para>
      /// <para>constructor</para>
      /// <para>Writes: FRun, FVerb, FReport, FRows, FTitle</para>
      /// <para>UI thread only -- touches AParent</para>
      /// <para>Directives: reintroduce</para>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.BuildControls"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.FitTitle"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.ApplyArgs"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.CMFontChanged"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.Destroy"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      constructor Create(AOwner: TComponent; AParent: TWinControl; AVerb: TUsesVerb;
                         const ACaption: string; AOnReport: TUsesReportProc); reintroduce;
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.UsesDepsFrame.TCircularUsesSection.Destroy (DragLint.Plugin.UsesDepsFrame.pas)</para>
      /// <para>Overridden by: DragLint.Plugin.UsesDepsFrame.TCircularUsesSection.Destroy</para>
      /// <para>Reads: FRun, FRows</para>
      /// <para>Directives: override</para>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.ApplyArgs"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.BuildControls"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.CMFontChanged"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.Create"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.DryRunArgs"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      destructor Destroy; override;
      /// <summary>Re-queries this section and repaints it when the answer arrives.
      /// Never called on tab activation -- only from a button or the frame's
      /// "Refresh both".</summary>
      /// <remarks>
      /// Returns at once (IDE-MAINTHREAD-CLI): the engine runs off the main
      /// thread and a newer Refresh supersedes it. Refused while an apply runs.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.UsesDepsFrame.TCircularUsesSection.FinishFix (DragLint.Plugin.UsesDepsFrame.pas), DragLint.Plugin.UsesDepsFrame.TUsesDepsFrame.RefreshAll (DragLint.Plugin.UsesDepsFrame.pas), DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.FinishApply (DragLint.Plugin.UsesDepsFrame.pas), DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.HandleRefresh (DragLint.Plugin.UsesDepsFrame.pas), DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.RefreshThen (DragLint.Plugin.UsesDepsFrame.pas) (+1 more)</para>
      /// <para>Calls: DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.FinishRefresh, DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.StartRefresh</para>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.FinishRefresh"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.StartRefresh"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.ApplyArgs"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.BuildControls"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.CMFontChanged"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure Refresh;
      /// <summary>Refresh, then ANext once this section is done, however it ended, so
      /// a "Refresh all" runs the engines one after the other as it always has.</summary>
      /// <param name="ANext">Runs on the main thread; never once the section is freed.</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.UsesDepsFrame.TUsesDepsFrame.RefreshAll (DragLint.Plugin.UsesDepsFrame.pas)</para>
      /// <para>Calls: DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.Refresh</para>
      /// <para>Writes: FAfterRefresh</para>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.Refresh"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.ApplyArgs"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.BuildControls"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.CMFontChanged"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.Create"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure RefreshThen(const ANext: TProc);
  end;

  /// <summary>The "Circular uses" section: one row per strongly connected
  /// component (SCC) of the project's uses graph, read from
  /// `cycles --format json --causes`, with Dry run and Apply for the ONE
  /// ticked SCC (`cycles --fix --cycle n`).</summary>
  /// <remarks>
  /// Ticks are radio-like: ticking a row unticks every other, because
  /// --cycle takes one SCC and fixing one changes the graph the others were
  /// computed on. The engine owns the edit (atomic, compiler-verified, rolled
  /// back on failure); this section only passes --cycle and, on Apply, --apply.
  /// After an apply every `written[]` path is reloaded. Dry run and Apply run
  /// as a Busy job on the plugin's JobQueue (off the main thread, no time limit;
  /// Cancel stands the engine down); both buttons are disabled while it is in flight and
  /// a second start is refused. Not thread-safe; VCL, main thread only.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DragLint.Plugin.UsesDepsFrame.pas) ?, DragLint.Plugin.UsesDepsFrame.IsLiveCycleSection (DragLint.Plugin.UsesDepsFrame.pas) ?, DragLint.Plugin.UsesDepsFrame.TUsesDepsFrame.BuildControls (DragLint.Plugin.UsesDepsFrame.pas)</para>
  /// <para>Used in units: DragLint.Plugin.UsesDepsFrame</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TCircularUsesSection = class(TUsesDepsSection)
    private
      FCycles : TArray<TCycleRow>;
      FRunning: Boolean;
      /// <summary><!-- drag-lint:auto sum -->The ticked SCC's 1-based --cycle number; 0
      /// when none is ticked.</summary>
      /// <returns><!-- drag-lint:auto -->Integer -- Observed: 0.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.UsesDepsFrame.TCircularUsesSection.RunFix (DragLint.Plugin.UsesDepsFrame.pas)</para>
      /// <para>Reads: FCycles, FList</para>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TCircularUsesSection.Create"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TCircularUsesSection.Destroy"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TCircularUsesSection.FinishFix"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TCircularUsesSection.HandleApply"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TCircularUsesSection.HandleClickCheck"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function  TickedCycle: Integer;
      /// <summary><!-- drag-lint:auto sum -->Both fix buttons follow the in-flight state;
      /// Refresh stays enabled, it is also how a section recovers from a job the queue
      /// dropped (see Refresh).</summary>
      /// <param name="AValue"><!-- drag-lint:auto type -->Boolean</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.UsesDepsFrame.TCircularUsesSection.FinishFix (DragLint.Plugin.UsesDepsFrame.pas), DragLint.Plugin.UsesDepsFrame.TCircularUsesSection.RunFix (DragLint.Plugin.UsesDepsFrame.pas), DragLint.Plugin.UsesDepsFrame.TCircularUsesSection.StartRefresh (DragLint.Plugin.UsesDepsFrame.pas)</para>
      /// <para>Reads: FBtnTickAll, FBtnApply   Writes: FRunning</para>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TCircularUsesSection.Create"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TCircularUsesSection.Destroy"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TCircularUsesSection.FinishFix"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TCircularUsesSection.HandleApply"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TCircularUsesSection.HandleClickCheck"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure SetRunning(AValue: Boolean);
      /// <param name="AApply"><!-- drag-lint:auto type -->Boolean</param>
      /// <remarks>
      /// <!-- drag-lint:auto -->OFF THE MAIN THREAD, through the plugin's JobQueue -- the same
      /// Busy-job shape as StructureForm.EnqueueFixJob: a fix that builds the project two or three
      /// times would otherwise freeze the IDE for minutes. Busy gives the wait cursor and makes
      /// JobQueueBusy refuse a second fix anywhere in the plugin. No time limit
      /// (CYCLE_FIX_TIMEOUT_MS = 0, owner ruling 2026-10-26); the status strip's Cancel asks the
      /// engine to stand down and roll back, and kills only after CYCLE_FIX_CANCEL_GRACE_MS, so a
      /// kill never lands in the middle of an --apply the engine could still undo.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.UsesDepsFrame.TCircularUsesSection.HandleApply (DragLint.Plugin.UsesDepsFrame.pas), DragLint.Plugin.UsesDepsFrame.TCircularUsesSection.HandleDryRun (DragLint.Plugin.UsesDepsFrame.pas)</para>
      /// <para>Calls: DragLint.Plugin.CliAsync.TCliRunSlot.Cancel, DragLint.Plugin.CycleFix.CycleFixApplyArgs, DragLint.Plugin.CycleFix.CycleFixApplyConfirmText, DragLint.Plugin.CycleFix.CycleFixDryRunArgs, DragLint.Plugin.CycleFix.ParseCycleFixOutcome, DragLint.Plugin.DbResolver.GetActivePlatformForLibrary, DragLint.Plugin.ExeResolver.EngineExeOrEmpty, DragLint.Plugin.JobQueue.JobQueue, DragLint.Plugin.JobQueue.JobQueueBusy, DragLint.Plugin.JobQueue.TDragLintJob.Create (+14 more)</para>
      /// <para>Complexity: 17 (cyclomatic, outer body), 75 lines (full implementation)</para>
      /// <para>Reads: FRunning, FCycles, FRun</para>
      /// <seealso cref="DragLint.Plugin.CliAsync.TCliRunSlot.Cancel"/>
      /// <seealso cref="DragLint.Plugin.CycleFix.CycleFixApplyArgs"/>
      /// <seealso cref="DragLint.Plugin.CycleFix.CycleFixApplyConfirmText"/>
      /// <seealso cref="DragLint.Plugin.CycleFix.CycleFixDryRunArgs"/>
      /// <seealso cref="DragLint.Plugin.CycleFix.ParseCycleFixOutcome"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure RunFix(AApply: Boolean);
      /// <param name="AExitCode"><!-- drag-lint:auto type -->Integer</param>
      /// <param name="AOutput"><!-- drag-lint:auto type -->const string</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.UsesDepsFrame.TCircularUsesSection.StartRefresh (DragLint.Plugin.UsesDepsFrame.pas)</para>
      /// <para>Calls: DragLint.Plugin.CycleFix.ParseCycleRows, DragLint.Plugin.UsesDepsFrame.TCircularUsesSection.Render, DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.FinishRefresh, DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.Report, Format</para>
      /// <para>Reads: FCycles   Writes: FCycles</para>
      /// <seealso cref="DragLint.Plugin.CycleFix.ParseCycleRows"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TCircularUsesSection.Render"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.FinishRefresh"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.Report"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TCircularUsesSection.Create"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure ShowCycles(AExitCode: Integer; const AOutput: string);
      /// <param name="AApply"><!-- drag-lint:auto type -->Boolean</param>
      /// <param name="AExit"><!-- drag-lint:auto type -->Integer</param>
      /// <param name="AOutput"><!-- drag-lint:auto type -->const string</param>
      /// <remarks>
      /// <!-- drag-lint:auto -->Main thread (the job's OnDone). Re-enables the buttons first,
      /// whatever the outcome -- completion, failure or timeout.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.UsesDepsFrame.TCircularUsesSection.RunFix (DragLint.Plugin.UsesDepsFrame.pas)</para>
      /// <para>Calls: DragLint.Plugin.CycleFix.DescribeCycleFixOutcome, DragLint.Plugin.CycleFix.ParseCycleFixOutcome, DragLint.Plugin.UsesDepsFrame.TCircularUsesSection.SetRunning, DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.Refresh, DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.Report, Format</para>
      /// <seealso cref="DragLint.Plugin.CycleFix.DescribeCycleFixOutcome"/>
      /// <seealso cref="DragLint.Plugin.CycleFix.ParseCycleFixOutcome"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TCircularUsesSection.SetRunning"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.Refresh"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.Report"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure FinishFix(AApply: Boolean; AExit: Integer; const AOutput: string);
      /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.UsesDepsFrame.TCircularUsesSection.Create (DragLint.Plugin.UsesDepsFrame.pas)</para>
      /// <para>Calls: DragLint.Plugin.UsesDepsFrame.TCircularUsesSection.RunFix</para>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TCircularUsesSection.RunFix"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TCircularUsesSection.Create"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TCircularUsesSection.Destroy"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TCircularUsesSection.FinishFix"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TCircularUsesSection.HandleApply"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure HandleDryRun    (Sender: TObject);
      /// <summary><!-- drag-lint:auto sum -->Radio-like: --cycle takes ONE SCC.</summary>
      /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.UsesDepsFrame.TCircularUsesSection.Create (DragLint.Plugin.UsesDepsFrame.pas)</para>
      /// <para>Reads: FList</para>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TCircularUsesSection.Create"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TCircularUsesSection.Destroy"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TCircularUsesSection.FinishFix"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TCircularUsesSection.HandleApply"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TCircularUsesSection.HandleDryRun"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure HandleClickCheck(Sender: TObject);
    protected
      /// <summary>One row per SCC: units, fix state, fix.reason.</summary>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.UsesDepsFrame.TCircularUsesSection.ShowCycles (DragLint.Plugin.UsesDepsFrame.pas), DragLint.Plugin.UsesDepsFrame.TCircularUsesSection.StartRefresh (DragLint.Plugin.UsesDepsFrame.pas)</para>
      /// <para>Calls: DragLint.Plugin.CycleFix.CycleRowCaption</para>
      /// <para>Overrides: DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.Render</para>
      /// <para>Reads: FCycles, FList</para>
      /// <para>Directives: override</para>
      /// <seealso cref="DragLint.Plugin.CycleFix.CycleRowCaption"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TCircularUsesSection.Create"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TCircularUsesSection.Destroy"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TCircularUsesSection.FinishFix"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TCircularUsesSection.HandleApply"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure Render; override;
      /// <summary>Runs `cycles --fix --cycle n --apply` for the ticked SCC, after a
      /// Yes/No confirmation (CycleFixApplyConfirmText; default No).</summary>
      /// <param name="Sender">The button; unused.</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: DragLint.Plugin.UsesDepsFrame.TCircularUsesSection.RunFix</para>
      /// <para>Overrides: DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.HandleApply</para>
      /// <para>Directives: override</para>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TCircularUsesSection.RunFix"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TCircularUsesSection.Create"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TCircularUsesSection.Destroy"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TCircularUsesSection.FinishFix"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TCircularUsesSection.HandleClickCheck"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure HandleApply(Sender: TObject); override;
      /// <summary>Starts the SCC list query off the main thread. Writes nothing;
      /// never called on tab activation.</summary>
      /// <returns>True when a run started; False when a fix is running or the scope
      /// has no project.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: DragLint.Plugin.CliAsync.TCliRunSlot.Cancel, DragLint.Plugin.CliAsync.TCliRunSlot.Start, DragLint.Plugin.CycleFix.CycleListArgs, DragLint.Plugin.DbResolver.GetActivePlatformForLibrary, DragLint.Plugin.JobQueue.JobQueueBusy, DragLint.Plugin.UsesDepsFrame.EngineCmdLine, DragLint.Plugin.UsesDepsFrame.ResolveScope, DragLint.Plugin.UsesDepsFrame.SaveAllModules, DragLint.Plugin.UsesDepsFrame.TCircularUsesSection.Render, DragLint.Plugin.UsesDepsFrame.TCircularUsesSection.SetRunning, DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.Report</para>
      /// <para>Returns: False; True</para>
      /// <para>Overrides: DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.StartRefresh</para>
      /// <para>Reads: FRunning, FCycles, FRun</para>
      /// <para>Directives: override</para>
      /// <seealso cref="DragLint.Plugin.CliAsync.TCliRunSlot.Cancel"/>
      /// <seealso cref="DragLint.Plugin.CliAsync.TCliRunSlot.Start"/>
      /// <seealso cref="DragLint.Plugin.CycleFix.CycleListArgs"/>
      /// <seealso cref="DragLint.Plugin.DbResolver.GetActivePlatformForLibrary"/>
      /// <seealso cref="DragLint.Plugin.JobQueue.JobQueueBusy"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function StartRefresh: Boolean; override;
    public
      /// <summary>Builds the section and re-captions its strip to
      /// Refresh / Dry run / Apply, with radio-like ticks.</summary>
      /// <param name="AOwner">Component owner; frees the section and its controls.</param>
      /// <param name="AParent">Control the section is parented into -- the frame.</param>
      /// <param name="ACaption">Group-box caption; names the scope to the user.</param>
      /// <param name="AOnReport">Receives every user-visible message; may be nil.</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.UsesDepsFrame.TUsesDepsFrame.BuildControls (DragLint.Plugin.UsesDepsFrame.pas)</para>
      /// <para>Calls: DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.Create</para>
      /// <para>Overrides: DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.Create</para>
      /// <para>constructor</para>
      /// <para>Reads: FBtnTickAll, FBtnApply, FList</para>
      /// <para>UI thread only -- touches AParent</para>
      /// <para>Directives: reintroduce</para>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.Create"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TCircularUsesSection.Destroy"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TCircularUsesSection.FinishFix"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TCircularUsesSection.HandleApply"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TCircularUsesSection.HandleClickCheck"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      constructor Create(AOwner: TComponent; AParent: TWinControl; const ACaption: string;
                         AOnReport: TUsesReportProc); reintroduce;
      /// <summary>Unregisters the section, so a cycles --fix job that finishes
      /// after the dock is gone does not call into a freed object.</summary>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.Destroy</para>
      /// <para>Overrides: DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.Destroy</para>
      /// <para>Directives: override</para>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.Destroy"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TCircularUsesSection.Create"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TCircularUsesSection.FinishFix"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TCircularUsesSection.HandleApply"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TCircularUsesSection.HandleClickCheck"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      destructor Destroy; override;
  end;

  /// <summary>The Uses &amp; Deps dock tab: a scope strip, three sections and one
  /// shared status line.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DragLint.Plugin.UsesDepsFrame.CreateEmbeddedUsesDeps (DragLint.Plugin.UsesDepsFrame.pas), DragLint.Plugin.UsesDepsFrame.TUsesDepsFrame.CreatePanel (DragLint.Plugin.UsesDepsFrame.pas)</para>
  /// <para>Used in units: DragLint.Plugin.UsesDepsFrame</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TUsesDepsFrame = class(TForm)
    private
      FLblScope     : TLabel         ;
      FUnitSec      : TUsesDepsSection;
      FProjSec      : TUsesDepsSection;
      FCycleSec     : TCircularUsesSection;
      FStatus       : TLabel         ;
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.UsesDepsFrame.TUsesDepsFrame.CreatePanel (DragLint.Plugin.UsesDepsFrame.pas)</para>
      /// <para>Calls: DragLint.Plugin.UsesDepsFrame.BarHeight, DragLint.Plugin.UsesDepsFrame.ButtonWidth, DragLint.Plugin.UsesDepsFrame.TCircularUsesSection.Create, DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.Create, DragLint.Plugin.WindowFit.LineHeight, Max, ScaleValue</para>
      /// <para>Reads: FLblScope, FStatus, FUnitSec, FProjSec, FCycleSec   Writes: FLblScope, FStatus, FUnitSec, FProjSec, FCycleSec</para>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.BarHeight"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.ButtonWidth"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TCircularUsesSection.Create"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.Create"/>
      /// <seealso cref="DragLint.Plugin.WindowFit.LineHeight"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure BuildControls;
      /// <param name="AText"><!-- drag-lint:auto type -->const string</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.UsesDepsFrame.TUsesDepsFrame.BuildControls (DragLint.Plugin.UsesDepsFrame.pas), DragLint.Plugin.UsesDepsFrame.TUsesDepsFrame.RefreshAll (DragLint.Plugin.UsesDepsFrame.pas)</para>
      /// <para>Reads: FStatus</para>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsFrame.BuildControls"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsFrame.CreatePanel"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsFrame.HandleRefreshAll"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsFrame.RefreshAll"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure SetStatus(const AText: string);
      /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.UsesDepsFrame.TUsesDepsFrame.BuildControls (DragLint.Plugin.UsesDepsFrame.pas)</para>
      /// <para>Calls: DragLint.Plugin.UsesDepsFrame.TUsesDepsFrame.RefreshAll</para>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsFrame.RefreshAll"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsFrame.BuildControls"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsFrame.CreatePanel"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsFrame.SetStatus"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure HandleRefreshAll(Sender: TObject);
    public
      /// <param name="AOwner"><!-- drag-lint:auto type -->TComponent</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.UsesDepsFrame.CreateEmbeddedUsesDeps (DragLint.Plugin.UsesDepsFrame.pas)</para>
      /// <para>Calls: CreateScaledNew, DragLint.Plugin.ThemeHook.ThemeForm, DragLint.Plugin.UsesDepsFrame.TUsesDepsFrame.BuildControls, DragLint.Plugin.WindowFit.SetFormFont</para>
      /// <para>constructor</para>
      /// <para>UI thread only -- touches pHost</para>
      /// <seealso cref="DragLint.Plugin.ThemeHook.ThemeForm"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsFrame.BuildControls"/>
      /// <seealso cref="DragLint.Plugin.WindowFit.SetFormFont"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsFrame.HandleRefreshAll"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsFrame.RefreshAll"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      /// <summary>Builds the panel, themed, without showing it.</summary>
      /// <param name="AOwner">The owner; may be nil.</param>
      /// <param name="pHost">The control it will be embedded in; nil for a window of its own.</param>
      /// <param name="pPPI">Pixels per inch to lay out for; 0 = the screen's.</param>
      constructor CreatePanel(AOwner: TComponent; pHost: TWinControl = nil; pPPI: Integer = 0);
      /// <summary>Re-queries EVERY section. Public so the dock can offer one
      /// "refresh everything" entry point; never called automatically.</summary>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.UsesDepsFrame.TUsesDepsFrame.HandleRefreshAll (DragLint.Plugin.UsesDepsFrame.pas)</para>
      /// <para>Calls: DragLint.Plugin.UsesDepsFrame.ResolveScope, DragLint.Plugin.UsesDepsFrame.SaveAllModules, DragLint.Plugin.UsesDepsFrame.TUsesDepsFrame.SetStatus, DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.Refresh, DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.RefreshThen, ExtractFileName, Format</para>
      /// <para>Reads: FLblScope, FCycleSec, FProjSec, FUnitSec</para>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.ResolveScope"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.SaveAllModules"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsFrame.SetStatus"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.Refresh"/>
      /// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsSection.RefreshThen"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure RefreshAll;
  end;

/// <summary>Creates a TUsesDepsFrame owned by AOwner and parented into AParent
/// (a dock tab sheet). Mirrors the CreateEmbeddedXxx pattern used by the other
/// dock tabs.</summary>
/// <param name="AOwner">Component owner; frees the frame with the dock.</param>
/// <param name="AParent">The tab sheet the frame fills (alClient).</param>
/// <remarks>
/// Runs no query -- see the unit header. Never raises: a tab that
/// throws during dock construction takes the whole panel with it.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.DockForm.TDragLintDockFrame.HandleInitTimer (DragLint.Plugin.DockForm.pas)</para>
/// <para>Calls: DragLint.Plugin.UsesDepsFrame.TUsesDepsFrame.CreatePanel, DragLint.Plugin.WindowFit.EmbedForm, DragLint.Plugin.WindowFit.HostPPI</para>
/// <para>UI thread only -- touches Frame, AParent</para>
/// <seealso cref="DragLint.Plugin.UsesDepsFrame.TUsesDepsFrame.CreatePanel"/>
/// <seealso cref="DragLint.Plugin.WindowFit.EmbedForm"/>
/// <seealso cref="DragLint.Plugin.WindowFit.HostPPI"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure CreateEmbeddedUsesDeps(AOwner: TComponent; AParent: TWinControl);

implementation

uses
  System.JSON
  , System.Math
  , DragLint.Plugin.ProcRun
  , DragLint.Plugin.Settings
  , DragLint.Plugin.DbResolver
  , DragLint.Plugin.ExeResolver
  , DragLint.Plugin.Telemetry
  , DragLint.Plugin.JobQueue
  , DragLint.Plugin.ApplyReload
  , DragLint.Plugin.ModuleReload
  , Vcl.Dialogs    { MessageDlg: the Apply confirmation }
  , System.UITypes { mtConfirmation / mbYes / mbNo / mrYes }
  , DragLint.Plugin.ThemeHook
  , DragLint.Plugin.WindowFit // dl:unit DragLint.Plugin.WindowFit accepted -- the measures of every window built in code
  ;

const
  { uses-fix shadow-compiles ONCE PER CANDIDATE, so this is not a network-style
    timeout -- a unit with twenty candidates legitimately takes a while. Long
    enough not to truncate real work, short enough that a hung engine does not
    freeze the IDE forever. }
  ENGINE_TIMEOUT_MS = 180000;

  { The user said No to saving (SaveAllModules): nothing ran. }
  NOT_RUN_UNSAVED = 'Not run -- open files have unsaved changes (the engine reads them on disk). Save them, then try again.';

  { Layout, in pixels at 96 dpi. Named rather than sprinkled as literals so the two
    identical button bars cannot drift apart by a pixel edit to one of them. }
  BTN_W      = 110;  { every button in this frame is the same width      }
  BTN_H      =  25;
  CAPTION_EXTRA = 20; { the frame line left and right of the caption of a section }
  FRAME_PAD  =   4;  { room between the frame of a section and what is in it }
  BTN_PAD    =   8;  { room above and below a button caption             }
  BTN_TOP    =   3;  { room above and below a button in its strip        }
  BTN_GAP    =   6;  { horizontal gap between adjacent buttons           }
  BTN_LEFT   =   4;  { left inset of the first button                    }
  STATUS_H   =  34;  { two lines of wrapped status text                  }
  SPLIT_H    =   4;
  UNIT_BOX_H = 230;  { initial split; the user drags the splitter below it }
  PROJ_BOX_H = 170;  { project-members box; a splitter sits below it      }
  FRAME_W    = 620;
  FRAME_H    = 720;

  CAP_REFRESH        = 'Refresh';
  CAP_REFRESH_ALL    = 'Refresh all';
  CAP_TICK_ALL       = 'Tick all';
  CAP_APPLY_SELECTED = 'Apply selected';
  CAP_DRY_RUN        = 'Dry run';
  CAP_APPLY          = 'Apply';

type
  /// <summary>The unit, project and index a query runs against.</summary>
  TUsesScope = record
    Pas    : string ;
    Proj   : string ;
    Db     : string ;
    Ok     : Boolean;
    /// <summary>Why Ok is False -- shown to the user verbatim.</summary>
    Problem: string ;
  end;

  /// <summary>What an --apply run actually did, read out of either verb's
  /// document.</summary>
  TApplyOutcome = record
    Readable : Boolean       ;
    Applied  : Boolean       ;
    Backups  : TArray<string>;
    Edited   : TArray<string>;
    Unmatched: TArray<string>;
    Warning  : string        ;
    Refusal  : string        ; { why the engine refused the change (drag-lint/apply-result/1); '' = it did not }
  end;

{ ---- engine plumbing (unit level: both sections use it) ------------------- }

{ Strip anything the engine printed before the document. The CLI prefixes some
  runs with "(loaded defaults from ...)" on stdout, and ProcRun merges stderr
  into the same pipe, so the first '{' is the only reliable start marker. }
function JsonBody(const AText: string): string;
var
  P: Integer;
begin
  P:= Pos('{', AText);
  if P <= 0 then Exit('');
  Result:= Copy(AText, P, MaxInt);
end;

function ParseDoc(const AText: string): TJSONObject;
var
  V: TJSONValue;
begin
  Result:= nil;
  { A malformed document is a real condition the caller reports on screen, so
    the exception is absorbed here -- but LOGGED, because "no readable
    document" on its own gives nobody anything to debug with. }
  try
    V:= TJSONObject.ParseJSONValue(JsonBody(AText));
  except
    on E: Exception do
    begin
      V:= nil;
      DLT('uses-deps', 'JSON parse failed: ' + E.ClassName + ': ' + E.Message);
    end;
  end;
  if V is TJSONObject then Result:= TJSONObject(V)
  else V.Free;
end;

function StringsOf(AObj: TJSONObject; const AName: string): TArray<string>;
var
  Arr: TJSONArray;
  I  : Integer   ;
begin
  SetLength(Result, 0);
  if AObj = nil then Exit;
  if not AObj.TryGetValue<TJSONArray>(AName, Arr) then Exit;
  SetLength(Result, Arr.Count);
  for I:= 0 to Arr.Count - 1 do Result[I]:= Arr[I].Value;
end;

{ Resolve the unit, project and index. Returns a record with Ok=False and a
  human-readable Problem rather than raising: a dock tab that throws into the
  IDE message loop is worse than one that says it has nothing to show. }
function ResolveScope: TUsesScope;
var
  Dbs: TArray<string>;
begin
  Result:= Default(TUsesScope);
  try
    Result.Pas := GetActiveEditorFilePath;
    Result.Proj:= GetActiveProjectFilePath;
    Dbs        := ResolveActiveIndexDbs(LoadSettings);
    if Length(Dbs) > 0 then Result.Db:= Dbs[0];
  except
    on E: Exception do
    begin
      Result.Problem:= 'scope could not be resolved: ' + E.Message;
      Exit;
    end;
  end;
  if Result.Proj = '' then
  begin
    Result.Problem:= 'No active project -- open one first.';
    Exit;
  end;
  if Result.Db   = '' then
  begin
    Result.Problem:= 'No index (DB) resolved for this project.';
    Exit;
  end;
  Result.Ok:= True;
end;

{ SAVE FIRST. Both verbs read the file from disk; an unsaved buffer means the
  candidates were computed from stale text and the apply then rewrites a file
  the editor is about to overwrite. 1.70: saved only after asking; False (the
  user said No, or a file stayed unsaved) means the caller does not run. }
function SaveAllModules(const AWhy: string): Boolean;
begin
  Result:= SaveUnsavedAfterAsking(nil, AWhy);
end;

{ One place that builds the engine's command line, so the quoting cannot differ
  between the call sites. False when there is no engine to run. }
function EngineCmdLine(const AArgs: string; out ACmdLine: string): Boolean;
var
  Exe: string;
begin
  ACmdLine:= '';
  Exe:= EngineExeOrEmpty;
  Result:= (Exe <> '') and FileExists(Exe);
  if Result then ACmdLine:= Format('"%s" %s', [Exe, AArgs]);
end;

{ Read the outcome fields out of either verb's document, and NORMALISE the one
  place their schemas genuinely differ: uses-fix/1 spells its backup as a single
  `backup` string (it rewrites one unit), reconcile-project as a `backups` array
  (it rewrites two project files). Everything else is simply absent in the
  document that does not carry it.

  Readable=False means the document could not be parsed -- which is NOT the same
  as "nothing was written", and the caller must say so rather than report a
  silent no-op over a write that may have happened. }
function ReadOutcome(const AOutput: string): TApplyOutcome;
var
  Doc   : TJSONObject;
  Backup: string     ;
begin
  Result:= Default(TApplyOutcome);
  Doc:= ParseDoc(AOutput);
  if Doc = nil then Exit;
  try
    Doc.TryGetValue<Boolean>('applied', Result.Applied);
    Doc.TryGetValue<string> ('warning', Result.Warning);
    Doc.TryGetValue<string> ('refused.reason', Result.Refusal);
    Result.Backups  := StringsOf(Doc, 'backups'  );
    Result.Edited   := StringsOf(Doc, 'edited'   );
    Result.Unmatched:= StringsOf(Doc, 'unmatched');
    Backup:= '';
    Doc.TryGetValue<string>('backup', Backup);
    if (Backup <> '') and (Length(Result.Backups) = 0) then Result.Backups:= [Backup];
  finally
    Doc.Free;
  end;
  Result.Readable:= True;
end;

{ THE ONE CORRECTNESS REQUIREMENT IN THIS WHOLE TAB: the engine writes the file on
  disk while the IDE may be holding it open, and a stale editor buffer silently
  overwrites the fix on the user's next save. So every apply below takes
  OpenFileStamps before the run and calls ReloadAfterRun after it, whatever the exit
  code and whether or not the dock is still there (DragLint.Plugin.ModuleReload). }

{ Say what HAPPENED. `applied` is the outcome, not the flag -- it is false when
  there was nothing to write -- so the exit code is not the thing to believe.
  A revert is only mentioned when a backup actually exists, and the best-effort
  warning is surfaced because this tab is the one caller putting a button in
  front of a human. }
function DescribeOutcome(const AWhat: string; const AOutcome: TApplyOutcome): string;
begin
  if AOutcome.Refusal <> '' then
    Exit(AWhat + ': nothing was written -- ' + AOutcome.Refusal);
  if not AOutcome.Applied then
    Exit(AWhat + ': nothing was written -- the selection needed no change.');
  Result:= AWhat + ': applied.';
  if Length(AOutcome.Backups) > 0 then
    Result:= Result + ' Revert from: ' + string.Join('; ', AOutcome.Backups) + '.';
  if AOutcome.Warning <> '' then Result:= Result + ' ' + AOutcome.Warning;
  { A typo in the selection is reported, never swallowed: it otherwise looks
    exactly like a clean run against an already-reconciled project. }
  if Length(AOutcome.Unmatched) > 0 then
    Result:= Result + ' Not matched: ' + string.Join(', ', AOutcome.Unmatched) + '.';
end;

{ ---- TUsesDepsSection ----------------------------------------------------- }

var
  { Every live TUsesDepsSection, main thread only. An apply is not killed when the
    dock closes (it is writing files), so its answer checks membership here before
    it touches the section. }
  GLiveUsesSections: TList<TUsesDepsSection> = nil;

constructor TUsesDepsSection.Create(AOwner: TComponent; AParent: TWinControl;
  AVerb: TUsesVerb; const ACaption: string; AOnReport: TUsesReportProc);
begin
  inherited Create(AOwner);
  if GLiveUsesSections = nil then GLiveUsesSections:= TList<TUsesDepsSection>.Create;
  GLiveUsesSections.Add(Self);
  FRun    := TCliRunSlot.Create;
  FVerb   := AVerb;
  FReport := AOnReport;
  FRows   := TUsesDepsRows.Create;
  Parent  := AParent;
  FTitle  := ACaption;
  ShowHint:= True;
  FitTitle;
  { the list lay over the lower part of the caption and over the frame }
  Padding.SetBounds(ScaleValue(FRAME_PAD), ScaleValue(FRAME_PAD), ScaleValue(FRAME_PAD), ScaleValue(FRAME_PAD));
  BuildControls;
end;

{ A group box cuts a long caption without a sign. In a narrow dock it ends with an ellipsis, and the hint has the whole text. }
procedure TUsesDepsSection.FitTitle;
const
  ELLIPSIS = '... ';
begin
  if FTitle = '' then Exit; { the font of the parent arrives before the caption }
  var Room: Integer:= Width - ScaleValue(CAPTION_EXTRA);
  var Shown: string:= FTitle;
  var Count: Integer:= FTitle.TrimRight.Length;
  while (WidestText(Font, [Shown]) > Room) and (Count > 1) do
  begin
    Dec(Count);
    Shown:= FTitle.Substring(0, Count).TrimRight + ELLIPSIS;
  end;
  Caption:= Shown;
  Hint:= if Shown = FTitle then '' else FTitle.Trim;
end;

procedure TUsesDepsSection.Resize;
begin
  inherited;
  FitTitle;
end;

procedure TUsesDepsSection.CMFontChanged(var pMsg: TMessage);
begin
  inherited;
  FitTitle;
end;

destructor TUsesDepsSection.Destroy;
begin
  if GLiveUsesSections <> nil then GLiveUsesSections.Remove(Self);
  FRun.Free;  { abandons the query in flight: its answer never reaches a dead section }
  { Only the row list is owned here; the controls belong to Self. }
  FRows.Free;
  inherited Destroy;
end;

{ Every button has the width of the widest caption, so they stay in line. }
function ButtonWidth(pButton: TButton): Integer;
begin
  Result:= FitWidth(pButton, [CAP_REFRESH, CAP_REFRESH_ALL, CAP_TICK_ALL, CAP_APPLY_SELECTED, CAP_DRY_RUN, CAP_APPLY], BTN_W, BUTTON_EXTRA);
end;

function BarHeight(pBar: TPanel): Integer;
begin
  Result:= FitHeight(pBar, BTN_H, BTN_PAD) + pBar.ScaleValue(2 * BTN_TOP);
end;

procedure TUsesDepsSection.BuildControls;

  function MakeButton(const ACaption: string; AIndex: Integer; AHandler: TNotifyEvent): TButton;
  begin
    Result:= TButton.Create(Self);
    Result.Parent := FBar;
    Result.Width  := ButtonWidth(Result);
    Result.Left   := ScaleValue(BTN_LEFT) + AIndex * (Result.Width + ScaleValue(BTN_GAP));
    Result.Top    := ScaleValue(BTN_TOP);
    Result.Height := FitHeight(Result, BTN_H, BTN_PAD);
    Result.Caption:= ACaption;
    Result.OnClick:= AHandler;
  end;

begin
  FBar:= TPanel.Create(Self);
  FBar.Parent    := Self;
  FBar.Align     := alBottom;
  FBar.Height    := BarHeight(FBar);
  FBar.BevelOuter:= bvNone;

  FBtnRefresh:= MakeButton(CAP_REFRESH       , 0, HandleRefresh);
  FBtnTickAll:= MakeButton(CAP_TICK_ALL      , 1, HandleTickAll);
  FBtnApply  := MakeButton(CAP_APPLY_SELECTED, 2, HandleApply  );

  FList:= TCheckListBox.Create(Self);
  FList.Parent:= Self;
  FList.Align := alClient;
end;

procedure TUsesDepsSection.Report(const AText: string);
begin
  if Assigned(FReport) then FReport(AText);
end;

{ The dry-run query. --remove-unused IS PASSED ON THE DRY RUN TOO: without it
  the engine never emits a single `remove` candidate, so the unused half of the
  unit section would be permanently empty and read as a clean unit. It writes
  nothing without --apply; only the verification compiles. }
function TUsesDepsSection.DryRunArgs(const APas, AProj, ADb: string): string;
begin
  if FVerb = uvUnitCleanup then
    Result:= Format('uses-fix "%s" --project "%s" --db "%s" --remove-unused --format json',
                    [APas, AProj, ADb])
  else
    Result:= Format('reconcile-project "%s" --json', [AProj]);
end;

{ --only carries the review. The engine still decides what is safe -- uses-fix
  re-verifies every selected candidate by compiling it -- so a tick is a
  request, never an instruction to skip verification. }
function TUsesDepsSection.ApplyArgs(const APas, AProj, ADb, AOnly: string): string;
begin
  if FVerb = uvUnitCleanup then
    Result:= Format('uses-fix "%s" --project "%s" --db "%s" --remove-unused --only %s --apply --format json',
                    [APas, AProj, ADb, AOnly])
  else
    Result:= Format('reconcile-project "%s" --only %s --apply --json', [AProj, AOnly]);
end;

procedure TUsesDepsSection.Render;
var
  I  : Integer     ;
  Row: TUsesDepsRow;
  Cap: string      ;
begin
  FList.Items.BeginUpdate;
  try
    FList.Clear;
    for I:= 0 to FRows.Count - 1 do
    begin
      Row:= FRows[I];
      if FVerb = uvProjectMembers then Cap:= Format('%-38s -> %s', [Row.UnitName, Row.RelPath])
      else                             Cap:= Format('%-8s %-38s line %d', [Row.Kind, Row.UnitName, Row.Line]);
      if not Row.Actionable then Cap:= Cap + '   -- ' + Row.Reason;
      FList.Items.Add(Cap);
      { A SKIPPED ROW IS SHOWN, NOT HIDDEN, and disabled rather than merely
        unticked. A candidate that vanished with no explanation is what makes a
        user stop trusting the panel; a candidate that can be ticked but will
        not be applied is worse still. }
      FList.ItemEnabled[I]:= Row.Actionable;
      FList.Checked    [I]:= False;
    end;
  finally
    FList.Items.EndUpdate;
  end;
end; // procedure

{ The ticked rows as a --only value. Only ACTIONABLE rows can contribute: a
  disabled row cannot be ticked through the UI, but this is the gate the apply
  actually passes through, so it is enforced here too rather than trusted. }
function TUsesDepsSection.TickedNames: string;
var
  Names: TArray<string>;
  I, N : Integer       ;
begin
  SetLength(Names, FList.Items.Count);
  N:= 0;
  for I:= 0 to FList.Items.Count - 1 do
    if (I < FRows.Count) and FRows[I].Actionable and FList.Checked[I] then
    begin
      Names[N]:= FRows[I].UnitName;
      Inc(N);
    end;
  SetLength(Names, N);
  Result:= string.Join(',', Names);
end;

procedure TUsesDepsSection.Refresh;
begin
  if not StartRefresh then FinishRefresh;
end;

procedure TUsesDepsSection.RefreshThen(const ANext: TProc);
begin
  FAfterRefresh:= ANext;
  Refresh;
end;

procedure TUsesDepsSection.FinishRefresh;
var
  Next: TProc;
begin
  Next:= FAfterRefresh;
  FAfterRefresh:= nil;
  if Assigned(Next) then Next();
end;

function TUsesDepsSection.StartRefresh: Boolean;
var
  Scope  : TUsesScope;
  CmdLine: string    ;
begin
  Result:= False;
  if FApplying then
  begin
    Report('An apply is in progress -- the list refreshes when it finishes.');
    Exit;
  end;
  FRun.Cancel;
  FRows.Clear;
  Render;
  Scope:= ResolveScope;
  if not Scope.Ok then
  begin
    Report(Scope.Problem);
    Exit;
  end;
  if (FVerb = uvUnitCleanup) and (Scope.Pas = '') then
  begin
    Report('Open a .pas unit to see its uses cleanup.');
    Exit;
  end;
  if not SaveAllModules('The engine reads the files on disk.') then
  begin
    Report(NOT_RUN_UNSAVED);
    Exit;
  end;

  if not EngineCmdLine(DryRunArgs(Scope.Pas, Scope.Proj, Scope.Db), CmdLine) then
  begin
    Report('drag-lint.exe not found -- check drag-lint Options.');
    Exit;
  end;

  { IDE-MAINTHREAD-CLI: uses-fix verifies by compiling, up to ENGINE_TIMEOUT_MS. }
  Report('Asking the engine...');
  FRun.Start(CmdLine, ENGINE_TIMEOUT_MS, ShowDryRun);
  Result:= True;
end; // function

procedure TUsesDepsSection.ShowDryRun(AExitCode: Integer; const AOutput: string);
begin
  { Whatever this run shows, the next section of a "Refresh all" still has its turn. }
  try
    if AExitCode < 0 then Report('drag-lint.exe not found -- check drag-lint Options.')
    else FillFromDryRun(AOutput);
  finally
    FinishRefresh;
  end;
end;

procedure TUsesDepsSection.FillFromDryRun(const AOutput: string);
var
  Doc     : TJSONObject;
  Arr     : TJSONArray ;
  It      : TJSONObject;
  Row     : TUsesDepsRow;
  Actions : Integer    ;
begin
  Doc:= ParseDoc(AOutput);
  if Doc = nil then
  begin
    Report('The engine returned no readable document. Run the same action from the menu to see its raw output.');
    Exit;
  end;
  try
    { uses-fix lists every CANDIDATE under `items`; reconcile-project lists the
      actionable set under `missing`. MISSING ONLY for the project section:
      --apply adds missing units and touches nothing else, so EXTRA and STALE
      have no fix affordance here and stay on the menu report. Listing them
      beside a checkbox that cannot act on them is exactly the report/action
      confusion this tab exists to remove. }
    if FVerb = uvUnitCleanup then Doc.TryGetValue<TJSONArray>('items', Arr)
    else                          Doc.TryGetValue<TJSONArray>('missing', Arr);
    if Arr <> nil then
      for var Item in Arr do
      begin
        if (Item is not TJSONObject) then Continue;
        It := Item as TJSONObject;
        Row:= Default(TUsesDepsRow);
        Row.UnitName:= It.GetValue<string>('unit', '');
        if FVerb = uvProjectMembers then
        begin
          Row.Kind      := 'missing';
          Row.RelPath   := It.GetValue<string>('relPath', '');
          Row.Actionable:= Row.UnitName <> '';
        end
        else
        begin
          Row.Kind   := It.GetValue<string> ('kind'  , '');
          Row.Line   := It.GetValue<Integer>('line'  , 0 );
          Row.Reason := It.GetValue<string> ('reason', '');
          { 'deselected' only happens when --only was passed, which this dry run
            never does -- so in practice a row is actionable iff it verified. }
          Row.Actionable:= SameText(It.GetValue<string>('status', ''), 'verified');
        end;
        FRows.Add(Row);
      end;
  finally
    Doc.Free;
  end;
  Render;

  Actions:= 0;
  for Row in FRows do
    if Row.Actionable then Inc(Actions);
  if FVerb = uvUnitCleanup then
    Report(Format('uses-fix: %d candidate(s), %d can be applied, %d skipped.',
                  [FRows.Count, Actions, FRows.Count - Actions]))
  else
    Report(Format('reconcile-project: %d member(s) used but not listed.', [FRows.Count]));
end; // procedure

procedure TUsesDepsSection.HandleRefresh(Sender: TObject);
begin
  Refresh;
end;

{ Ticks every ACTIONABLE row and leaves the rest alone. It is a selection
  helper, not a second apply mode -- "Apply selected" stays the only thing that
  writes, so a mis-click here costs a click to undo and nothing else. }
procedure TUsesDepsSection.HandleTickAll(Sender: TObject);
var
  I: Integer;
begin
  for I:= 0 to FList.Items.Count - 1 do
    if (I < FRows.Count) and FRows[I].Actionable then FList.Checked[I]:= True;
end;

procedure TUsesDepsSection.SetApplying(AValue: Boolean);
begin
  FApplying:= AValue;
  FBtnApply  .Enabled:= not AValue;
  FBtnRefresh.Enabled:= not AValue;
  FBtnTickAll.Enabled:= not AValue;
end;

procedure TUsesDepsSection.HandleApply(Sender: TObject);
var
  Only   : string    ;
  Scope  : TUsesScope;
  CmdLine: string    ;
  Me     : TUsesDepsSection;
begin
  if FApplying then Exit;
  Only:= TickedNames;
  if Only = '' then
  begin
    Report('Nothing ticked in this section.');
    Exit;
  end;
  Scope:= ResolveScope;
  if not Scope.Ok then
  begin
    Report(Scope.Problem);
    Exit;
  end;
  if not SaveAllModules('The apply rewrites files on disk.') then
  begin
    Report(NOT_RUN_UNSAVED);
    Exit;
  end;

  if not EngineCmdLine(ApplyArgs(Scope.Pas, Scope.Proj, Scope.Db, Only), CmdLine) then
  begin
    Report('drag-lint.exe not found -- check drag-lint Options.');
    Exit;
  end;

  { No slot: a slot's owner going away kills the child, and this one is writing files.
    Closing the dock mid-apply leaves it to finish, and its files still get reloaded. }
  FRun.Cancel;
  SetApplying(True);
  Report('Applying...');
  Me:= Self;
  var Before: TDiskStamps:= OpenFileStamps([Scope.Pas, Scope.Proj]);
  RunCliAsync(CmdLine,
    procedure(AExitCode: Integer; const AOutput: string)
    begin
      { WHICH FILES TO RELOAD: what changed on disk, and `edited` of reconcile-project (its project
        files). Not asked: the exit code and whether the document could be read -- the engine may
        have written before either went wrong. }
      ReloadAfterRun(Before, ReadOutcome(AOutput).Edited);
      if (GLiveUsesSections <> nil) and GLiveUsesSections.Contains(Me) then Me.FinishApply(AExitCode, AOutput);
    end, ENGINE_TIMEOUT_MS);
end; // procedure

procedure TUsesDepsSection.FinishApply(AExitCode: Integer; const AOutput: string);
var
  Outcome: TApplyOutcome;
begin
  SetApplying(False);
  if AExitCode = -1 then
  begin
    Report('drag-lint.exe could not be started -- check drag-lint Options.');
    Exit;
  end;

  Outcome:= ReadOutcome(AOutput);
  if not Outcome.Readable then
  begin
    { NOT reported as "nothing was written": the engine may well have written
      before whatever spoiled the document, or before it was stopped for making
      no progress. The user is told to look. }
    Report('The apply returned no readable document -- files may or may not have been written. Check them before re-running.');
    Exit;
  end;

  { Name the VERB, not the section: the status line is shared, so "applied"
    with no subject cannot say which of the two just wrote. }
  if FVerb = uvUnitCleanup then Report(DescribeOutcome('uses-fix', Outcome))
  else                          Report(DescribeOutcome('reconcile-project', Outcome));

  { Repaint from what is now true, not from what was true before the write. }
  Refresh;
end; // procedure

{ ---- TCircularUsesSection ------------------------------------------------- }

var
  { Every live TCircularUsesSection, main thread only. A cycles --fix job's
    OnDone runs on the main thread up to 120 minutes after it was queued; the
    dock may have been closed (and the section freed) in between, so OnDone
    checks membership here before it touches the section. }
  GLiveCycleSections: TList<TCircularUsesSection> = nil;

function IsLiveCycleSection(ASection: TCircularUsesSection): Boolean;
begin
  Result:= (GLiveCycleSections <> nil) and GLiveCycleSections.Contains(ASection);
end;

constructor TCircularUsesSection.Create(AOwner: TComponent; AParent: TWinControl;
  const ACaption: string; AOnReport: TUsesReportProc);
begin
  inherited Create(AOwner, AParent, uvCircularUses, ACaption, AOnReport);
  if GLiveCycleSections = nil then GLiveCycleSections:= TList<TCircularUsesSection>.Create;
  GLiveCycleSections.Add(Self);
  { The base strip is Refresh / Tick all / Apply selected. "Tick all" has no
    meaning when one SCC is the unit of work, so the middle button becomes the
    dry run -- the button a user should press before Apply. }
  FBtnTickAll.Caption:= CAP_DRY_RUN;
  FBtnTickAll.OnClick:= HandleDryRun;
  FBtnApply.Caption  := CAP_APPLY;
  FList.OnClickCheck := HandleClickCheck;
end;

destructor TCircularUsesSection.Destroy;
begin
  if GLiveCycleSections <> nil then GLiveCycleSections.Remove(Self);
  inherited Destroy;
end;

{ Both fix buttons follow the in-flight state; Refresh stays enabled, it is
  also how a section recovers from a job the queue dropped (see Refresh). }
procedure TCircularUsesSection.SetRunning(AValue: Boolean);
begin
  FRunning           := AValue;
  FBtnTickAll.Enabled:= not AValue;
  FBtnApply.Enabled  := not AValue;
end;

procedure TCircularUsesSection.Render;
var
  I: Integer;
begin
  FList.Items.BeginUpdate;
  try
    FList.Clear;
    { EVERY SCC IS LISTED, fixable or not, and every row can be ticked: the dry
      run of an unfixable SCC is how the user reads the engine's refusal in
      full, and Apply on one is refused by the engine, not by this panel. }
    for I:= 0 to High(FCycles) do
    begin
      FList.Items.Add(CycleRowCaption(FCycles[I]));
      FList.Checked[I]:= False;
    end;
  finally
    FList.Items.EndUpdate;
  end;
end;

{ Radio-like: --cycle takes ONE SCC. }
procedure TCircularUsesSection.HandleClickCheck(Sender: TObject);
var
  I: Integer;
begin
  if (FList.ItemIndex < 0) or not FList.Checked[FList.ItemIndex] then Exit;
  for I:= 0 to FList.Items.Count - 1 do
    if I <> FList.ItemIndex then FList.Checked[I]:= False;
end;

{ The ticked SCC's 1-based --cycle number; 0 when none is ticked. }
function TCircularUsesSection.TickedCycle: Integer;
var
  I: Integer;
begin
  for I:= 0 to FList.Items.Count - 1 do
    if (I <= High(FCycles)) and FList.Checked[I] then Exit(FCycles[I].Cycle);
  Result:= 0;
end;

function TCircularUsesSection.StartRefresh: Boolean;
var
  Scope  : TUsesScope;
  CmdLine: string    ;
begin
  Result:= False;
  FRun.Cancel;
  { A job the queue dropped (ClearPending, shutdown) never runs its OnDone; it
    is no longer counted by JobQueueBusy, so that is the signal to re-enable. }
  if FRunning and not JobQueueBusy then SetRunning(False);
  if FRunning then
  begin
    Report('A cycles --fix run is in progress -- the list refreshes when it finishes.');
    Exit;
  end;
  SetLength(FCycles, 0);
  Render;
  Scope:= ResolveScope;
  if not Scope.Ok then
  begin
    Report(Scope.Problem);
    Exit;
  end;
  if not SaveAllModules('The engine reads the files on disk.') then
  begin
    Report(NOT_RUN_UNSAVED);
    Exit;
  end;
  if not EngineCmdLine(CycleListArgs(Scope.Proj, Scope.Db, GetActivePlatformForLibrary), CmdLine) then
  begin
    Report('drag-lint.exe not found -- check drag-lint Options.');
    Exit;
  end;
  { IDE-MAINTHREAD-CLI: cycles over a large project takes seconds to minutes. }
  Report('Asking the engine...');
  FRun.Start(CmdLine, ENGINE_TIMEOUT_MS, ShowCycles);
  Result:= True;
end; // function

procedure TCircularUsesSection.ShowCycles(AExitCode: Integer; const AOutput: string);
var
  Fixable: Integer  ;
  Row    : TCycleRow;
begin
  try
    if AExitCode < 0 then
    begin
      Report('drag-lint.exe not found -- check drag-lint Options.');
      Exit;
    end;
    FCycles:= ParseCycleRows(AOutput);
    Render;
    Fixable:= 0;
    for Row in FCycles do
      if Row.Fixable then Inc(Fixable);
    Report(Format('cycles: %d circular unit group(s), %d with a mechanical fix. Tick one, then Dry run.',
                  [Length(FCycles), Fixable]));
  finally
    FinishRefresh;
  end;
end; // procedure

{ One path for both buttons, so the dry run the user reviewed and the apply
  that follows cannot differ in anything but --apply.

  OFF THE MAIN THREAD, through the plugin's JobQueue -- the same Busy-job shape
  as StructureForm.EnqueueFixJob: a fix that builds the project two or three
  times would otherwise freeze the IDE for minutes. Busy gives the wait cursor
  and makes JobQueueBusy refuse a second fix anywhere in the plugin. No time
  limit (CYCLE_FIX_TIMEOUT_MS = 0, owner ruling 2026-10-26); the status strip's
  Cancel asks the engine to stand down and roll back, and kills only after
  CYCLE_FIX_CANCEL_GRACE_MS, so a kill never lands in the middle of an --apply
  the engine could still undo. }
procedure TCircularUsesSection.RunFix(AApply: Boolean);
var
  N      : Integer     ;
  Scope  : TUsesScope  ;
  Exe    : string      ;
  Job    : TDragLintJob;
  Sec    : TCircularUsesSection;
  IsApply: Boolean     ;
begin
  if FRunning or JobQueueBusy then
  begin
    Report('A drag-lint fix is already running -- wait for it to finish.');
    Exit;
  end;
  N:= TickedCycle;
  if N <= 0 then
  begin
    Report('Tick one circular unit group first.');
    Exit;
  end;
  Scope:= ResolveScope;
  if not Scope.Ok then
  begin
    Report(Scope.Problem);
    Exit;
  end;
  Exe:= EngineExeOrEmpty;
  if (Exe = '') or not FileExists(Exe) then
  begin
    Report('drag-lint.exe not found -- check drag-lint Options.');
    Exit;
  end;
  { the same Yes/No gate (default No) the Structure tree asks before its apply }
  if AApply then
    for var Row in FCycles do
      if (Row.Cycle = N) and (IdeMessageDlg(CycleFixApplyConfirmText(Row), mtConfirmation, [mbYes, mbNo], 0, mbNo) <> mrYes) then
      begin
        Report('cycles --fix: cancelled -- nothing written.');
        Exit;
      end;
  { this path has no dry run whose files could be checked: every unsaved source file is saved, after asking
    (the dry run too: it reads the files on disk) }
  if not SaveAllModules(if AApply then 'The fix rewrites files on disk.' else 'The dry run reads the files on disk.') then
  begin
    Report('cycles --fix: not run -- open files have unsaved changes; nothing written.');
    Exit;
  end;
  Job:= TDragLintJob.Create;
  Job.Kind       := jkGeneric;
  Job.Busy       := True;
  Job.Title      := Format('cycles --fix cycle %d (%s)', [N, if AApply then 'apply' else 'dry run']);
  Job.CoalesceKey:= 'cyclefix:' + LowerCase(Scope.Db);
  Job.CmdLine    := Format('"%s" %s', [Exe,
                      if AApply then CycleFixApplyArgs(Scope.Proj, Scope.Db, GetActivePlatformForLibrary, N)
                      else CycleFixDryRunArgs(Scope.Proj, Scope.Db, GetActivePlatformForLibrary, N)]);
  Job.TimeoutMs  := CYCLE_FIX_TIMEOUT_MS;
  Job.CancelGraceMs:= CYCLE_FIX_CANCEL_GRACE_MS; { lane X-BT: Cancel asks the engine to stand down (roll back), kills only after this }
  Job.Streaming  := False;
  { Locals, so the closure captures copies; Sec is checked for liveness before
    use because the dock may be gone when the job finishes. }
  Sec    := Self;
  IsApply:= AApply;
  var Before: TDiskStamps:= nil;
  if AApply then Before:= OpenFileStamps([Scope.Proj]);
  Job.OnDone:=
    procedure(AExit: Integer; AOutput: string)
    begin
      { first, and for a closed dock and a killed run too: what is on disk decides, not the document }
      if IsApply then ReloadAfterRun(Before, ParseCycleFixOutcome(AOutput).Written);
      if IsLiveCycleSection(Sec) then Sec.FinishFix(IsApply, AExit, AOutput);
    end;
  FRun.Cancel;  { the list query would read the graph this job is about to change }
  SetRunning(True);
  Report(Job.Title + ' -- running in the background; the IDE stays usable.');
  JobQueue.Enqueue(Job);
end; // procedure

{ Main thread (the job's OnDone). Re-enables the buttons first, whatever the
  outcome -- completion, failure or timeout. }
procedure TCircularUsesSection.FinishFix(AApply: Boolean; AExit: Integer; const AOutput: string);
var
  Outcome: TCycleFixOutcome;
begin
  SetRunning(False);
  { lane X-BT: no time limit any more (CYCLE_FIX_TIMEOUT_MS = 0), so a kill is a Cancel the engine did
    not answer within CYCLE_FIX_CANCEL_GRACE_MS. One it answered comes back as its own document
    (refusal `cancelled`, "cancelled -- rolled back") and is described below like any other. }
  if (AExit = PROCRUN_CANCELLED_EXIT_CODE) or (AExit = PROCRUN_TIMED_OUT_EXIT_CODE) then
  begin
    Report(Format('cycles --fix: cancelled, and the engine did not stand down within %d s, so it was killed -- '
                + 'files may or may not have been written. Check them before re-running.',
                  [CYCLE_FIX_CANCEL_GRACE_MS div MSecsPerSec]));
    Exit;
  end;
  Outcome:= ParseCycleFixOutcome(AOutput);
  if AApply and Outcome.Readable then
    Refresh;   { the graph changed; repaint from what is now true }
  { AFTER the refresh, whose own count line would otherwise overwrite it. }
  Report(DescribeCycleFixOutcome(Outcome));
end; // procedure

procedure TCircularUsesSection.HandleDryRun(Sender: TObject);
begin
  RunFix(False);
end;

procedure TCircularUsesSection.HandleApply(Sender: TObject);
begin
  RunFix(True);
end;

{ ---- TUsesDepsFrame ------------------------------------------------------- }

constructor TUsesDepsFrame.CreatePanel(AOwner: TComponent; pHost: TWinControl; pPPI: Integer);
begin
  { CreateScaledNew (NOT Create) -- this is a code-built form with NO .dfm resource;
    the TCustomForm Create path calls InitInheritedComponent and raises
    EResNotFound. Same as TLintOptionsFrame and TDragLintStructureForm. }
  inherited CreateScaledNew(AOwner, pPPI);
  SetFormFont(Self, pHost); { before the layout: the sizes follow the font }
  BuildControls;
  ThemeForm(Self, TUsesDepsFrame);
end;

procedure TUsesDepsFrame.BuildControls;
var
  BtnRefreshAll: TButton;
  TopPanel: TPanel;
begin
  Width := ScaleValue(FRAME_W);
  Height:= ScaleValue(FRAME_H);

  { --- scope strip ------------------------------------------------------- }
  TopPanel:= TPanel.Create(Self);
  TopPanel.Parent    := Self;
  TopPanel.Align     := alTop;
  TopPanel.Height    := BarHeight(TopPanel);
  TopPanel.BevelOuter:= bvNone;

  BtnRefreshAll:= TButton.Create(Self);
  BtnRefreshAll.Parent := TopPanel;
  BtnRefreshAll.Align  := alRight;
  BtnRefreshAll.Caption:= CAP_REFRESH_ALL;
  BtnRefreshAll.Width  := ButtonWidth(BtnRefreshAll);
  BtnRefreshAll.OnClick:= HandleRefreshAll;

  FLblScope:= TLabel.Create(Self);
  FLblScope.Parent  := TopPanel;
  FLblScope.AlignWithMargins:= True;
  FLblScope.Margins.SetBounds(ScaleValue(BTN_LEFT), 0, ScaleValue(BTN_GAP), 0);
  FLblScope.Align   := alClient; { beside the button, never under it }
  FLblScope.Layout  := tlCenter;
  FLblScope.EllipsisPosition:= epEndEllipsis;
  FLblScope.ShowHint:= True;
  FLblScope.Caption := 'scope: (press Refresh)';
  { --- status line, pinned to the bottom so a long list cannot push it off - }
  FStatus:= TLabel.Create(Self);
  FStatus.Parent  := Self;
  FStatus.Align   := alBottom;
  FStatus.Layout  := tlCenter;
  FStatus.WordWrap:= True;
  FStatus.AutoSize:= False;
  FStatus.Height  := Max(ScaleValue(STATUS_H), 2 * LineHeight(FStatus.Font) + ScaleValue(SPLIT_H));
  FStatus.ShowHint:= True;
  FStatus.Caption := '  Nothing has been queried yet.';

  { --- the three sections, all reporting into the one status line --------- }
  FUnitSec:= TUsesDepsSection.Create(Self, Self, uvUnitCleanup,
    ' This unit -- uses cleanup (uses-fix) ', SetStatus);
  FUnitSec.Align := alTop;
  FUnitSec.Height:= ScaleValue(UNIT_BOX_H);

  var Splitter: TSplitter:= TSplitter.Create(Self);
  Splitter.Parent:= Self;
  Splitter.Align := alTop;
  Splitter.Height:= ScaleValue(SPLIT_H);
  Splitter.Top   := FUnitSec.Top + FUnitSec.Height;

  FProjSec:= TUsesDepsSection.Create(Self, Self, uvProjectMembers,
    ' This project -- members used but not listed (reconcile-project) ', SetStatus);
  FProjSec.Align := alTop;
  FProjSec.Height:= ScaleValue(PROJ_BOX_H);
  FProjSec.Top   := Splitter.Top + Splitter.Height;

  var Splitter2: TSplitter:= TSplitter.Create(Self);
  Splitter2.Parent:= Self;
  Splitter2.Align := alTop;
  Splitter2.Height:= ScaleValue(SPLIT_H);
  Splitter2.Top   := FProjSec.Top + FProjSec.Height;

  FCycleSec:= TCircularUsesSection.Create(Self, Self,
    ' This project -- Circular uses (cycles --fix) ', SetStatus);
  FCycleSec.Align:= alClient;
end; // procedure

procedure TUsesDepsFrame.SetStatus(const AText: string);
begin
  if FStatus = nil then Exit;
  FStatus.Caption:= '  ' + AText;
  FStatus.Hint   := AText; { the whole text when it takes more than two lines }
end;

procedure TUsesDepsFrame.RefreshAll;
var
  Scope: TUsesScope;
begin
  { asked once here, so a No does not come back from each of the three sections }
  if not SaveAllModules('The engine reads the files on disk.') then
  begin
    SetStatus(NOT_RUN_UNSAVED);
    Exit;
  end;
  Scope:= ResolveScope;
  FLblScope.Caption:= Format('scope: %s | %s',
    [ExtractFileName(Scope.Pas), ExtractFileName(Scope.Proj)]);
  FLblScope.Hint:= FLblScope.Caption;
  FUnitSec.RefreshThen(
    procedure
    begin
      FProjSec.RefreshThen(
        procedure
        begin
          FCycleSec.Refresh;
        end);
    end);
end;

procedure TUsesDepsFrame.HandleRefreshAll(Sender: TObject);
begin
  RefreshAll;
end;

{ ---- factory -------------------------------------------------------------- }

procedure CreateEmbeddedUsesDeps(AOwner: TComponent; AParent: TWinControl);
var
  Frame: TUsesDepsFrame;
begin
  Frame:= TUsesDepsFrame.CreatePanel(AOwner, AParent, HostPPI(AParent));
  EmbedForm(Frame, AParent);
  { Deliberately NOT refreshed here -- see the unit header: nothing runs until
    the user presses Refresh. }
end;

initialization

finalization
  FreeAndNil(GLiveCycleSections);
  FreeAndNil(GLiveUsesSections);

end.
