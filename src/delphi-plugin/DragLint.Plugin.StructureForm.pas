unit DragLint.Plugin.StructureForm;

{ v0.30 Structure form: stay-on-top non-modal TForm with a TTreeView
  showing two roots per active editor file:
    "Diagnostics (N)"  -- from v0.29 TDragLintDiagnosticCache
    "Code Elements (M)"-- from TDragLintStructureCache (drag-lint surface)
  Refresh button re-reads both.
  Double-click on any node jumps the active editor to that line.

  Not a true docked form -- v0.31+ may revisit native docking.
  For v0.30 we register as a standalone fsStayOnTop TForm. }

interface

uses
  System.Classes
  , Vcl.Controls
  , Vcl.Forms
  ;

/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.Editor.InvokeShowStructure (DragLint.Plugin.Editor.pas)</para>
/// <para>Calls: DragLint.Plugin.StructureForm.TDragLintStructureForm.CreateStructure, DragLint.Plugin.StructureForm.TDragLintStructureForm.GetActiveFilePath, DragLint.Plugin.StructureForm.TDragLintStructureForm.RefreshForFile</para>
/// <seealso cref="DragLint.Plugin.StructureForm.TDragLintStructureForm.CreateStructure"/>
/// <seealso cref="DragLint.Plugin.StructureForm.TDragLintStructureForm.GetActiveFilePath"/>
/// <seealso cref="DragLint.Plugin.StructureForm.TDragLintStructureForm.RefreshForFile"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure ShowDragLintStructure;
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.Editor.UnregisterDragLintMenu (DragLint.Plugin.Editor.pas)</para>
/// <para>Calls: FreeAndNil</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure HideDragLintStructure;

{ v0.42: build the Structure UI embedded inside a host container (a tab of the
  drag-lint dock panel) rather than as a standalone stay-on-top window. The
  returned form is owned by AOwner; call RefreshEmbeddedStructure when its tab
  is activated to re-read the active editor file. }
/// <summary><!-- drag-lint:auto sum -->v0.42: build the Structure UI embedded inside a
/// host container (a tab of the drag-lint dock panel) rather than as a standalone
/// stay-on-top window. The returned form is owned by AOwner; call
/// RefreshEmbeddedStructure when its tab is activated to re-read the active editor file.</summary>
/// <param name="AOwner"><!-- drag-lint:auto type -->TComponent</param>
/// <param name="AParent"><!-- drag-lint:auto type -->TWinControl</param>
/// <returns><!-- drag-lint:auto -->TForm -- Observed: F.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.DockForm.TDragLintDockFrame.HandleInitTimer (DragLint.Plugin.DockForm.pas)</para>
/// <para>Calls: DragLint.Plugin.StructureForm.TDragLintStructureForm.CreateStructure, DragLint.Plugin.StructureForm.TDragLintStructureForm.RefreshActive, DragLint.Plugin.WindowFit.EmbedForm, DragLint.Plugin.WindowFit.HostPPI</para>
/// <para>UI thread only -- touches F, AParent, Result</para>
/// <seealso cref="DragLint.Plugin.StructureForm.TDragLintStructureForm.CreateStructure"/>
/// <seealso cref="DragLint.Plugin.StructureForm.TDragLintStructureForm.RefreshActive"/>
/// <seealso cref="DragLint.Plugin.WindowFit.EmbedForm"/>
/// <seealso cref="DragLint.Plugin.WindowFit.HostPPI"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function CreateEmbeddedStructure(AOwner: TComponent; AParent: TWinControl): TForm;
/// <param name="AForm"><!-- drag-lint:auto type -->TForm</param>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.DockForm.TDragLintDockFrame.HandlePageChange (DragLint.Plugin.DockForm.pas), DragLint.Plugin.DockForm.TDragLintDockFrame.HandleWatchTimer (DragLint.Plugin.DockForm.pas)</para>
/// <para>Calls: DragLint.Plugin.StructureForm.TDragLintStructureForm.RefreshActive, TDragLintStructureForm</para>
/// <para>UI thread only -- touches AForm</para>
/// <seealso cref="DragLint.Plugin.StructureForm.TDragLintStructureForm.RefreshActive"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure RefreshEmbeddedStructure(AForm: TForm);
{ v0.46: cheap diagnostics-only refresh (no symbol re-shell). }
/// <summary><!-- drag-lint:auto sum -->v0.46: cheap diagnostics-only refresh (no symbol
/// re-shell).</summary>
/// <param name="AForm"><!-- drag-lint:auto type -->TForm</param>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.DockForm.TDragLintDockFrame.HandleWatchTimer (DragLint.Plugin.DockForm.pas)</para>
/// <para>Calls: DragLint.Plugin.StructureForm.TDragLintStructureForm.RefreshDiagnosticsOnly, TDragLintStructureForm</para>
/// <para>UI thread only -- touches AForm</para>
/// <seealso cref="DragLint.Plugin.StructureForm.TDragLintStructureForm.RefreshDiagnosticsOnly"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure RefreshEmbeddedStructureDiagnostics(AForm: TForm);
{ v0.48: scroll an embedded Structure form to its Diagnostics section if it has any. }
/// <summary><!-- drag-lint:auto sum -->v0.48: scroll an embedded Structure form to its
/// Diagnostics section if it has any.</summary>
/// <param name="AForm"><!-- drag-lint:auto type -->TForm</param>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.DockForm.TDragLintDockFrame.HandleWatchTimer (DragLint.Plugin.DockForm.pas)</para>
/// <para>Calls: DragLint.Plugin.StructureForm.TDragLintStructureForm.HasDiagnostics, DragLint.Plugin.StructureForm.TDragLintStructureForm.ScrollToDiagnostics, TDragLintStructureForm</para>
/// <para>UI thread only -- touches AForm</para>
/// <seealso cref="DragLint.Plugin.StructureForm.TDragLintStructureForm.HasDiagnostics"/>
/// <seealso cref="DragLint.Plugin.StructureForm.TDragLintStructureForm.ScrollToDiagnostics"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure ScrollEmbeddedStructureToDiagnostics(AForm: TForm);
{ v(session 73): select the embedded Structure form's Diagnostics row for ALine.
  Same shape as the two helpers above -- the caller holds the embedded form as a
  plain TForm and must not need TDragLintStructureForm in its uses clause.
  False when the form is not a Structure form or the line carries no finding. }
/// <summary><!-- drag-lint:auto sum -->v(session 73): select the embedded Structure
/// form's Diagnostics row for ALine. Same shape as the two helpers above -- the caller
/// holds the embedded form as a plain TForm and must not need TDragLintStructureForm in
/// its uses clause. False when the form is not a Structure form or the line carries no
/// finding.</summary>
/// <param name="AForm"><!-- drag-lint:auto type -->TForm</param>
/// <param name="ALine"><!-- drag-lint:auto type -->Integer</param>
/// <returns><!-- drag-lint:auto -->Boolean -- Observed: (AForm is
/// TDragLintStructureForm).</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.DockForm.SelectDockedDiagnosticForLine (DragLint.Plugin.DockForm.pas)</para>
/// <para>Calls: DragLint.Plugin.StructureForm.TDragLintStructureForm.SelectDiagnosticForLine, TDragLintStructureForm</para>
/// <para>UI thread only -- touches AForm</para>
/// <seealso cref="DragLint.Plugin.StructureForm.TDragLintStructureForm.SelectDiagnosticForLine"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function SelectEmbeddedStructureDiagnosticForLine(AForm: TForm; ALine: Integer): Boolean;

var { v0.48: set True by a compile that just pushed findings; the dock watch timer
    consumes it to auto-scroll the Structure to the Diagnostics section (if any). }
  GScrollStructureToDiagPending: Boolean = False;

implementation

uses
  DragLint.Plugin.HintText,
  DRagLint.Core.Encoding,
  System.SysUtils
  , System.StrUtils
  , System.RegularExpressions
  , System.IOUtils
  , System.JSON
  , System.Generics.Collections
  , Vcl.ComCtrls
  , Vcl.StdCtrls
  , Vcl.ExtCtrls
  , Vcl.Menus
  , Vcl.Clipbrd
  , Vcl.Dialogs { Task 5: ShowMessage for the no-index guard in ShowInButterflyClick }
  , System.UITypes { mtConfirmation / mbYes / mrYes for the multi-project rename confirmation }
  , Winapi.Windows
  , ToolsAPI
  , DragLint.Plugin.DiagnosticCache
  , DragLint.Plugin.Telemetry
  , { TEMP debug telemetry }
    DragLint.Plugin.StructureCache
  , DragLint.Plugin.UsagesForm
  , DragLint.Plugin.DbResolver
  , DragLint.Plugin.FixCommand
  , DragLint.Plugin.Settings
  , DragLint.Plugin.ExeResolver
  , Vcl.ImgList
  , { per-severity row icons; one asset shared with the editor gutter }
    DragLint.Plugin.SeverityGlyph
  , DragLint.Plugin.Editor { v0.88 AutoFix: RunAndCaptureStdout for the fix verbs }
  , DragLint.Plugin.CliAsync
  , { 2026-10-13: row order, nearest row, clipboard text, autofix summary }
    DragLint.Plugin.DiagList
  , { Fix all runs as a queued job -> status-bar progress }
    DragLint.Plugin.JobQueue
  , { SetDragLintNote: what the fix did }
    DragLint.Plugin.StatusBar
  , { EnqueueReindexThenRelint: Rescan this unit }
    DragLint.Plugin.SaveNotifier
  , { 1.57 G-55 'new only' filter / G-54 live routine metrics }
    DragLint.Plugin.NewFindings // dl:unit DragLint.Plugin.NewFindings accepted -- the filter's routines and its one const (the baseline file name, shown in the checkbox hint) travel together
  , DragLint.Plugin.LiveMetrics
  , { 1.59 nit 7 (a): ActiveBufferSnapshot, the editor buffer's text for the 'new only' filter }
    DragLint.Plugin.LiveDiagnostics
  , { the open editors after a run that wrote files, whatever its exit code }
    DragLint.Plugin.ApplyReload
  , DragLint.Plugin.ModuleReload
  , { CYCLE_FIX_TIMEOUT_MS: the one time limit of every IDE cycle-fix run }
    DragLint.Plugin.CycleFix // dl:unit DragLint.Plugin.CycleFix accepted -- CYCLE_FIX_TIMEOUT_MS is the one plugin cycle-fix time limit (controller ruling, E18 T15b fix round 1); a second copy here is what let it drift to 10 min
  , DragLint.Plugin.ThemeHook
  , DragLint.Plugin.TreeSelection
  , DragLint.Plugin.WindowFit // dl:unit DragLint.Plugin.WindowFit accepted -- the measures of every window built in code
  ;

{ ---- TStructureNodeData: stores line info in tree node.Data ---- }

type
  TStructureNodeData = class
    Line : Integer    ; { 1-based declaration line; 0 = no navigation }
    Name : string     ; { symbol name -- for Find Usages }
    QName: string     ; { qualified name -- for Go to Implementation }
    Kind : TSymbolKind; { so we only offer impl/usages on proc-likes }
    Code : string     ; { v0.88 AutoFix: rule-id on a diagnostic node ('' on symbol nodes) }
    DiagIndex: Integer; { index into FDiags on a diagnostic node; -1 on every other node }
    constructor Create;
  end;

  { ---- TDragLintStructureForm ---- }

type
  TDragLintStructureForm = class(TForm)
    private
      FTree       : TTreeView                  ;
      FLblFile    : TLabel                     ;
      FSearch     : TEdit                      ; { v0.42: on-the-fly filter }
      FRegex      : TCheckBox                  ; { v0.42: treat filter as regex }
      FCurrentFile: string                     ;
      FSyms       : TArray<TSymbolInfo>        ; { cached so filtering doesn't re-shell }
      FSymsAsked  : Boolean                    ; { the engine's answer for FCurrentFile is still out }
      FDiags      : TArray<TDragLintDiagnostic>;
      { v0.88 AutoFix: right-click Fix menu state. }
      FItemFixIt      : TMenuItem   ; { 'Fix it' -- single fixable finding }
      FItemFixUnit    : TMenuItem   ; { 'Fix all in unit' -- Diagnostics root }
      FItemFixProject : TMenuItem   ; { 'Fix all in project' -- Diagnostics root }
      FItemDocIt      : TMenuItem   ; { v0.90 AutoDocument: 'Document it' -- symbol node with a qname }
      FItemDocUnit    : TMenuItem   ; { ADF T10 AutoDocument: 'Document unit' -- any node, active editor file }
      FItemDocProject : TMenuItem   ; { ADF T10 AutoDocument: 'Document project' -- any node, active .dproj }
      FItemEnumHelper : TMenuItem   ; { Task 8 enum-helper: 'Create helper class' -- skEnum/skEnumValue node, no existing helper }
      FItemAllow      : TMenuItem   ; { 'Allow this message' -- dl:ok review of a single finding }
      { E18 T15b: on a circular-uses finding, `cycles --fix` instead of the generic 'Fix it' }
      FItemCycleSep   : TMenuItem   ; { separator before the two cycle items }
      FItemCycleDry   : TMenuItem   ; { 'Fix this cycle (dry run)...' }
      FItemCycleApply : TMenuItem   ; { 'Apply cycle fix...' -- dry run, confirm, then --apply }
      FRootDiag       : TTreeNode   ; { the current 'Diagnostics (N)' root, for node discrimination }
      FRulesRun       : TCliRunSlot ; { the rules --json in flight }
      FFixableRules   : TStringList ; { lower-case rule-ids with a registered fix; nil until first fetched }
      { fix_opt_in naming rules: 'Fix it' on ONE finding is the opt-in (the engine
        treats --fix-line + --fix-rule so); 'Fix all in unit' counts them when an
        index resolves and opts in with --fix-naming, always after a confirm }
      FOptInFixRules  : TStringList ;
      FItemCopySel    : TMenuItem   ; { 'Copy' -- the selected Diagnostics rows }
      FItemRescan     : TMenuItem   ; { 'Rescan this unit' -- reindex + re-lint now }
      { The last fix result for FActionNoteFile, shown on the Diagnostics root row. }
      FActionNote     : string      ;
      FActionNoteFile : string      ;
      { 1.57 G-55: show only the findings the saved lint baseline does not hold }
      FNewOnly        : TCheckBox   ;
      FDiagCaption    : string      ; { the Diagnostics root caption BuildTree chose, before any action note }
      { 1.57 G-54: length and cyclomatic of the routine under the caret, from the index }
      FLblMetrics     : TLabel      ;
      FMetricsLine    : Integer     ; { the caret line FLblMetrics answers for }
      FMetricsExe     : string      ;
      FMetricsDb      : string      ;
      procedure ShowLiveMetrics(ALine: Integer);
      procedure BtnRefreshClick(Sender: TObject);
      procedure BtnDiagClick   (Sender: TObject);
      procedure FormActivate   (Sender: TObject);
      procedure TreeDblClick   (Sender: TObject);
      procedure TreeMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
      procedure FormDestroy  (Sender: TObject);
      procedure SearchChanged(Sender: TObject);
      procedure ClearNodeData;
      procedure RefreshForFile(const AFilePath: string);
      procedure BuildTree     (const AFilter  : string);
      function SymMatches(const ASym: TSymbolInfo; const AFilter: string): Boolean;
      function GetActiveFilePath: string                                          ;
      function SelectedNodeData: TStructureNodeData                               ;
      procedure NavigateToLine         (ALine : Integer);
      procedure GoToDeclarationClick   (Sender: TObject);
      procedure GoToImplementationClick(Sender: TObject);
      procedure FindUsagesClick        (Sender: TObject);
      procedure ShowInButterflyClick   (Sender: TObject); { Task 5: 'Show in Call Graph' -> butterfly tab }
      procedure CopyDiagnosticsClick   (Sender: TObject);
      { Copy only the selected Diagnostics rows (multi-select; Ctrl+C). }
      procedure CopySelectedDiagnosticsClick(Sender: TObject);
      procedure TreeKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
      { Re-index the project and re-lint this unit on demand. }
      procedure RescanUnitClick        (Sender: TObject);
      function  SelectedDiagIndices: TArray<Integer>;
      { One queued autofix run: progress in the status bar, summary on done.
        AUsesUnit <> '' marks a uses-fix run about that unit (JSON summary). }
      procedure RunFixJob(const ATitle, ACmd: string; ATimeoutMs: Integer; const AUsesUnit: string = '');
      function  IsNamingFixRule(const ACode: string): Boolean;
      function  UnusedUnitOfNode(ANode: TTreeNode): string;
      { v0.88 AutoFix handlers + helpers. }
      procedure EnsureFixableRules;
      procedure ShowFixableRules(AExitCode: Integer; const AOutput: string);
      function  NodeIsDiagnosticsRoot(ANode: TTreeNode): Boolean;
      function  NodeIsFixableFinding (ANode: TTreeNode): Boolean;
      { 'Allow this message': record a dl:ok review of ONE finding on ONE line. }
      function  NodeIsAllowableFinding(ANode: TTreeNode): Boolean;
      procedure AllowClick             (Sender: TObject);
      procedure PopupPopup             (Sender: TObject);
      procedure FixItClick             (Sender: TObject);
      procedure FixAllInUnitClick      (Sender: TObject);
      procedure FixAllInProjectClick   (Sender: TObject);
      { E18 T15b: 'Fix this cycle (dry run)...' / 'Apply cycle fix...' on a circular-uses finding. }
      function  NodeIsCycleFinding     (ANode: TTreeNode): Boolean;
      function  NodeOffersCycleFix     (ANode: TTreeNode): Boolean;
      procedure CycleFixDryRunClick    (Sender: TObject);
      procedure CycleFixApplyClick     (Sender: TObject);
      procedure RunCycleFix            (AApply: Boolean);
      { v0.90 AutoDocument: 'Document it' handler + its enablement predicate. }
      function  NodeIsDocumentable     (ANode: TTreeNode): Boolean;
      procedure DocumentItClick        (Sender: TObject);
      { ADF T10 AutoDocument: 'Document unit' / 'Document project' -- act on the
        active editor file / active .dproj regardless of which node is clicked. }
      function  GetActiveProjectFilePath: string;
      procedure DocumentUnitClick      (Sender: TObject);
      procedure DocumentProjectClick   (Sender: TObject);
      { Task 8 enum-helper: 'Create helper class' handler + its enablement
        predicate + the enum-qname resolver shared by both. }
      function  EnumQNameForNode       (ANode: TTreeNode): string;
      function  NodeIsEnumHelperTarget (ANode: TTreeNode): Boolean;
      procedure CreateEnumHelperClick  (Sender: TObject);
    protected
      procedure ScaleControlsForDpi(NewPPI: Integer); override;
    public
      /// <summary>Builds the window, themed, without showing it.</summary>
      /// <param name="AOwner">The owner; may be nil.</param>
      /// <param name="pHost">The control it will be embedded in; nil for a window of its own.</param>
      /// <param name="pPPI">Pixels per inch to lay out for; 0 = the screen's.</param>
      constructor CreateStructure(AOwner: TComponent; pHost: TWinControl = nil; pPPI: Integer = 0);
      procedure RefreshActive; { v0.42: re-read the active editor file }
      { v0.46: cheap re-read of just the diagnostics from the cache for the
      already-loaded file (no symbol re-shell) -- fixes "Diagnostics (0)" when
      the lint populates the cache AFTER the structure was last refreshed. }
      procedure RefreshDiagnosticsOnly;
      { v0.48: scroll the tree so the Diagnostics section is pinned to the top and
      the first message selected (shared by the 'Diag' button + the auto-jump). }
      procedure ScrollToDiagnostics;
      function HasDiagnostics: Boolean;

      /// <summary>Selects the Diagnostics row NEAREST to ALine and scrolls it
      /// into view, so the panel follows the caret through the file.</summary>
      /// <param name="ALine">1-based editor line the caret is on.</param>
      /// <returns>True when a row was selected; False when there are no rows.</returns>
      /// <remarks>Does NOT take focus and does NOT move the editor caret --
      /// this is the editor -> panel direction only, and the panel already
      /// navigates the editor on double-click, so moving the caret here would
      /// close a feedback loop (select row -> jump editor -> caret moves ->
      /// select row). Nearest, not exact (owner ask 2026-10-13): an exact-only
      /// match left nothing lit between findings. An exact line still wins
      /// (its first row); a tie between rows above and below picks the one
      /// ABOVE -- see DiagList.NearestDiagRow. Replaces a multi-row selection
      /// with the single nearest row.</remarks>
      function SelectDiagnosticForLine(ALine: Integer): Boolean;

      /// <summary>Shows ANote on the Diagnostics root row while AFile is the panel's file.</summary>
      /// <param name="AFile">The unit the note is about; ignored by a panel showing another file.</param>
      /// <param name="ANote">One line, e.g. the outcome of a fix.</param>
      /// <remarks>Main thread. The note stays until the panel switches to another
      /// file or the next note replaces it.</remarks>
      procedure ShowActionNote(const AFile, ANote: string);
  end;

const
  { the one rule 'Fix it' routes to uses-fix instead of `lint --fix` }
  CUnusedUnitRule = 'unused-unit-in-uses';
  { E18 T15b: the rule whose fix is `cycles --fix` (the tree's two cycle items) }
  CCircularUsesRule = 'circular-uses';
  { its fix writes through the compile gate (engine: exit 2 without --project), so 'Fix it' names the active project }
  CRedundantCastRule = 'redundant-cast';

var
  GStructureForm: TDragLintStructureForm = nil;
  { Every live Structure panel (standalone and docked). A queued job's OnDone
    reaches a panel ONLY through this list, never through a captured Self, so a
    panel closed while the job ran is simply not in it. }
  GLiveStructureForms: TList<TDragLintStructureForm> = nil;

  { ---- helpers ---- }

function SeverityPrefix(ASev: TDragLintSeverity): string;
begin
  case ASev of
    dlsError  : Result:= '[E] ';
    dlsWarning: Result:= '[W] ';
    dlsHint   : Result:= '[H] ';
    dlsInfo   : Result:= '[I] ';
    else Result:= '    ';
  end;
end;

{ Which glyph class a Structure row belongs to.

  Lives HERE, not in DragLint.Plugin.SeverityGlyph, because the TSymbolKind in
  scope for this tree is DragLint.Plugin.StructureCaches -- a smaller enum
  than DRagLint.Core.Models and one that starts at skUnknown. A drawing unit
  must not have to pick between two models it does not own.

  TOTAL BY CONSTRUCTION: anything unmapped becomes kgOther, a neutral dot. The
  defect this replaces was an unmapped node keeping TTreeNodes default
  ImageIndex of 0 -- which, with the severity-only image list, was the ERROR
  glyph. Every root and every code element was badged as an error. }
function GlyphClassFor(AKind: TSymbolKind): TKindGlyph;
begin
  case AKind of
    skUnit                      : Result:= kgUnit;
    skClass                     : Result:= kgClass;
    skInterface                 : Result:= kgInterface;
    skRecord, skType            : Result:= kgRecord;
    skEnum, skEnumValue         : Result:= kgEnum;
    skProcedure, skFunction,
    skMethod, skConstructor,
    skDestructor                : Result:= kgRoutine;
    skProperty                  : Result:= kgProperty;
    skConstant                  : Result:= kgConst;
    skField, skVariable         : Result:= kgData;
    else                          Result:= kgOther;
  end; // case
end;

{ ONE rule for putting a glyph on a node.

  -1 is the VCL "no image" sentinel, and it is what must be used when the image
  list could not be built -- NOT 0, which is a real entry. Leaving the default 0
  in place is exactly the bug this replaces: every node that never assigned an
  index rendered the ERROR glyph, so the Diagnostics root, the Code Elements
  root and every symbol in the tree were badged as errors.

  Centralised rather than repeated at each of the four call sites, because the
  failure mode is a node someone forgot -- and a forgotten node does not look
  blank, it looks like a finding. }
procedure SetNodeGlyph(ANode: TTreeNode; AIndex: Integer);
begin
  if ANode = nil then Exit;
  if AIndex < 0 then AIndex:= -1;
  ANode.ImageIndex   := AIndex;
  ANode.SelectedIndex:= AIndex;
end;

function KindPrefix(AKind: TSymbolKind): string;
begin
  case AKind of
    skUnit       : Result:= '[unit] ';
    skClass      : Result:= '[cls]  ';
    skInterface  : Result:= '[intf] ';
    skRecord     : Result:= '[rec]  ';
    skEnum       : Result:= '[enum] ';
    skEnumValue  : Result:= '[val]  ';
    skProcedure  : Result:= '[proc] ';
    skFunction   : Result:= '[func] ';
    skMethod     : Result:= '[meth] ';
    skConstructor: Result:= '[ctor] ';
    skDestructor : Result:= '[dtor] ';
    skProperty   : Result:= '[prop] ';
    skField      : Result:= '[fld]  ';
    skConstant   : Result:= '[const]';
    skType       : Result:= '[type] ';
    skVariable   : Result:= '[var]  ';
    else Result:= '[?]    ';
  end; // case
end; // function

function ResolveExePath: string;
begin
  Result:= EngineExeOrEmpty;
end;

procedure AddPopupItem(AMenu: TPopupMenu; const ACaption: string; AHandler: TNotifyEvent);
var
  Item: TMenuItem;
begin
  Item:= TMenuItem.Create(AMenu);
  Item.Caption:= ACaption;
  Item.OnClick:= AHandler;
  AMenu.Items.Add(Item);
end;

{ v0.43: scan a .pas on disk for the implementation-section body of
  <AClass>.<AMethod> (or a standalone proc when AClass is empty). Returns the
  1-based line, or 0 if not found. We read the file rather than the live buffer;
  the Structure already navigates by indexed line numbers, so this stays
  consistent and self-contained. }
function FindImplementationLine(const AFilePath, AClass, AMethod: string): Integer;
var
  Lines: TStringList;
  Re   : TRegEx     ;
  Pat  : string     ;
  i    : Integer    ;
begin
  Result:= 0;
  if (AMethod = '') or not TFile.Exists(AFilePath) then Exit;
  if AClass <> '' then Pat:= '^\s*(class\s+)?(procedure|function|constructor|destructor|operator)\s+' + TRegEx.Escape(AClass) + '\.' + TRegEx.Escape(AMethod) + '\b'
  else Pat:= '^\s*(procedure|function)\s+' + TRegEx.Escape(AMethod) + '\b';
  Re:= TRegEx.Create(Pat, [roIgnoreCase]);
  Lines:= TStringList.Create;
  try
    TSourceFile.LoadLines(Lines, AFilePath);
    for i:= 0 to Lines.Count - 1 do
      if Re.IsMatch(Lines[i]) then Exit(i + 1);
  finally
    Lines.Free;
  end;
end; // function

var
  { The file the Structure form is currently showing, mirrored out of
    TDragLintStructureForm.FCurrentFile by RefreshForFile so the unit-level
    ResolveDbForFile can see it. }
  GStructureCurrentFile: string = '';

  { Memo for ResolveDbForFile: one engine round-trip per file, not per menu
    click. Nine call sites share this function and most fire from popup handlers,
    so an unmemoised spawn would be paid again for every Find Usages, Fix-all and
    Document-it on the same file. Switching files (or switching active project,
    which changes the answer) re-probes, in the background; what is known meanwhile
    still answers. Main thread only. }
  GDbForFileMemo: TDictionary<string, string> = nil;
  GDbProbeKey   : string = '';
  GDbProbeRun   : TCliRunSlot = nil;

const
  { a tree glyph, in pixels at 96 dpi }
  GLYPH_PX = 16;
  DB_PROBE_STALL_MS = 15000;
  RULES_LIST_STALL_MS = 15000;
  ALLOW_STALL_MS = 30000;
  DOCUMENT_ONE_STALL_MS = 60000;
  DOCUMENT_UNIT_STALL_MS = 120000;
  DOCUMENT_PROJECT_STALL_MS = 600000;

function ResolveDbForOpenFile(const AFilePath: string): string;
{ v0.42: the Structure outline must query a database that ACTUALLY CONTAINS the
  active file -- this is the one caller in the plugin that uses a SINGLE db
  rather than passing the whole list to the engine, so if the first entry is
  wrong there is no second chance and the result is silence, not an error.

  v(project-scoped): resolving that db is no longer a pure path/manifest
  question. Since the manifest was split per project, two projects can share a
  directory, and which of their indexes holds a given file is a property of the
  INDEX CONTENT -- only a `files` lookup can answer it. The engine does that
  (resolve-dbs --in <file> --project <active>, which orders by membership and
  breaks ties with the active project), so ask it rather than guess here: the
  BPL has no SQLite of its own, and giving a design-time package a FireDAC
  dependency to run one SELECT is a far worse trade than one cached spawn.

  Falls back to the old take-the-first-resolved-db behaviour when the engine
  cannot answer, so nothing regresses to empty. Empty => let the exe
  self-resolve.

  IDE-MAINTHREAD-CLI: RefreshForFile calls this on EVERY tab switch and a memo of one
  entry missed on every switch between two files, so this spawn, on the main thread
  and with a 15 s budget, was the plugin's most frequent freeze. It now answers from
  the memo, or the fallback on a first visit, and asks the engine in the background;
  a different answer refreshes the panel if it still shows that file. }
var
  Dbs       : TArray<string>;
  Key       : string        ;
  Cmd       : string        ;
  ActiveProj: string        ;
  Shown     : string        ;
  FilePath  : string        ;
begin
  Result:= '';
  try
    { QUALIFIED: TDragLintStructureForm has a method of the same name, and this is
      a unit-level function that must not accidentally shadow-resolve to it. }
    ActiveProj:= DragLint.Plugin.DbResolver.GetActiveProjectFilePath;
    Key:= LowerCase(AFilePath) + '|' + LowerCase(ActiveProj);
    if GDbForFileMemo = nil then GDbForFileMemo:= TDictionary<string, string>.Create;
    if not GDbForFileMemo.TryGetValue(Key, Result) then
    begin
      { The resolver's own order, exactly as before. }
      Dbs:= ResolveActiveIndexDbs(LoadSettings);
      if Length(Dbs) > 0 then Result:= Dbs[0];
    end;

    if (AFilePath = '') or (Key = GDbProbeKey) then Exit;
    GDbProbeKey:= Key;
    Cmd:= Format('"%s" resolve-dbs --in "%s"', [ResolveExePath, AFilePath]);
    if ActiveProj <> '' then Cmd:= Cmd + Format(' --project "%s"', [ActiveProj]);
    Shown   := Result;
    FilePath:= AFilePath;
    if GDbProbeRun = nil then GDbProbeRun:= TCliRunSlot.Create;
    GDbProbeRun.Start(Cmd, DB_PROBE_STALL_MS,
      procedure(AExitCode: Integer; const AOutput: string)
      var
        L       : string;
        Resolved: string;
      begin
        Resolved:= Shown;
        if AExitCode = 0 then
          for L in AOutput.Split([#13#10, #10], TStringSplitOptions.ExcludeEmpty) do
            if (Trim(L) <> '') and TFile.Exists(Trim(L)) then
            begin
              Resolved:= Trim(L);
              Break;
            end;
        if (Resolved <> '') and (GDbForFileMemo <> nil) then GDbForFileMemo.AddOrSetValue(Key, Resolved);
        if (Resolved <> Shown) and (GLiveStructureForms <> nil) then
          for var Panel: TDragLintStructureForm in GLiveStructureForms do
            if SameText(Panel.FCurrentFile, FilePath) then Panel.RefreshForFile(FilePath);
      end);
  except
    Result:= '';
  end;
end;

{ Zero-arg form for the call sites that have no file to hand (they act on the
  form's current file). Deliberately NOT an overload of ResolveDbForOpenFile: a
  same-named pair here needs the `overload` directive on both, and getting that
  wrong produced a cascade of confusing errors elsewhere in the unit. Two names
  cost nothing. }
function ResolveDbForFile: string;
begin
  Result:= ResolveDbForOpenFile(GStructureCurrentFile);
end;

constructor TStructureNodeData.Create;
begin
  inherited Create;
  DiagIndex:= -1;
end;

{ ---- TDragLintStructureForm ---- }

constructor TDragLintStructureForm.CreateStructure(AOwner: TComponent; pHost: TWinControl; pPPI: Integer);
const
  { pixels at 96 dpi: the window, its two rows (at least, and beside the text), the narrowest buttons and check boxes }
  WINDOW_W         = 380;
  WINDOW_H         = 520;
  FILE_ROW_H       = 30;
  FILE_ROW_EXTRA   = 12;
  FILTER_ROW_H     = 28;
  FILTER_ROW_EXTRA = 10;
  REFRESH_W        = 72;
  DIAG_W           = 44;
  REGEX_W          = 64;
  NEW_ONLY_W       = 76;
var
  BtnDiag: TButton;
  BtnRefresh: TButton;
  PanelFile  : TPanel;
  PanelSearch: TPanel;
  LblFilter  : TLabel;
begin
  inherited CreateScaledNew(AOwner, pPPI);
  SetFormFont(Self, pHost); { before the layout: the sizes follow the font }
  Caption  := 'drag-lint Structure';
  Width    := ScaleValue(WINDOW_W);
  Height   := ScaleValue(WINDOW_H);
  Position := poDefaultPosOnly;
  FormStyle:= fsStayOnTop;
  BorderIcons:= [biSystemMenu, biMinimize, biMaximize];
  OnActivate:= FormActivate;
  OnDestroy := FormDestroy;

  { Row 1: file label + refresh button. Created first so it docks topmost. }
  PanelFile:= TPanel.Create(Self);
  PanelFile.Parent    := Self;
  PanelFile.Align     := alTop;
  PanelFile.Height    := FitHeight(PanelFile, FILE_ROW_H, FILE_ROW_EXTRA);
  PanelFile.BevelOuter:= bvNone;

  BtnRefresh:= TButton.Create(PanelFile);
  BtnRefresh.Parent := PanelFile;
  BtnRefresh.Caption:= 'Refresh';
  BtnRefresh.Align  := alRight;
  BtnRefresh.Width  := FitWidth(BtnRefresh, [BtnRefresh.Caption], REFRESH_W, BUTTON_EXTRA);
  BtnRefresh.Hint   := 'Re-read this unit, then reindex the project and re-lint it';
  BtnRefresh.ShowHint:= True;
  BtnRefresh.OnClick:= BtnRefreshClick;

  { v0.47: jump to Diagnostics. A refresh leaves the tree scrolled to Code
    Elements, hiding the Diagnostics section above the visible area; this scrolls
    it back so the top message is visible + selected. Docks left of Refresh. }
  BtnDiag:= TButton.Create(PanelFile);
  BtnDiag.Parent  := PanelFile;
  BtnDiag.Caption := 'Diag';
  BtnDiag.Hint    := 'Scroll to the top Diagnostics message';
  BtnDiag.ShowHint:= True;
  BtnDiag.Align   := alRight;
  BtnDiag.Width   := FitWidth(BtnDiag, [BtnDiag.Caption], DIAG_W, BUTTON_EXTRA);
  BtnDiag.OnClick := BtnDiagClick;

  FLblFile:= TLabel.Create(PanelFile);
  FLblFile.Parent          := PanelFile;
  FLblFile.Align           := alClient;
  FLblFile.Caption         := '(no file)';
  FLblFile.Layout          := tlCenter;
  FLblFile.EllipsisPosition:= epPathEllipsis;

  { Row 2: filter edit + regex checkbox. Created after Row 1 so it docks below. }
  PanelSearch:= TPanel.Create(Self);
  PanelSearch.Parent:= Self;
  PanelSearch.Align := alTop;
  PanelSearch.Top:= PanelFile.Height; { ensure it sits below Row 1 }
  PanelSearch.Height    := FitHeight(PanelSearch, FILTER_ROW_H, FILTER_ROW_EXTRA);
  PanelSearch.BevelOuter:= bvNone;

  FRegex:= TCheckBox.Create(PanelSearch);
  FRegex.Parent := PanelSearch;
  FRegex.Align  := alRight;
  FRegex.Caption:= 'regex';
  FRegex.Width  := FitWidth(FRegex, [FRegex.Caption], REGEX_W, CHECK_EXTRA);
  FRegex.OnClick:= SearchChanged;

  { 1.57 G-55: docks left of 'regex'. The filter reads <project>\_D-RAG\lint-baseline.json
    (written by lint-all --write-baseline) and keeps what TBaseline.Filter keeps. }
  FNewOnly:= TCheckBox.Create(PanelSearch);
  FNewOnly.Parent  := PanelSearch;
  FNewOnly.Align   := alRight;
  FNewOnly.Caption := 'new only';
  FNewOnly.Width   := FitWidth(FNewOnly, [FNewOnly.Caption], NEW_ONLY_W, CHECK_EXTRA);
  FNewOnly.Hint    := 'Show only the findings that are not in <project>\_D-RAG\' + NEW_FINDINGS_BASELINE_FILE +
    ' (write it with: drag-lint lint-all --write-baseline <that file>)';
  FNewOnly.ShowHint:= True;
  FNewOnly.OnClick := SearchChanged;

  LblFilter:= TLabel.Create(PanelSearch);
  LblFilter.Parent := PanelSearch;
  LblFilter.Align  := alLeft;
  LblFilter.Layout := tlCenter;
  LblFilter.Caption:= ' Filter: ';

  FSearch:= TEdit.Create(PanelSearch);
  FSearch.Parent  := PanelSearch;
  FSearch.Align   := alClient;
  SetReadableHint(FSearch, 'type to filter (substring, or regex)');
  FSearch.OnChange:= SearchChanged;

  { 1.57 G-54: one line under the tree, the routine the caret is in (SelectDiagnosticForLine drives it) }
  FLblMetrics:= TLabel.Create(Self);
  FLblMetrics.Parent := Self;
  FLblMetrics.Align  := alBottom;
  FLblMetrics.Caption:= '';
  FLblMetrics.EllipsisPosition:= epEndEllipsis;

  { tree view }
  FTree:= TTreeView.Create(Self);
  FTree.Parent       := Self;
  FTree.Align        := alClient;
  FTree.ReadOnly     := True;
  FTree.ShowLines    := True;
  FTree.HideSelection:= False;
  ShowSelectionInThemeColors(FTree);
  FTree.OnDblClick   := TreeDblClick;
  FTree.OnMouseDown  := TreeMouseDown;
  { 2026-10-13: Ctrl/Shift-click several Diagnostics rows, then Copy / Ctrl+C. }
  FTree.MultiSelect     := True;
  FTree.MultiSelectStyle:= [msControlSelect, msShiftSelect];
  FTree.OnKeyDown       := TreeKeyDown;

  { v0.43: right-click navigation menu. Single/double-click stays as the
    primary "go to declaration"; the secondary actions live here. }
  var NodeMenu: TPopupMenu:= TPopupMenu.Create(Self);
  AddPopupItem(NodeMenu, 'Go to &Declaration'          , GoToDeclarationClick   );
  AddPopupItem(NodeMenu, 'Go to &Implementation (body)', GoToImplementationClick);
  AddPopupItem(NodeMenu, 'Find &Usages'                , FindUsagesClick        );
  AddPopupItem(NodeMenu, 'Show in Call &Graph'         , ShowInButterflyClick   );
  { v0.90 AutoDocument: 'Document it' acts on a symbol node (like Find Usages),
    so it is grouped with the symbol nav items. Enablement is set per-popup. }
  AddPopupItem(NodeMenu, '&Document it'                , DocumentItClick        );
  FItemDocIt:= NodeMenu.Items[NodeMenu.Items.Count - 1];
  { ADF T10 AutoDocument: whole-file / whole-project batch. Unlike 'Document it'
    these do not need a symbol node -- they act on the active editor file / the
    active .dproj regardless of what is clicked, so enablement is "always on"
    (guarded only by having an active file/project at all; see PopupPopup). }
  AddPopupItem(NodeMenu, 'Document &unit'              , DocumentUnitClick      );
  FItemDocUnit:= NodeMenu.Items[NodeMenu.Items.Count - 1];
  AddPopupItem(NodeMenu, 'Document &project'           , DocumentProjectClick   );
  FItemDocProject:= NodeMenu.Items[NodeMenu.Items.Count - 1];
  { Task 8 enum-helper: 'Create helper class' acts on a symbol node (an enum or
    one of its values), so it is grouped with the other symbol-scoped items.
    Enablement is set per-popup in PopupPopup. }
  AddPopupItem(NodeMenu, 'Create &helper class'        , CreateEnumHelperClick  );
  FItemEnumHelper:= NodeMenu.Items[NodeMenu.Items.Count - 1];
  AddPopupItem(NodeMenu, '-'                           , nil                    ); { separator }
  { The 'Ctrl+C' is caption text, not a ShortCut: TreeKeyDown owns the key,
    and a ShortCut too would copy twice when both see it. }
  AddPopupItem(NodeMenu, '&Copy'#9'Ctrl+C'             , CopySelectedDiagnosticsClick);
  FItemCopySel:= NodeMenu.Items[NodeMenu.Items.Count - 1];
  AddPopupItem(NodeMenu, 'Copy &All Diagnostics'       , CopyDiagnosticsClick  );
  AddPopupItem(NodeMenu, '&Rescan this unit'           , RescanUnitClick       );
  FItemRescan:= NodeMenu.Items[NodeMenu.Items.Count - 1];
  { v0.88 AutoFix: run the CLI fix verbs on the clicked node. Enablement is set
    per-popup by PopupPopup, so we keep references to the three items. }
  AddPopupItem(NodeMenu, '-'                           , nil                    ); { separator }
  AddPopupItem(NodeMenu, '&Fix it'                     , FixItClick             );
  AddPopupItem(NodeMenu, 'Fix all in &unit'            , FixAllInUnitClick      );
  AddPopupItem(NodeMenu, 'Fix all in &project'         , FixAllInProjectClick   );
  FItemFixIt     := NodeMenu.Items[NodeMenu.Items.Count - 3];
  FItemFixUnit   := NodeMenu.Items[NodeMenu.Items.Count - 2];
  FItemFixProject:= NodeMenu.Items[NodeMenu.Items.Count - 1];
  { E18 T15b: a circular-uses finding is fixed by `cycles --fix`, a verb of its own; shown
    (and 'Fix it' hidden) only on such a node, see PopupPopup }
  AddPopupItem(NodeMenu, '-'                           , nil                    ); { separator }
  FItemCycleSep  := NodeMenu.Items[NodeMenu.Items.Count - 1];
  AddPopupItem(NodeMenu, 'Fix this &cycle (dry run)...', CycleFixDryRunClick    );
  FItemCycleDry  := NodeMenu.Items[NodeMenu.Items.Count - 1];
  AddPopupItem(NodeMenu, 'Appl&y cycle fix...'         , CycleFixApplyClick     );
  FItemCycleApply:= NodeMenu.Items[NodeMenu.Items.Count - 1];
  { 'Allow this message' sits with the fix verbs because it is the other answer
    to a finding: fix the code, or record that a human looked and accepted it.
    Deliberately LAST, and deliberately not the default -- suppression should
    take one more deliberate movement than fixing. }
  AddPopupItem(NodeMenu, '&Allow this message'         , AllowClick             );
  FItemAllow:= NodeMenu.Items[NodeMenu.Items.Count - 1];
  NodeMenu.OnPopup := PopupPopup;
  FTree.PopupMenu:= NodeMenu;
  if GLiveStructureForms = nil then GLiveStructureForms:= TList<TDragLintStructureForm>.Create;
  GLiveStructureForms.Add(Self);
  ThemeForm(Self, TDragLintStructureForm);
end; // constructor

procedure TDragLintStructureForm.ScaleControlsForDpi(NewPPI: Integer);
begin
  inherited;
  { nil while the list cannot be built, and before the first rebuild }
  if Assigned(FTree) and Assigned(FTree.Images) then
    FTree.Images:= StructureGlyphImages(MulDiv(GLYPH_PX, NewPPI, Screen.DefaultPixelsPerInch));
end;

procedure TDragLintStructureForm.FormDestroy(Sender: TObject);
begin
  if GLiveStructureForms <> nil then GLiveStructureForms.Remove(Self);
  ClearNodeData;
  FreeAndNil(FRulesRun);     { abandons the run in flight: its answer never reaches a dead form }
  FreeAndNil(FFixableRules); { v0.88 AutoFix: release the cached fixable-rule set }
  FreeAndNil(FOptInFixRules);
end;

procedure TDragLintStructureForm.ClearNodeData;

  procedure ClearTree(ANode: TTreeNode);
  begin
    while ANode <> nil do
    begin
      if Assigned(ANode.Data) then
      begin
        TStructureNodeData(ANode.Data).Free;
        ANode.Data:= nil;
      end;
      ClearTree(ANode.getFirstChild);
      ANode:= ANode.getNextSibling;
    end;
  end;

begin
  if FTree.Items.Count > 0 then ClearTree(FTree.Items[0]);
end;

function TDragLintStructureForm.GetActiveFilePath: string;
var
  ESS: IOTAEditorServices;
  EV : IOTAEditView      ;
begin
  Result:= '';
  if not Supports(BorlandIDEServices, IOTAEditorServices, ESS) then Exit;
  EV:= ESS.TopView;
  if EV = nil then Exit;
  Result:= EV.Buffer.FileName;
end;

procedure TDragLintStructureForm.RefreshForFile(const AFilePath: string);
var
  ExePath: string;
  DbPath : string;
begin
  FCurrentFile:= AFilePath;
  { Mirror it unit-level: ResolveDbForFile is a plain function (it predates the
    form and is called from handlers that have no Self), and it now needs to know
    WHICH file it is resolving for. }
  GStructureCurrentFile:= AFilePath;
  if AFilePath = '' then
  begin
    FLblFile.Caption:= '(no active editor)';
    SetLength(FDiags, 0);
    SetLength(FSyms , 0);
    FSymsAsked:= False;
    BuildTree(FSearch.Text);
    Exit;
  end;
  FLblFile.Caption:= ExtractFileName(AFilePath);
  EnsureFixableRules;

  { Re-shell once; cache the results so the filter re-renders without re-running
    drag-lint on every keystroke. }
  { 2026-11-01 (IDE-HANG): the outline is fetched OFF the main thread. The tree
    shows what is cached for this file now (empty on a first visit) and is
    rebuilt when the engine answers -- however late -- if this form still
    shows that file. The old synchronous call froze the IDE on every tab
    switch for as long as the engine took (docs\INBOX-ide-hang-on-slow-engine.md). }
  FDiags:= Cache.GetForFile(AFilePath);
  ExePath:= ResolveExePath;
  DbPath := ResolveDbForOpenFile(AFilePath); { explicit: do not depend on the mirror being set first }
  FMetricsExe:= ExePath;
  FMetricsDb := DbPath;
  StructureCache.TryGetSymbols(AFilePath, FSyms);
  var Me: TObject:= Self;
  FSymsAsked:= True;
  StructureCache.RefreshSymbolsAsync(AFilePath, ExePath, DbPath,
    procedure(const AFile: string; const ASymbols: TArray<TSymbolInfo>)
    begin
      { every live panel, not the stand-alone window only: the one in the dock never saw its answer and stayed at (0) }
      if (GLiveStructureForms = nil) or (GLiveStructureForms.IndexOf(TDragLintStructureForm(Me)) < 0) or not SameText(AFile, FCurrentFile) then Exit;
      FSymsAsked:= False;
      FSyms:= ASymbols;
      DLT('structure', Format('RefreshForFile %s -> %d sym(s) (engine answered)', [ExtractFileName(AFile), Length(FSyms)]));
      BuildTree(FSearch.Text);
    end);

  DLT(
    'structure', Format('RefreshForFile %s -> %d diag(s), %d cached sym(s), outline requested [exe=%s db=%s]', [ExtractFileName(AFilePath), Length(FDiags), Length(FSyms),
        ExtractFileName(ExePath), ExtractFileName(DbPath)]));
  BuildTree(FSearch.Text);
end; // procedure

function TDragLintStructureForm.SymMatches(const ASym: TSymbolInfo; const AFilter: string): Boolean;
begin
  if AFilter = '' then Exit(True);
  if FRegex.Checked then
  begin
    try
      Result:= TRegEx.IsMatch(ASym.Name, AFilter, [roIgnoreCase]) or TRegEx.IsMatch(ASym.QName, AFilter, [roIgnoreCase]);
    except
      Result:= False; { incomplete/invalid regex while typing -> match none }
    end;
  end
  else Result:= ContainsText(ASym.Name, AFilter) or ContainsText(ASym.QName, AFilter);
end;

procedure TDragLintStructureForm.BuildTree(const AFilter: string);
var
  RootDiag   : TTreeNode          ;
  RootSym    : TTreeNode          ;
  Node       : TTreeNode          ;
  ND         : TStructureNodeData ;
  D          : TDragLintDiagnostic;
  S          : TSymbolInfo        ;
  Shown      : Integer            ;
  Caption    : string             ;
  DiagOrder  : TArray<Integer>    ; { indices into FDiags, sorted by (Line, original index) }
  Imgs       : TCustomImageList   ; { severity icons; nil when unavailable }
  GlyphPx    : Integer            ;
begin
  FTree.Items.BeginUpdate;
  try
    FRootDiag:= nil; { v0.88 AutoFix: about to invalidate all nodes; reassigned below }
    ClearNodeData;
    FTree.Items.Clear;

    { --- Diagnostics root (not filtered: diagnostics are about lines/messages,
          not symbol names) ---
      v0.86: with ~hundreds of findings per file, CLI/cache order (typically
      rule-then-file order) is unusable -- display in ascending-line order so
      the list reads top-to-bottom like the file. FDiags itself is left
      untouched; the rows are an INDEX permutation of it. The order comes from
      DiagList.DiagDisplayOrder -- (line, column, original index) -- which the
      clipboard copies use too, so the paste always matches the screen (it
      did not until 2026-10-13: Copy All walked the raw cache order). }
    DiagOrder:= DiagDisplayOrder(FDiags);
    { 1.57 G-55: 'new only' drops the rows the saved baseline holds; FDiags stays whole (DiagIndex
      still indexes it), only the shown permutation shrinks. }
    if FNewOnly.Checked then
    begin
      { 1.59 nit 7 (a): when the panel's file is the one in the top editor buffer, the line text is the BUFFER's
        (what the diagnostics were linted from), not the saved file's; any other file is read from disk. }
      var BufPath: string;
      var BufText: string:= ActiveBufferSnapshot(BufPath);
      var NewRows: TNewFindingsResult:=
        if (BufPath <> '') and SameText(BufPath, FCurrentFile)
        then FilterNewFindingsBuffer(NewFindingsBaselinePath('', GetActiveProjectFilePath), FCurrentFile, BufText, FDiags)
        else FilterNewFindings(NewFindingsBaselinePath('', GetActiveProjectFilePath), FCurrentFile, FDiags);
      DiagOrder:= KeepRows(DiagOrder, NewRows.Kept);
      FDiagCaption:= NewFindingsCaption(Length(DiagOrder), Length(FDiags), NewRows.State);
    end
    else FDiagCaption:= Format('Diagnostics (%d)', [Length(FDiags)]);

    { --- Severity icons on the message rows (2026-08-25) ---
      The owner's reference surface is VS Code's PROBLEMS tab, where every row
      carries a severity icon. This tree carried a text tag instead -- '[E] ',
      '[W] ' -- which is what "no icon on the message rows" meant.

      Sized from the DPI of the form rather than hardcoded, since a TTreeView grows
      its row height to fit the image list and a 16px list on a 200% display
      would give tiny icons beside large text. SeverityGlyphImages caches, so
      calling it on every rebuild costs a comparison. }
    GlyphPx:= MulDiv(GLYPH_PX, PixelsPerInch, Screen.DefaultPixelsPerInch);
    { StructureGlyphImages, NOT SeverityGlyphImages: this ONE list is assigned
      to the whole tree, and a TTreeView node that never assigns ImageIndex
      keeps the default 0. With the severity-only list that default WAS THE
      ERROR GLYPH, so both roots and every code element were badged as errors
      -- reported from a live IDE, 2026-08-27. The combined list keeps
      severity at 0..3 and adds a kind glyph per element, and every node
      below now sets an index explicitly. }
    Imgs   := StructureGlyphImages(GlyphPx);
    FTree.Images:= Imgs;

    RootDiag:= FTree.Items.Add(nil, FDiagCaption
      + (if (FActionNote <> '') and SameText(FActionNoteFile, FCurrentFile) then '  --  ' + FActionNote else ''));
    RootDiag.Data:= nil;
    SetNodeGlyph(RootDiag, KindGlyphIndex(kgFolder));
    FRootDiag:= RootDiag; { v0.88 AutoFix: remember the root for node discrimination }
    for var Item in DiagOrder do
    begin
      D:= FDiags[Item];
      ND:= TStructureNodeData.Create;
      ND.Line:= D.Line + 1;
      ND.Code:= D.Code; { v0.88 AutoFix: rule-id so the popup can offer a per-finding fix }
      ND.DiagIndex:= Item; { so Copy can emit exactly the selected rows }
      { The '[E] ' text tag and the icon are alternatives, not companions:
        showing both is noise. But the tag is only dropped when an icon will
        actually appear -- SeverityGlyphImages returns nil if the list cannot
        be built, and dropping the tag on that path would leave the row with NO
        severity at all. Degrade to a tag, never to nothing.
        CopyDiagnosticsClick keeps the tag unconditionally: clipboard text has
        no icons. }
      if Assigned(Imgs) then Caption:= Format('(%d) ', [D.Line + 1]) + D.Message
      else Caption:= SeverityPrefix(D.Severity) + Format('(%d) ', [D.Line + 1]) + D.Message;
      Node:= FTree.Items.AddChild(RootDiag, Caption);
      Node.Data:= ND;
      { Not Ord(D.Severity) -- the enum orders hint before info. }
      SetNodeGlyph(Node, SeverityGlyphIndex(D.Severity));
    end;

    { --- Code Elements root (filtered by AFilter) --- }
    Shown:= 0;
    RootSym:= FTree.Items.Add(nil, ''); { caption set after we count }
    RootSym.Data:= nil;
    SetNodeGlyph(RootSym, KindGlyphIndex(kgFolder));
    for S in FSyms do
    begin
      if not SymMatches(S, AFilter) then Continue;
      Inc(Shown);
      ND:= TStructureNodeData.Create;
      ND.Line := S.Line;
      ND.Name := S.Name;
      ND.QName:= S.QName;
      ND.Kind := S.Kind;
      Caption:= KindPrefix(S.Kind) + S.Name;
      if S.Signature <> '' then
      begin
        if (S.Signature[1] = '(') or (S.Signature[1] = ':') then Caption:= Caption + S.Signature
        else Caption:= Caption + ': ' + S.Signature;
      end;
      Node:= FTree.Items.AddChild(RootSym, Caption);
      Node.Data:= ND;
      SetNodeGlyph(Node, KindGlyphIndex(GlyphClassFor(S.Kind)));
    end; // for

    if FSymsAsked and (Length(FSyms) = 0) then RootSym.Text:= 'Code Elements (asking the engine...)'
    else if AFilter = '' then RootSym.Text:= Format('Code Elements (%d)', [Shown])
    else RootSym.Text:= Format('Code Elements (%d of %d)', [Shown, Length(FSyms)]);

    RootDiag.Expand(False);
    RootSym .Expand(False);
  finally
    FTree.Items.EndUpdate;
  end; // try
end; // procedure

procedure TDragLintStructureForm.SearchChanged(Sender: TObject);
begin
  { Re-filter the already-loaded symbols on every keystroke (no re-shell). }
  BuildTree(FSearch.Text);
end;

{ Refresh = a real rescan (owner ask 2026-10-13): re-read the panel NOW, and
  queue an incremental reindex of the project followed by a re-lint, so the
  index-backed rules catch up too. Same path as 'Rescan this unit'. }
procedure TDragLintStructureForm.BtnRefreshClick(Sender: TObject);
begin
  RefreshForFile(GetActiveFilePath);
  RescanUnitClick(Sender);
end;

{ v0.47: scroll the tree so the Diagnostics section is at the top of the view
  and select its first message. After a refresh the tree is scrolled to Code
  Elements, leaving Diagnostics above the visible area. Diagnostics is always the
  first root node (added first in BuildTree). }
function TDragLintStructureForm.HasDiagnostics: Boolean;
begin
  Result:= Length(FDiags) > 0;
end;

{ v(session 73): caret line -> panel selection.
  docs\INBOX-caret-line-should-select-its-finding-in-the-panel.md, the owner's
  ask from live IDE use: "when I highlight a line in the editor, if this line
  has a message in drag-lint structure, we need to highlight this message there
  so we could see it and maybe easier to right-click".

  Wiring, not new machinery: the diagnostic rows are already the children of
  FRootDiag, each carrying a TStructureNodeData with the 1-based Line.

  DESIGN POINTS:

  * No focus change and no caret move (see the declaration's remarks). Only the
    tree's selection + MakeVisible are touched, which is what ScrollToDiagnostics
    already does.
  * NEAREST row, not exact (owner ask 2026-10-13; this used to CLEAR the
    selection on a line with no finding, which left the panel blank for most
    caret positions). The choice is DiagList.NearestDiagRow, pinned by
    tests\autotest\run_diaglist_harness.ps1.
  * MORE THAN ONE FINDING ON A LINE is normal. The FIRST row on that line wins
    -- the rows are in (line, column) order, so that is the leftmost finding.
  * Cost: this runs off a caret poll, so it walks FRootDiag's children -- tens
    of nodes for a file, not the whole tree, and only when the caret's LINE
    changed (the caller debounces on line, not on position).

  The fifth (re-entrancy) is the CALLER's, because the loop it guards against
  runs through the caller: this function cannot move the editor. }
function TDragLintStructureForm.SelectDiagnosticForLine(ALine: Integer): Boolean;
var
  N    : TTreeNode;
  Nodes: TArray<TTreeNode>;
  Lines: TArray<Integer>;
  Row  : Integer;
begin
  Result:= False;
  ShowLiveMetrics(ALine); { 1.57 G-54: the caret line also picks the routine row }
  if (FTree = nil) or (FRootDiag = nil) or (ALine <= 0) then Exit;

  N:= FRootDiag.getFirstChild;
  while N <> nil do
  begin
    if N.Data <> nil then
    begin
      Nodes:= Nodes + [N];
      Lines:= Lines + [TStructureNodeData(N.Data).Line];
    end;
    N:= N.getNextSibling;
  end;

  Row:= NearestDiagRow(Lines, ALine);
  if Row < 0 then Exit;
  N:= Nodes[Row];
  if (FTree.Selected = N) and (FTree.SelectionCount = 1) then Exit(True);
  // MakeVisible before selecting: selecting a node that is scrolled out of
  // view leaves the tree showing the wrong region until the next paint.
  N.MakeVisible;
  FTree.Select(N); { a plain Select replaces any multi-row selection }
  ScrollTreeToLeft(FTree);
  Result:= True;
end;

{ 1.57 G-54: the routine under the caret, from the index (metrics --level routine, one engine run per
  file and index state, cached in LiveMetrics). A fetch that answers later repaints only a panel that is
  still alive and still on that file; the closure holds no reference that outlives the form. }
procedure TDragLintStructureForm.ShowLiveMetrics(ALine: Integer);
var
  Rows: TArray<TRoutineMetric>;
begin
  FMetricsLine:= ALine;
  if FLblMetrics = nil then Exit;
  var Me: TDragLintStructureForm:= Self;
  LiveMetricsFor(FMetricsExe, FMetricsDb, FCurrentFile, Rows,
    procedure(const pFilePath: string)
    begin
      if (GLiveStructureForms = nil) or not GLiveStructureForms.Contains(Me) then Exit;
      if SameText(pFilePath, Me.FCurrentFile) then Me.ShowLiveMetrics(Me.FMetricsLine);
    end);
  FLblMetrics.Caption:= LiveMetricsText(Rows, ALine);
end;

procedure TDragLintStructureForm.ScrollToDiagnostics;
var
  Root: TTreeNode;
begin
  if (FTree = nil) or (FTree.Items.Count = 0) then Exit;
  Root:= FTree.Items.GetFirstNode; { Diagnostics root }
  if Root = nil then Exit;
  FTree.Items.BeginUpdate;
  try
    Root.Expand(False);
    if Root.getFirstChild <> nil then FTree.Select(Root.getFirstChild) { focus the top message line }
    else FTree.Select(Root); { no messages -> just the header }
    FTree.TopItem:= Root; { pin the Diagnostics header to the top of the view }
    ScrollTreeToLeft(FTree);
  finally
    FTree.Items.EndUpdate;
  end;
end; // procedure

procedure TDragLintStructureForm.BtnDiagClick(Sender: TObject);
begin
  ScrollToDiagnostics;
end;

procedure TDragLintStructureForm.FormActivate(Sender: TObject);
var
  FilePath: string;
begin
  FilePath:= GetActiveFilePath;
  { Only auto-refresh when the active file changes }
  if not SameText(FilePath, FCurrentFile) then RefreshForFile(FilePath);
end;

function TDragLintStructureForm.SelectedNodeData: TStructureNodeData;
var
  Node: TTreeNode;
begin
  Result:= nil;
  Node:= FTree.Selected;
  if (Node <> nil) and (Node.Data <> nil) then Result:= TStructureNodeData(Node.Data);
end;

procedure TDragLintStructureForm.NavigateToLine(ALine: Integer);
var
  ESS: IOTAEditorServices;
  EV : IOTAEditView      ;
  Pos: IOTAEditPosition  ;
begin
  if ALine <= 0 then Exit;
  if not Supports(BorlandIDEServices, IOTAEditorServices, ESS) then Exit;
  EV:= ESS.TopView;
  if EV = nil then Exit;
  Pos:= EV.Position;
  if Pos = nil then Exit;
  Pos.GotoLine(ALine);
  EV.Paint;
end;

procedure TDragLintStructureForm.TreeDblClick(Sender: TObject);
var
  ND: TStructureNodeData;
begin
  ND:= SelectedNodeData;
  if ND <> nil then NavigateToLine(ND.Line);
end;

procedure TDragLintStructureForm.TreeMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  N: TTreeNode;
begin
  { Right-click should target the node under the cursor (TTreeView doesn't
    select on right-click by itself), so the popup acts on what was clicked. }
  if Button = mbRight then
  begin
    N:= FTree.GetNodeAt(X, Y);
    { A right-click INSIDE a multi-row selection keeps it, so 'Copy' acts on
      every row the user picked; a click elsewhere selects just that node. }
    if (N <> nil) and not N.Selected then FTree.Select(N);
  end;
end;

procedure TDragLintStructureForm.GoToDeclarationClick(Sender: TObject);
var
  ND: TStructureNodeData;
begin
  ND:= SelectedNodeData;
  if ND <> nil then NavigateToLine(ND.Line);
end;

procedure TDragLintStructureForm.GoToImplementationClick(Sender: TObject);
var
  ND   : TStructureNodeData;
  Parts: TArray<string>    ;
  Cls  : string            ;
  Mth  : string            ;
  Ln   : Integer           ;
begin
  ND:= SelectedNodeData;
  if (ND = nil) or (ND.Name = '') then Exit;

  { derive class + method from the qualified name (Unit.TClass.Method or
    Unit.Proc). }
  Cls:= '';
  Mth:= ND.Name;
  if ND.QName <> '' then
  begin
    Parts:= ND.QName.Split(['.']);
    if Length(Parts) >= 3 then
    begin
      Cls:= Parts[High(Parts) - 1];
      Mth:= Parts[High(Parts)];
    end
    else if Length(Parts) = 2 then Mth:= Parts[High(Parts)];
  end;

  Ln:= FindImplementationLine(FCurrentFile, Cls, Mth);
  if Ln > 0 then NavigateToLine(Ln)
  else { no separate body found (e.g. abstract, interface method, or inline) --
      fall back to the declaration so the click is never a no-op. }
    NavigateToLine(ND.Line);
end; // procedure

procedure TDragLintStructureForm.FindUsagesClick(Sender: TObject);
var
  ND: TStructureNodeData;
  Db: string            ;
begin
  ND:= SelectedNodeData;
  if (ND = nil) or (ND.Name = '') then Exit;
  Db:= ResolveDbForFile;
  if Db <> '' then ShowFindUsages(ND.Name, ResolveExePath, [Db])
  else ShowFindUsages(ND.Name, ResolveExePath, TArray<string>.Create());
end;

procedure TDragLintStructureForm.ShowInButterflyClick(Sender: TObject);
{ Task 5: right-click nav -- surfaces the selected symbol in the Call Graph
  (butterfly) tab. User-initiated only (popup click); no auto-select on mere
  tree navigation (Batch D T9 dock-self-focus lesson). }
var
  ND: TStructureNodeData;
  Db: string            ;
begin
  ND:= SelectedNodeData;
  if (ND = nil) or (ND.Name = '') then Exit;
  Db:= ResolveDbForFile;
  if Db = '' then
  begin
    IdeShowMessage('drag-lint: no project index for this symbol.');
    Exit;
  end;
  ShowButterflyForQName(ND.Name, Db);
end;

{ Copy All: every finding, in the SAME order as the rows on screen (the raw
  cache order is rule-grouped -- that mismatch was the 2026-10-13 report). }
procedure TDragLintStructureForm.CopyDiagnosticsClick(Sender: TObject);
var
  Txt: string;
begin
  Txt:= DiagClipboardText(FCurrentFile, FDiags, DiagDisplayOrder(FDiags));
  if Txt <> '' then Clipboard.AsText:= Txt;
end;

{ Indices into FDiags of the selected Diagnostics rows, in row order. Walks
  the rows rather than FTree.Selections, whose order is CLICK order. }
function TDragLintStructureForm.SelectedDiagIndices: TArray<Integer>;
var
  N: TTreeNode;
begin
  Result:= [];
  if FRootDiag = nil then Exit;
  N:= FRootDiag.getFirstChild;
  while N <> nil do
  begin
    if N.Selected and (N.Data <> nil) and (TStructureNodeData(N.Data).DiagIndex >= 0) then
      Result:= Result + [TStructureNodeData(N.Data).DiagIndex];
    N:= N.getNextSibling;
  end;
end;

{ Copy: just the selected rows, no file header -- what was picked is what is
  pasted. With only the Diagnostics root selected it copies everything, which
  is what selecting the root means. }
procedure TDragLintStructureForm.CopySelectedDiagnosticsClick(Sender: TObject);
var
  Txt: string;
begin
  if NodeIsDiagnosticsRoot(FTree.Selected) and (FTree.SelectionCount <= 1) then
  begin
    CopyDiagnosticsClick(Sender);
    Exit;
  end;
  Txt:= DiagClipboardText('', FDiags, SelectedDiagIndices);
  if Txt <> '' then Clipboard.AsText:= Txt;
end;

procedure TDragLintStructureForm.TreeKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if (Key = Ord('C')) and (Shift = [ssCtrl]) then
  begin
    CopySelectedDiagnosticsClick(Sender);
    Key:= 0;
  end;
end;

{ Rescan this unit: the on-demand answer to "the panel still shows findings I
  already fixed". Reindexes the active project incrementally (the project rules
  -- unused-unit-in-uses and friends -- read the INDEX, not the buffer) and
  re-lints the buffer when that lands. Runs on the job queue, so the status bar
  shows it working and the IDE never blocks. }
procedure TDragLintStructureForm.RescanUnitClick(Sender: TObject);
begin
  try
    if FCurrentFile = '' then Exit;
    SetDragLintNote('Rescanning ' + ExtractFileName(FCurrentFile) + '...');
    if not EnqueueReindexThenRelint('Rescan ' + ExtractFileName(FCurrentFile)) then
      DLT('structure', 'Rescan: no active project/DB -- re-lint only');
  except
    on E: Exception do DLT('structure', 'RescanUnitClick failed: ' + E.ClassName + ': ' + E.Message);
  end;
end;

{ ---- v0.88 AutoFix: right-click Fix it / Fix all ---- }

{ Fetch (once, then cache) the set of rule-ids the CLI reports as having a
  registered quick-fix. We ask the same exe every other spawn site uses:
  "drag-lint rules --json" emits a top-level "rules" array whose objects each
  carry an "id" string and a "fixable" boolean. Rule-ids are stored lower-cased
  so membership tests are case-insensitive. Any spawn/parse failure leaves
  FFixableRules an EMPTY (non-nil) list -- the popup then simply never offers
  'Fix it', which is the safe degradation. }
{ IDE-MAINTHREAD-CLI: asks once, off the main thread; RefreshForFile starts it, so the
  answer is in by the time the first menu opens. Until then no rule counts as fixable. }
procedure TDragLintStructureForm.EnsureFixableRules;
begin
  if FFixableRules <> nil then Exit;
  FFixableRules:= TStringList.Create;
  FFixableRules.CaseSensitive:= False;
  FFixableRules.Duplicates   := dupIgnore;
  FFixableRules.Sorted       := True;
  FOptInFixRules:= TStringList.Create;
  FOptInFixRules.CaseSensitive:= False;
  FOptInFixRules.Duplicates   := dupIgnore;
  FOptInFixRules.Sorted       := True;
  FRulesRun:= TCliRunSlot.Create;
  FRulesRun.Start(Format('"%s" rules --json', [ResolveExePath]), RULES_LIST_STALL_MS, ShowFixableRules);
end;

procedure TDragLintStructureForm.ShowFixableRules(AExitCode: Integer; const AOutput: string);
var
  Root   : TJSONObject ;
  Arr    : TJSONArray  ;
  V      : TJSONValue  ;
  Obj    : TJSONObject ;
  IdV    : TJSONValue  ;
  FixV   : TJSONValue  ;
  OptV   : TJSONValue  ;
begin
  try
    if (AExitCode <> 0) or (AOutput = '') then
    begin
      DLT('autofix', Format('rules --json failed (exit=%d, len=%d)', [AExitCode, Length(AOutput)]));
      Exit;
    end;
    Root:= TJSONObject.ParseJSONValue(AOutput) as TJSONObject;
    if Root = nil then
    begin
      DLT('autofix', 'rules --json: not a JSON object');
      Exit;
    end;
    try
      Arr:= Root.GetValue('rules') as TJSONArray;
      if Arr = nil then Exit;
      for V in Arr do
      begin
        Obj:= V as TJSONObject;
        if Obj = nil then Continue;
        FixV:= Obj.GetValue('fixable');
        IdV := Obj.GetValue('id'     );
        { fix_opt_in: a naming fix the engine applies only when the config opts it
          in. Counting those offered 'Fix all in unit (78)' on ORM3 BASICS.PAS and
          then fixed nothing (2026-10-13). An engine without the field reads False. }
        OptV:= Obj.GetValue('fix_opt_in');
        if (OptV is TJSONBool) and TJSONBool(OptV).AsBoolean then
        begin
          if IdV <> nil then FOptInFixRules.Add(LowerCase(IdV.Value));
          Continue;
        end;
        if (FixV is TJSONBool) and TJSONBool(FixV).AsBoolean and (IdV <> nil) then
          FFixableRules.Add(LowerCase(IdV.Value));
      end;
      DLT('autofix', Format('fixable rules cached: %d', [FFixableRules.Count]));
    finally
      Root.Free;
    end;
  except
    on E: Exception do
      DLT('autofix', 'ShowFixableRules failed: ' + E.ClassName + ': ' + E.Message);
  end;
end; // procedure

{ The 'Diagnostics (N)' root is the node we cached in BuildTree: top-level
  (Parent = nil), Data = nil. Identity against FRootDiag is the primary test;
  the caption/shape check is a belt-and-braces fallback should the reference go
  stale. Code Elements' root also has Data = nil, so we must not treat it as the
  diagnostics root -- the FRootDiag identity check keeps them apart. }
function TDragLintStructureForm.NodeIsDiagnosticsRoot(ANode: TTreeNode): Boolean;
begin
  Result:= (ANode <> nil) and (ANode = FRootDiag)
       and (ANode.Parent = nil) and (ANode.Data = nil);
end;

{ A fixable finding node hangs off the Diagnostics root, carries per-finding
  node data (Data <> nil) whose Code is a rule-id in the cached fixable set. }
function TDragLintStructureForm.NodeIsFixableFinding(ANode: TTreeNode): Boolean;
var
  ND: TStructureNodeData;
begin
  Result:= False;
  if (ANode = nil) or (ANode.Data = nil) then Exit;
  if ANode.Parent <> FRootDiag then Exit; { only diagnostics children are findings }
  ND:= TStructureNodeData(ANode.Data);
  if ND.Code = '' then Exit;
  { unused-unit-in-uses is fixed by the compiler-verified uses-fix verb, not
    by `lint --fix`, so it is not in the engine's fixable set. Offered when
    the finding names a unit and there is a project + index to verify in. }
  if SameText(ND.Code, CUnusedUnitRule) then
  begin
    var OfferProj, OfferWhy: string;
    Exit((UnusedUnitOfNode(ANode) <> '') and (ActiveProjectWriteDb(OfferProj, OfferWhy) <> ''));
  end;
  { E18 T15b: circular-uses is fixed by `cycles --fix` (two cycle items, not 'Fix it'); it needs
    the active project and its own write index, as uses-fix does }
  if SameText(ND.Code, CCircularUsesRule) then
  begin
    var CycProj, CycWhy: string;
    Exit(ActiveProjectWriteDb(CycProj, CycWhy) <> '');
  end;
  EnsureFixableRules;
  Result:= (FFixableRules <> nil) and (FFixableRules.IndexOf(LowerCase(ND.Code)) >= 0);
  { a naming rename finds every use through the index, so it needs one }
  if (not Result) and (FOptInFixRules <> nil) and (FOptInFixRules.IndexOf(LowerCase(ND.Code)) >= 0) then
    Result:= ResolveDbForFile <> '';
end;

{ The unit an unused-unit-in-uses row names, read from its finding's message. }
function TDragLintStructureForm.UnusedUnitOfNode(ANode: TTreeNode): string;
var
  ND: TStructureNodeData;
begin
  Result:= '';
  if (ANode = nil) or (ANode.Data = nil) then Exit;
  ND:= TStructureNodeData(ANode.Data);
  if (ND.DiagIndex < 0) or (ND.DiagIndex > High(FDiags)) then Exit;
  Result:= UnusedUnitFromMessage(FDiags[ND.DiagIndex].Message);
end;

{ Enable exactly the item(s) that apply to the clicked/selected node:
  - Diagnostics root or row -> 'Copy'; 'Fix all in unit (N)' when N > 0
                               findings have a registered fix.
  - Diagnostics root        -> 'Fix all in project', and the two cycle items for the open unit.
  - fixable finding         -> 'Fix it'.
  - an active file          -> 'Rescan this unit'.
  Everything else is disabled (nav items are untouched). }
procedure TDragLintStructureForm.PopupPopup(Sender: TObject);
var
  Node     : TTreeNode;
  IsRoot   : Boolean  ;
  IsFinding: Boolean  ;
  InDiags  : Boolean  ;
  FixCount : Integer  ;
begin
  Node     := FTree.Selected;
  IsRoot   := NodeIsDiagnosticsRoot(Node);
  IsFinding:= NodeIsFixableFinding (Node);
  InDiags  := IsRoot or ((Node <> nil) and (Node.Parent = FRootDiag) and (FRootDiag <> nil));
  { 'Fix all in unit' is offered only when there is something to fix, and says
    how much (owner ask 2026-10-13: it was always enabled and ran ~10 s to fix
    nothing). Available from any Diagnostics row, not only the root. }
  FixCount:= 0;
  if InDiags then
  begin
    EnsureFixableRules;
    if FFixableRules <> nil then FixCount:= CountFixableDiags(FDiags, FFixableRules.ToStringArray);
    { the opt-in naming rules too, gated on an index exactly as Fix it is
      (NodeIsFixableFinding): Fix all sends --fix-naming after a confirm }
    if (FOptInFixRules <> nil) and (FOptInFixRules.Count > 0) and (ResolveDbForFile <> '') then
      Inc(FixCount, CountFixableDiags(FDiags, FOptInFixRules.ToStringArray));
  end;
  FItemFixIt     .Enabled:= IsFinding;
  { E18 T15b: a circular-uses finding gets the two cycle items instead of 'Fix it' }
  var IsCycle: Boolean:= IsFinding and NodeIsCycleFinding(Node);
  FItemFixIt     .Visible:= not IsCycle;
  { 2.13: the root carries them too, for a run in which circular-uses is off }
  var OffersFix: Boolean:= NodeOffersCycleFix(Node);
  FItemCycleSep  .Visible:= OffersFix;
  FItemCycleDry  .Visible:= OffersFix;
  FItemCycleApply.Visible:= OffersFix;
  FItemCycleDry  .Enabled:= OffersFix;
  FItemCycleApply.Enabled:= OffersFix;
  FItemFixUnit   .Enabled:= InDiags and (FixCount > 0);
  FItemFixUnit   .Caption:= if FixCount > 0 then Format('Fix all in &unit (%d)', [FixCount]) else 'Fix all in &unit';
  FItemFixProject.Enabled:= IsRoot   ;
  FItemCopySel   .Enabled:= InDiags and (Length(FDiags) > 0);
  FItemRescan    .Enabled:= FCurrentFile <> '';
  FItemDocIt     .Enabled:= NodeIsDocumentable(Node); { v0.90 AutoDocument: symbol node with a qname }
  { ADF T10: file-/project-scoped batch actions are node-independent -- only
    gated on there being an active file / active project to run against. }
  FItemDocUnit   .Enabled:= FCurrentFile <> '';
  FItemDocProject.Enabled:= GetActiveProjectFilePath <> '';
  FItemEnumHelper.Enabled:= NodeIsEnumHelperTarget(Node); { Task 8: skEnum/skEnumValue node, no existing helper }
  FItemAllow     .Enabled:= NodeIsAllowableFinding(Node);
end;

{ Defined beside RunFixJob, below. }
procedure EnqueueRenamePreviewJob(const AFilePath, ATitle, APreviewCmd, AApplyCmd, AProject: string; ATimeoutMs: Integer); forward;

{ 'Fix it' -- apply the single fixable finding under the cursor:
  drag-lint lint --file <FCurrentFile> --fix --fix-line <L> --fix-rule <id> --apply
  On exit 0, reload the buffer + refresh the tree; otherwise log and do nothing.
  A naming rule runs the same command without --apply first
  (EnqueueRenamePreviewJob): a unit several projects own is confirmed first. }
procedure TDragLintStructureForm.FixItClick(Sender: TObject);
const
  CFixItTimeoutMs   = 60000;
  { uses-fix shadow-compiles the unit once for a baseline and once per try;
    ORM3's BASICS.PAS measured ~50 s for one unit }
  CUsesFixTimeoutMs = 300000;
var
  ND      : TStructureNodeData;
  UnitName: string;
begin
  try
    if not NodeIsFixableFinding(FTree.Selected) then Exit;
    ND:= TStructureNodeData(FTree.Selected.Data);
    if FCurrentFile = '' then Exit;
    { E18 T15b: 'Fix it' is hidden on a circular-uses node; a stray click is the dry run }
    if SameText(ND.Code, CCircularUsesRule) then
    begin
      RunCycleFix(False);
      Exit;
    end;
    if SameText(ND.Code, CUnusedUnitRule) then
    begin
      { Owner ask 2026-10-13: decide whether the unit can go entirely or must
        move to the implementation section. uses-fix answers by COMPILING:
        remove when nothing needs it and it has no initialization section,
        else move when only the implementation needs it, else leave it. }
      UnitName:= UnusedUnitOfNode(FTree.Selected);
      { The ACTIVE project's own manifest DB, never GLastProjectDb (the last
        project OPENED): uses-fix --apply reindexes the --db it is handed, so a
        mispaired DB is overwritten with this closure (2026-10-16). }
      var FixProj, FixWhy: string;
      var FixDb: string:= ActiveProjectWriteDb(FixProj, FixWhy);
      if FixDb = '' then
      begin
        DLT('uses-fix', 'NOT run: ' + FixWhy);
        Exit;
      end;
      RunFixJob('Fix unused unit ' + UnitName,
        Format('"%s" uses-fix "%s" --project "%s" --db "%s" --platform %s --remove-unused --only "%s" --apply --format json',
          [ResolveExePath, FCurrentFile, FixProj, FixDb,
           LowerCase(GetActivePlatformForLibrary), UnitName]),
        CUsesFixTimeoutMs, UnitName);
      Exit;
    end;
    if SameText(ND.Code, CRedundantCastRule) or FixRuleNeedsProject(ND.Code) then
    begin
      { builds the project before and after and rolls back on an error, so the uses-fix time limit, not 60 s }
      var CastProj, CastWhy: string;
      var CastDb: string:= ActiveProjectWriteDb(CastProj, CastWhy);
      if CastDb = '' then
      begin
        DLT('autofix', ND.Code + ' NOT run: ' + CastWhy);
        { the with rules run unwith (compile gate): say why nothing happened instead of staying silent }
        var Blocked: string:= FixBlockedReason(ND.Code, CastProj);
        if FixRuleNeedsProject(ND.Code) then IdeShowMessage(if Blocked <> '' then Blocked else 'drag-lint: ' + CastWhy);
        Exit;
      end;
      RunFixJob(Format('Fix %s line %d', [ND.Code, ND.Line]),
        Format('"%s" lint --file "%s" --fix --fix-line %d --fix-rule "%s" --project "%s" --db "%s" --platform %s --apply',
          [ResolveExePath, FCurrentFile, ND.Line, ND.Code, CastProj, CastDb, LowerCase(GetActivePlatformForLibrary)]),
        CUsesFixTimeoutMs);
      Exit;
    end;
    { --db: a naming fix renames every use the index knows about, and the
      store-backed fixes (doc-drift, missing-doc) need it too }
    var Db: string:= ResolveDbForFile;
    var Cmd: string:= Format('"%s" lint --file "%s" --fix --fix-line %d --fix-rule "%s"',
        [ResolveExePath, FCurrentFile, ND.Line, ND.Code])
        + (if Db <> '' then Format(' --db "%s"', [Db]) else '');
    { a naming rename may span several projects: preview, then confirm }
    if IsNamingFixRule(ND.Code) then
      EnqueueRenamePreviewJob(FCurrentFile, Format('Fix %s line %d', [ND.Code, ND.Line]), Cmd, Cmd + ' --apply', '', CFixItTimeoutMs)
    else RunFixJob(Format('Fix %s line %d', [ND.Code, ND.Line]), Cmd + ' --apply', CFixItTimeoutMs);
  except
    on E: Exception do DLT('autofix', 'FixItClick failed: ' + E.ClassName + ': ' + E.Message);
  end;
end; // procedure

{ Post one line to the IDE Messages pane -- the surface every Delphi user
  already watches, so an autofix result is seen even with the dock hidden. }
procedure PostIdeMessage(const AText: string);
var
  Svc: IOTAMessageServices;
begin
  try
    if Supports(BorlandIDEServices, IOTAMessageServices, Svc) then Svc.AddTitleMessage(AText);
  except
    on E: Exception do DLT('autofix', 'PostIdeMessage failed: ' + E.ClassName + ': ' + E.Message);
  end;
end;

{ One autofix run, on the JOB QUEUE rather than the UI thread (owner report
  2026-10-13: Fix all took 10+ s with no sign of life, and afterwards gave no
  sign of what it had done). The status bar shows the job while it runs; on
  completion the engine's 'autofix:' summary goes to the status bar AND the
  Messages pane. When edits were applied the buffer is reloaded and the
  project reindexed, and the re-lint that follows refreshes the panel.

  OnDone deliberately captures no Self: the panel can be closed while the job
  runs, and a closure over a freed form is an AV in the IDE message loop. }
procedure TDragLintStructureForm.ShowActionNote(const AFile, ANote: string);
begin
  FActionNote    := FormatDateTime('hh:nn', Now) + ' ' + ANote;
  FActionNoteFile:= AFile;
  if (FRootDiag <> nil) and SameText(AFile, FCurrentFile) then
    FRootDiag.Text:= FDiagCaption + '  --  ' + FActionNote;
end;

{ Put a fix result on every live panel showing AFile -- the panel the user is
  looking at, which the status strip and the Messages pane are not (owner
  report 2026-10-13: "nothing was reported back"). }
procedure ShowFixResultInPanels(const AFile, ANote: string);
begin
  if GLiveStructureForms = nil then Exit;
  for var F: TDragLintStructureForm in GLiveStructureForms do
    try
      F.ShowActionNote(AFile, ANote);
    except
      on E: Exception do DLT('autofix', 'ShowActionNote failed: ' + E.ClassName + ': ' + E.Message);
    end;
end;
{ What the note of a failed run must add: the run wrote files before it failed. '' otherwise. }
function WrittenAnyway(AExit: Integer; const APlan: TReloadPlan): string;
begin
  Result:= if (AExit <> 0) and APlan.Any then ' -- files were changed on disk before it failed' else '';
  if Length(APlan.Keep) > 0 then Result:= Result + ' -- ' + KeptNote(APlan.Keep);
end;

{ The first non-blank line of a failed run's output -- usually the engine's
  own ERROR line, which says more than an exit code does. }
function FirstOutputLine(const AOutput: string): string;
begin
  Result:= '';
  for var Line: string in AOutput.Split([#13#10, #10]) do
    if (Line.Trim <> '') and not Line.Trim.StartsWith('(loaded defaults') then Exit(Line.Trim);
end;

const
  CLogExcerptChars = 400; { enough of a failed run's output to diagnose it in the log }

{ True, with a note, when a Fix it / Fix all job is still queued or running: a
  second fix would plan against files the first is rewriting (owner
  2026-10-16: "so users won't try to do other changes in parallel"). }
function RefusedWhileFixRuns(const ATitle: string): Boolean;
begin
  Result:= JobQueueBusy;
  if not Result then Exit;
  SetDragLintNote(ATitle + ': not run -- another fix is still running; wait for it to finish');
  PostIdeMessage('drag-lint: ' + ATitle + ': not run -- another fix is still running; wait for it to finish.');
end;

{ A Busy job for a run that rewrites AFilePath, or nil, with the refusal reported, when
  the unit has unsaved edits (the reload would lose them) or a fix is running. }
function NewFileRewriteJob(const AFilePath, ATitle, ACoalesceKey, ACmd: string; ATimeoutMs: Integer): TDragLintJob;
begin
  Result:= nil;
  if BufferIsModified(AFilePath) then
  begin
    SetDragLintNote(ATitle + ': not run -- save the unit first (a fix rewrites the file on disk and reloads it)');
    PostIdeMessage('drag-lint: ' + ATitle + ': not run -- the unit has unsaved changes; save it first.');
    Exit;
  end;
  if RefusedWhileFixRuns(ATitle) then Exit;
  Result:= TDragLintJob.Create;
  Result.Kind       := jkGeneric;
  Result.Busy       := True; { wait cursor until OnDone; no second fix meanwhile }
  Result.Title      := ATitle;
  Result.CoalesceKey:= ACoalesceKey;
  Result.CmdLine    := ACmd;
  Result.TimeoutMs  := ATimeoutMs;
  Result.Streaming  := False;
end;

{ The body of RunFixJob, standalone so a rename preview's OnDone -- which must
  not capture a form -- can queue the --apply run for AFilePath. }
procedure EnqueueFixJob(const AFilePath, ATitle, ACmd: string; ATimeoutMs: Integer; const AUsesUnit: string);
var
  Job     : TDragLintJob;
  FilePath: string;
  Title   : string;
  UsesUnit: string; { a local, so the OnDone closure captures a copy }
begin
  FilePath:= AFilePath;
  UsesUnit:= AUsesUnit;
  Title   := ATitle + ' -- ' + ExtractFileName(FilePath);
  Job:= NewFileRewriteJob(FilePath, Title, 'autofix:' + LowerCase(FilePath) + ':' + ATitle, ACmd, ATimeoutMs);
  if Job = nil then Exit;
  var Before: TDiskStamps:= OpenFileStamps([FilePath]);
  Job.OnDone:=
    procedure(AExit: Integer; AOutput: string)
    var
      Summary: string;
      Plan   : TReloadPlan;
    begin
      try
        { before the exit code is looked at: a run that failed may have written }
        Plan:= ReloadAfterRun(Before);
        Summary:= if UsesUnit <> '' then UsesFixSummary(AOutput, UsesUnit) else AutofixSummary(AOutput);
        DLT('autofix', Format('%s -> exit=%d summary=[%s]', [Title, AExit, Summary]));
        if AExit <> 0 then
        begin
          DLT('autofix', Title + ' non-zero exit; output: ' + Copy(AOutput, 1, CLogExcerptChars));
          Summary:= Format('FAILED (exit %d): %s', [AExit, FirstOutputLine(AOutput)]);
        end
        else if Summary = '' then Summary:= 'finished, but the engine printed no autofix summary';
        var OptOut: string:= AutofixOptOutRules(AOutput);
        if (AExit = 0) and (OptOut <> '') then
          Summary:= Summary + ' -- naming fixes not opted in: ' + OptOut + ' (add them to "autofix" in drag-lint-lint.json)';
        var Extra: string:= WrittenAnyway(AExit, Plan);
        ShowFixResultInPanels(FilePath, Title + ': ' + Summary + Extra);
        SetDragLintNote(Title + ': ' + Summary + Extra);
        PostIdeMessage('drag-lint: ' + Title + ': ' + Summary + Extra);
        { a rename refused AFTER other fixes on the line were written leaves the
          refusal as the summary, but the file on disk has still changed }
        if Plan.Any or ((AExit = 0) and (AutofixApplied(Summary) or ((UsesUnit = '') and AutofixAppliedInOutput(AOutput)))) then
          EnqueueReindexThenRelint('');
      except
        on E: Exception do DLT('autofix', 'fix job OnDone failed: ' + E.ClassName + ': ' + E.Message);
      end;
    end;
  SetDragLintNote(Title + '...');
  JobQueue.Enqueue(Job);
end;

{ IDE-MAINTHREAD-CLI: a menu verb that rewrites AFilePath (allow, document,
  create-enum-helper) as a Busy job, off the main thread, in line with every other
  writer and refused like them while the unit has unsaved edits, which the reload
  would otherwise lose. Reports the engine's answer, a refusal included, where the
  fix jobs report theirs. Captures no form. }
procedure EnqueueVerbJob(const AFilePath, ATitle, ACmd: string; ATimeoutMs: Integer);
var
  Job     : TDragLintJob;
  FilePath: string;
  Title   : string;
begin
  FilePath:= AFilePath;
  Title   := ATitle + ' -- ' + ExtractFileName(FilePath);
  Job:= NewFileRewriteJob(FilePath, Title, 'verb:' + LowerCase(FilePath) + ':' + ATitle, ACmd, ATimeoutMs);
  if Job = nil then Exit;
  var Before: TDiskStamps:= OpenFileStamps([FilePath]);
  Job.OnDone:=
    procedure(AExit: Integer; AOutput: string)
    var
      Summary: string;
      Plan   : TReloadPlan;
    begin
      try
        Plan:= ReloadAfterRun(Before);
        DLT('verbjob', Format('%s -> exit=%d', [Title, AExit]));
        if AExit = 0 then Summary:= 'done'
        else
        begin
          DLT('verbjob', Title + ' non-zero exit; output: ' + Copy(AOutput, 1, CLogExcerptChars));
          Summary:= Format('FAILED (exit %d): %s', [AExit, FirstOutputLine(AOutput)]);
        end;
        Summary:= Summary + WrittenAnyway(AExit, Plan);
        SetDragLintNote(Title + ': ' + Summary);
        PostIdeMessage('drag-lint: ' + Title + ': ' + Summary);
        if (AExit = 0) or Plan.Any then EnqueueReindexThenRelint('');
      except
        on E: Exception do DLT('verbjob', 'verb job OnDone failed: ' + E.ClassName + ': ' + E.Message);
      end;
    end;
  SetDragLintNote(Title + '...');
  JobQueue.Enqueue(Job);
end;

{ A naming fix in a unit several project indexes own renames it in all of them
  (spec 2026-10-13-multi-project-rename, criteria 16-19). So it runs twice: this
  PREVIEW (APreviewCmd, the fix without --apply) writes nothing; its OnDone then
    - shows a refusal on the Diagnostics root row and stops (criterion 18);
    - for 2+ owners, unknown ownership, or any 'rename-unindexed:' project
      (even with one indexed owner, owner decision 2026-10-14) asks first, and
      queues AApplyCmd only on Yes -- No writes nothing (criteria 16, 17, 19);
    - for one owner queues AApplyCmd at once, as before -- unless the preview
      printed 'rename-local: N' (Fix all, --fix-naming), which is confirmed as
      'Rename N identifier(s) in AProject?' first.
  Every rename confirm defaults to No. OnDone runs on the main thread (TDragLintJobQueue posts it with TThread.Queue),
  so the dialog is modal over the IDE; like EnqueueFixJob it captures no form. }
procedure EnqueueRenamePreviewJob(const AFilePath, ATitle, APreviewCmd, AApplyCmd, AProject: string; ATimeoutMs: Integer);
var
  Job     : TDragLintJob;
  FilePath: string;
  Title   : string;
  ApplyCmd: string;
begin
  FilePath:= AFilePath;
  ApplyCmd:= AApplyCmd;
  Title   := ATitle + ' -- ' + ExtractFileName(FilePath);
  if BufferIsModified(FilePath) then
  begin
    SetDragLintNote(Title + ': not run -- save the unit first (a fix rewrites the file on disk and reloads it)');
    PostIdeMessage('drag-lint: ' + Title + ': not run -- the unit has unsaved changes; save it first.');
    Exit;
  end;
  if RefusedWhileFixRuns(Title) then Exit;
  Job:= TDragLintJob.Create;
  Job.Kind       := jkGeneric;
  Job.Busy       := True; { released before OnDone, so the confirm dialog has a normal cursor }
  Job.Title      := Title + ' (preview)';
  Job.CoalesceKey:= 'autofix-preview:' + LowerCase(FilePath) + ':' + ATitle;
  Job.CmdLine    := APreviewCmd;
  Job.TimeoutMs  := ATimeoutMs;
  Job.Streaming  := False;
  Job.OnDone:=
    procedure(AExit: Integer; AOutput: string)
    var
      Preview: TRenamePreview;
      Note   : string;
    begin
      try
        Preview:= ParseRenamePreview(AOutput);
        DLT('autofix', Format('%s preview -> exit=%d owners=%d of %d refused=[%s]',
          [Title, AExit, Preview.OwnerCount, Preview.Probed, Preview.Refused]));
        Note:= '';
        if AExit <> 0 then
        begin
          DLT('autofix', Title + ' preview non-zero exit; output: ' + Copy(AOutput, 1, CLogExcerptChars));
          Note:= Format('FAILED (exit %d): %s -- nothing written', [AExit, FirstOutputLine(AOutput)]);
        end
        else
          case RenamePreviewAction(Preview) of
            rpaRefuse : Note:= 'rename refused -- ' + Preview.Refused;
            rpaConfirm, rpaConfirmLocal:
              if IdeMessageDlg(
                   if RenamePreviewAction(Preview) = rpaConfirm
                     then RenameConfirmText(ExtractFileName(FilePath), Preview.OldName, Preview.NewName, Preview)
                     else RenameLocalConfirmText(AProject, Preview),
                   mtConfirmation, [mbYes, mbNo], 0, mbNo) = mrYes then EnqueueFixJob(FilePath, ATitle, ApplyCmd, RenameApplyTimeoutMs(Preview, ATimeoutMs), '')
              else Note:= 'cancelled -- nothing written';
            rpaApply  : EnqueueFixJob(FilePath, ATitle, ApplyCmd, RenameApplyTimeoutMs(Preview, ATimeoutMs), '');
          end; // case
        if Note = '' then Exit;
        ShowFixResultInPanels(FilePath, Title + ': ' + Note);
        SetDragLintNote(Title + ': ' + Note);
        PostIdeMessage('drag-lint: ' + Title + ': ' + Note);
      except
        on E: Exception do DLT('autofix', 'rename preview OnDone failed: ' + E.ClassName + ': ' + E.Message);
      end;
    end;
  SetDragLintNote(Title + ' (preview)...');
  JobQueue.Enqueue(Job);
end;

procedure TDragLintStructureForm.RunFixJob(const ATitle, ACmd: string; ATimeoutMs: Integer; const AUsesUnit: string);
begin
  EnqueueFixJob(FCurrentFile, ATitle, ACmd, ATimeoutMs, AUsesUnit);
end;

{ ---- E18 T15b: "Fix this cycle" on a circular-uses finding ---- }

{ Re-read the diagnostics of every live panel -- after a cycle fix wrote several units. Reaches
  the panels through GLiveStructureForms only, never a captured form (see EnqueueFixJob). }
procedure RefreshDiagnosticsInPanels;
begin
  if GLiveStructureForms = nil then Exit;
  for var F: TDragLintStructureForm in GLiveStructureForms do
    try
      F.RefreshDiagnosticsOnly;
    except
      on E: Exception do DLT('cyclefix', 'RefreshDiagnosticsOnly failed: ' + E.ClassName + ': ' + E.Message);
    end;
end;

{ The note a finished cycle-fix job leaves: CycleFixSummary, or the first output line when the
  engine printed no cycle-fix/1 document (a crash, a usage error). }
function CycleFixNote(AExit: Integer; const AOutput: string): string;
begin
  Result:= CycleFixSummary(AOutput);
  if (AExit <> 0) and SameText(Result, CycleFixSummary('')) then
    Result:= Format('FAILED (exit %d): %s', [AExit, FirstOutputLine(AOutput)]);
end;

{ Show ANote for AFilePath on the panels, the status strip and the Messages pane. }
procedure ReportCycleFix(const AFilePath, ATitle, ANote: string);
begin
  ShowFixResultInPanels(AFilePath, ATitle + ': ' + ANote);
  SetDragLintNote(ATitle + ': ' + ANote);
  PostIdeMessage('drag-lint: ' + ATitle + ': ' + ANote);
end;

{ The --apply run. Whatever its exit code, every file that changed on disk is reloaded: the engine ends with 1
  when the fix is written but not verified, and a tab that kept the old text undid the fix on the next save
  (1.69.1). ATargets = the dry run's files; they are compared with the disk, so the files of a run that was
  killed without a document are found too. Then the panels re-read their diagnostics and the project is
  re-linted. OnDone captures no form. }
procedure EnqueueCycleFixApply(const AFilePath, ATitle, AApplyCmd: string; const ATargets: TArray<string>);
var
  Job     : TDragLintJob;
  FilePath: string;
  Title   : string;
begin
  FilePath:= AFilePath;
  Title   := ATitle;
  if RefusedWhileFixRuns(Title) then Exit;
  Job:= TDragLintJob.Create;
  Job.Kind       := jkGeneric;
  Job.Busy       := True;
  Job.Title      := Title;
  var Before: TDiskStamps:= OpenFileStamps(ATargets);
  Job.CoalesceKey:= 'cyclefix-apply:' + LowerCase(FilePath);
  Job.CmdLine    := AApplyCmd;
  Job.TimeoutMs  := CYCLE_FIX_TIMEOUT_MS; { DragLint.Plugin.CycleFix: none (owner ruling, lane X-BT); Cancel stops it }
  Job.CancelGraceMs:= CYCLE_FIX_CANCEL_GRACE_MS; { Cancel asks the engine to stand down (roll back), kills only after this }
  Job.Streaming  := False;
  Job.OnDone:=
    procedure(AExit: Integer; AOutput: string)
    begin
      try
        var Plan: TReloadPlan:= ReloadAfterRun(Before, CycleFixWrittenFiles(AOutput));
        var Note: string:= CycleFixNote(AExit, AOutput);
        if Length(Plan.Keep) > 0 then Note:= Note + ' -- ' + KeptNote(Plan.Keep);
        DLT('cyclefix', Format('%s -> exit=%d note=[%s]', [Title, AExit, Note]));
        ReportCycleFix(FilePath, Title, Note);
        if (AExit <> 0) and not Plan.Any then Exit;
        RefreshDiagnosticsInPanels;
        EnqueueReindexThenRelint('');
      except
        on E: Exception do DLT('cyclefix', 'apply OnDone failed: ' + E.ClassName + ': ' + E.Message);
      end;
    end;
  SetDragLintNote(Title + '...');
  JobQueue.Enqueue(Job);
end;

{ The dry run (writes nothing; runs the baseline build). AApply: its document then builds the
  confirm dialog -- shown only when CycleFixCanApply; a refusal (dirty baseline, a recipe refusal)
  is reported instead, with no dialog -- and Yes queues ADryCmd + ' --apply'. Every edited unit
  must be saved first: the apply rewrites them on disk and reloads the buffers. }
procedure EnqueueCycleFixJob(const AFilePath, ATitle, ADryCmd: string; AApply: Boolean);
var
  Job     : TDragLintJob;
  FilePath: string;
  Title   : string;
  DryCmd  : string;
  Apply   : Boolean;
begin
  FilePath:= AFilePath;
  Title   := ATitle;
  DryCmd  := ADryCmd;
  Apply   := AApply;
  if RefusedWhileFixRuns(Title) then Exit;
  Job:= TDragLintJob.Create;
  Job.Kind       := jkGeneric;
  Job.Busy       := True; { released before OnDone, so the confirm dialog has a normal cursor }
  Job.Title      := Title + (if Apply then ' (dry run first)' else '');
  Job.CoalesceKey:= 'cyclefix-dry:' + LowerCase(FilePath);
  Job.CmdLine    := DryCmd;
  Job.TimeoutMs  := CYCLE_FIX_TIMEOUT_MS; { DragLint.Plugin.CycleFix: none (owner ruling, lane X-BT); Cancel stops it }
  Job.CancelGraceMs:= CYCLE_FIX_CANCEL_GRACE_MS; { Cancel asks the engine to stand down (roll back), kills only after this }
  Job.Streaming  := False;
  Job.OnDone:=
    procedure(AExit: Integer; AOutput: string)
    begin
      try
        var Note: string:= CycleFixNote(AExit, AOutput);
        DLT('cyclefix', Format('%s dry run -> exit=%d note=[%s]', [Title, AExit, Note]));
        if (not Apply) or not CycleFixCanApply(AOutput) then
        begin
          ReportCycleFix(FilePath, Title, Note);
          Exit;
        end;
        var Unsaved: string:= FirstUnsaved(CycleFixTargetFiles(AOutput), BufferIsModified);
        if Unsaved <> '' then
        begin
          ReportCycleFix(FilePath, Title, 'not run -- ' + ExtractFileName(Unsaved) +
            ' has unsaved changes; save it first (the fix rewrites it on disk and reloads it)');
          Exit;
        end;
        if IdeMessageDlg(CycleFixConfirmText(AOutput), mtConfirmation, [mbYes, mbNo], 0, mbNo) = mrYes then
          EnqueueCycleFixApply(FilePath, Title, DryCmd + ' --apply', CycleFixTargetFiles(AOutput))
        else ReportCycleFix(FilePath, Title, 'cancelled -- nothing written');
      except
        on E: Exception do DLT('cyclefix', 'dry run OnDone failed: ' + E.ClassName + ': ' + E.Message);
      end;
    end;
  SetDragLintNote(Job.Title + '...');
  JobQueue.Enqueue(Job);
end;

{ A circular-uses finding row (the code alone; NodeIsFixableFinding adds the index gate). }
function TDragLintStructureForm.NodeIsCycleFinding(ANode: TTreeNode): Boolean;
begin
  Result:= (ANode <> nil) and (ANode.Data <> nil) and (ANode.Parent = FRootDiag)
       and SameText(TStructureNodeData(ANode.Data).Code, CCircularUsesRule);
end;

{ A row with "Fix this cycle": a circular-uses finding, or the Diagnostics root of a file (the rule may be off). Both need the
  active project and its own write index. }
function TDragLintStructureForm.NodeOffersCycleFix(ANode: TTreeNode): Boolean;
begin
  var OnRoot: Boolean:= NodeIsDiagnosticsRoot(ANode) and (FCurrentFile <> '');
  if not OffersCycleFix((if NodeIsCycleFinding(ANode) then CCircularUsesRule else ''), OnRoot) then Exit(False);
  var FixProj, FixWhy: string;
  Result:= ActiveProjectWriteDb(FixProj, FixWhy) <> '';
end;

{ `cycles --fix --project <active> --db <its write index> --unit <this unit> --platform <p>
  --format json` -- the dry run; AApply asks to apply it afterwards (EnqueueCycleFixJob). The
  project and DB are the ACTIVE project's own (ActiveProjectWriteDb): --apply re-indexes the DB it
  is handed, so a mispaired one would be overwritten with this closure (as uses-fix, 2026-10-16). }
procedure TDragLintStructureForm.RunCycleFix(AApply: Boolean);
begin
  try
    if not NodeOffersCycleFix(FTree.Selected) then Exit;
    if FCurrentFile = '' then Exit;
    var FixProj, FixWhy: string;
    var FixDb: string:= ActiveProjectWriteDb(FixProj, FixWhy);
    if FixDb = '' then
    begin
      DLT('cyclefix', 'NOT run: ' + FixWhy);
      Exit;
    end;
    var UnitStem: string:= LowerCase(ChangeFileExt(ExtractFileName(FCurrentFile), ''));
    EnqueueCycleFixJob(FCurrentFile, (if AApply then 'Apply cycle fix ' else 'Cycle fix (dry run) ') + UnitStem,
      Format('"%s" cycles --fix --project "%s" --db "%s" --unit "%s" --platform %s --format json',
        [ResolveExePath, FixProj, FixDb, UnitStem, LowerCase(GetActivePlatformForLibrary)]),
      AApply);
  except
    on E: Exception do DLT('cyclefix', 'RunCycleFix failed: ' + E.ClassName + ': ' + E.Message);
  end;
end;

procedure TDragLintStructureForm.CycleFixDryRunClick(Sender: TObject);
begin
  RunCycleFix(False);
end;

procedure TDragLintStructureForm.CycleFixApplyClick(Sender: TObject);
begin
  RunCycleFix(True);
end;

{ Is ACode a naming rule whose fix renames call sites (the engine's fix_opt_in
  set)? Those may span several projects, so they are previewed first. }
function TDragLintStructureForm.IsNamingFixRule(const ACode: string): Boolean;
begin
  EnsureFixableRules;
  Result:= (ACode <> '') and (FOptInFixRules <> nil) and (FOptInFixRules.IndexOf(LowerCase(ACode)) >= 0);
end;

{ An allowable finding node hangs off the Diagnostics root and carries a rule-id.
  Unlike 'Fix it' there is no fixable-rule set to consult: ANY finding can be
  reviewed and accepted -- that is the whole point, and it is how a project gets
  to zero without pretending the remaining findings are not there.

  The two review-marker bookkeeping rules are the exception. Allowing
  review-marker-stale would let a review outlive the code it reviewed, which is
  the single failure the hash exists to prevent; the cure is to allow the REAL
  finding again, which re-hashes its marker. review-marker-unused is cured by
  deleting the marker. The engine refuses both as well -- this predicate only
  greys them out so the refusal is visible before the click. }
function TDragLintStructureForm.NodeIsAllowableFinding(ANode: TTreeNode): Boolean;
var
  ND: TStructureNodeData;
begin
  Result:= False;
  if (ANode = nil) or (ANode.Data = nil) then Exit;
  if ANode.Parent <> FRootDiag then Exit; { only diagnostics children are findings }
  ND:= TStructureNodeData(ANode.Data);
  if ND.Code = '' then Exit;
  if SameText(ND.Code, 'review-marker-stale' ) then Exit;
  if SameText(ND.Code, 'review-marker-unused') then Exit;
  Result:= True;
end;

{ 'Allow this message' -- record that a human read this one finding on this one
  line and accepted it:
    drag-lint allow <file> --fix-line <L> --fix-rule <id> --apply
  The marker text is built by the ENGINE (TReviewMarkers.InsertInto), never here.
  One formatter and one hash rule means the IDE, the CLI and any future editor
  produce byte-identical markers; a second implementation here would drift the
  first time the format changed.

  On exit 0 the buffer is reloaded, the live runner re-lints, and the message
  drops off the Diagnostics list on the next tick. Other findings on the same
  line are untouched -- the marker names one rule. }
procedure TDragLintStructureForm.AllowClick(Sender: TObject);
var
  ND     : TStructureNodeData;
begin
  try
    if not NodeIsAllowableFinding(FTree.Selected) then Exit;
    ND:= TStructureNodeData(FTree.Selected.Data);
    if FCurrentFile = '' then Exit;
    EnqueueVerbJob(FCurrentFile, Format('Allow %s line %d', [ND.Code, ND.Line]),
      Format('"%s" allow "%s" --fix-line %d --fix-rule "%s" --apply', [ResolveExePath, FCurrentFile, ND.Line, ND.Code]),
      ALLOW_STALL_MS);
  except
    on E: Exception do DLT('allow', 'AllowClick failed: ' + E.ClassName + ': ' + E.Message);
  end;
end; // procedure

{ ---- v0.90 AutoDocument: right-click Document it ---- }

{ A documentable node is a symbol node (from the Code Elements root) carrying a
  resolvable qualified name. Diagnostic finding nodes carry Code (a rule-id) and
  QName = ''; symbol nodes carry QName (set in BuildTree) and Code = ''. The
  QName test alone is therefore the discriminator -- only symbol nodes have one. }
function TDragLintStructureForm.NodeIsDocumentable(ANode: TTreeNode): Boolean;
begin
  Result:= (ANode <> nil) and (ANode.Data <> nil)
       and (TStructureNodeData(ANode.Data).QName <> '');
end;

{ 'Document it' -- generate/repair the DocInsight doc-comment for the selected
  symbol via the CLI:
    drag-lint document --qname <q> --db <projDb> --apply
  Unlike the Fix verbs (which take --file), document is qname-driven and resolves
  the declaration through the index, so we pass --db (ResolveDbForFile = the same
  first/highest-priority index DB Find Usages / Fix-all use), NOT --file. The
  --apply write updates the source file (+ a .bak) on disk; on exit 0 we reload
  the buffer so the new comment appears in the editor and the tree refreshes.
  Everything is wrapped in try/except -> DLT so a plugin fault never reaches the
  IDE message loop. }
procedure TDragLintStructureForm.DocumentItClick(Sender: TObject);
var
  ND     : TStructureNodeData;
  Db     : string           ;
begin
  try
    if not NodeIsDocumentable(FTree.Selected) then Exit;
    ND:= TStructureNodeData(FTree.Selected.Data);
    if FCurrentFile = '' then Exit;
    Db:= ResolveDbForFile; { same DB resolver Find Usages / Fix-all use }
    if Db = '' then
    begin
      DLT('autodoc', 'Document it: no index DB for ' + FCurrentFile);
      Exit;
    end;
    EnqueueVerbJob(FCurrentFile, 'Document ' + ND.QName,
      Format('"%s" document --qname "%s" --db "%s" --apply', [ResolveExePath, ND.QName, Db]), DOCUMENT_ONE_STALL_MS);
  except
    on E: Exception do DLT('autodoc', 'DocumentItClick failed: ' + E.ClassName + ': ' + E.Message);
  end;
end; // procedure

{ ---- Task 8 enum-helper: right-click Create helper class ---- }

{ Resolves the enum qname a right-clicked node targets:
  - a skEnum node targets itself (ND.QName is already the enum's qname).
  - a skEnumValue node targets its PARENT enum. The tree is flat (Code
    Elements children are siblings, not nested under their declaring type --
    see BuildTree), so there is no tree-parent link to walk; instead the value's
    own QName carries the enum name as its second-to-last dotted segment (the
    outline emits 'Unit.TEnum.Value' for enum values vs 'Unit.TEnum' for the
    enum itself -- mirrors DRagLint.Parser.Delphi13's QName + '.' + ValName
    emission). Stripping the trailing '.<Value>' segment recovers 'Unit.TEnum'.
  Returns '' for any other node shape (including a malformed QName with no dot,
  which cannot be a nested enum value). }
function TDragLintStructureForm.EnumQNameForNode(ANode: TTreeNode): string;
var
  ND     : TStructureNodeData;
  DotPos : Integer           ;
begin
  Result:= '';
  if (ANode = nil) or (ANode.Data = nil) then Exit;
  ND:= TStructureNodeData(ANode.Data);
  if ND.Kind = skEnum then Exit(ND.QName);
  if ND.Kind = skEnumValue then
  begin
    DotPos:= ND.QName.LastDelimiter('.');
    if DotPos > 0 then Result:= Copy(ND.QName, 1, DotPos - 1);
  end;
end;

{ An enum-helper target is a skEnum node, or a skEnumValue node whose parent
  enum resolves (EnumQNameForNode <> ''), AND that enum has no existing helper
  yet. The existing-helper check shells out to the read-only query verb:
    drag-lint helpers-of <qname> --json --db <projDb>
  which per its own doc-comment exits 0 with an empty "[]" for "no helper
  found" (Task 5 designed the verb this way specifically so callers here don't
  have to distinguish "no helper" from "query failed" by exit code alone --
  we still treat any non-zero exit or unparseable output as "not a target", the
  same safe-degradation the AutoFix EnsureFixableRules cache uses). Unlike
  EnsureFixableRules this is NOT cached: helpers-of is a cheap single-symbol
  lookup (not a whole-rules-catalog fetch), and the answer can change between
  popups as the user runs 'Create helper class' on other enums, so a stale
  cached "no helper" would wrongly re-enable the item. }
function TDragLintStructureForm.NodeIsEnumHelperTarget(ANode: TTreeNode): Boolean;
begin
  { IDE-MAINTHREAD-CLI: this runs each time the menu opens, so it no longer asks
    `helpers-of`, which held the menu up for as long as the engine took. An enum that
    already has a helper keeps the item: the engine refuses that case and makes no
    edit (helper-already-exists), and the job names the refusal. }
  Result:= (EnumQNameForNode(ANode) <> '') and (ResolveDbForFile <> '');
end; // function

{ 'Create helper class' -- generate a Byte-family record helper for the
  targeted enum via the CLI:
    drag-lint create-enum-helper --qname <TEnum> --db <projDb> --apply
  Same --db reasoning as 'Document it' (qname-driven, resolves through the
  index, so --db not --file). --apply writes the source file (+ a .bak) on
  disk; DoCreateEnumHelper exits 0 only when Action=ehaBuilt (a refusal, e.g.
  helper-already-exists or no-impl-section, exits 1 and makes no edit), so the
  same "ExitVal = 0 -> reload" gate DocumentItClick uses is exactly correct
  here too. Wrapped in try/except -> DLT so a plugin fault never reaches the
  IDE message loop. }
procedure TDragLintStructureForm.CreateEnumHelperClick(Sender: TObject);
var
  QName  : string ;
  Db     : string ;
begin
  try
    QName:= EnumQNameForNode(FTree.Selected);
    if QName = '' then Exit;
    if FCurrentFile = '' then Exit;
    Db:= ResolveDbForFile; { same DB resolver Find Usages / Fix-all / Document it use }
    if Db = '' then
    begin
      DLT('enumhelper', 'Create helper class: no index DB for ' + FCurrentFile);
      Exit;
    end;
    EnqueueVerbJob(FCurrentFile, 'Create helper class for ' + QName,
      Format('"%s" create-enum-helper --qname "%s" --db "%s" --apply', [ResolveExePath, QName, Db]), DOCUMENT_ONE_STALL_MS);
  except
    on E: Exception do DLT('enumhelper', 'CreateEnumHelperClick failed: ' + E.ClassName + ': ' + E.Message);
  end;
end; // procedure

{ ---- ADF T10 AutoDocument: right-click Document unit / Document project ---- }

{ Returns the absolute path of the .dproj owning the currently-active project,
  or '' if none is open. Local ToolsAPI-only helper (mirrors the identically
  shaped resolvers in DragLint.Plugin.Editor / DbResolver / LintOptionsFrame --
  each of those keeps its own copy rather than exporting one, since the walk is
  three ToolsAPI calls and self-contained try/except is cheap to duplicate). }
function TDragLintStructureForm.GetActiveProjectFilePath: string;
var
  MS        : IOTAModuleServices;
  ProjGroup : IOTAProjectGroup  ;
  ActiveProj: IOTAProject       ;
begin
  Result:= '';
  try
    if not Supports(BorlandIDEServices, IOTAModuleServices, MS) then Exit;
    if MS = nil then Exit;
    ProjGroup:= MS.MainProjectGroup;
    if ProjGroup = nil then Exit;
    ActiveProj:= ProjGroup.ActiveProject;
    if ActiveProj = nil then Exit;
    Result:= ActiveProj.FileName;
  except
    Result:= '';
  end;
end;

{ 'Document unit' -- generate/repair DocInsight comments for every public decl
  in the ACTIVE EDITOR FILE (not just the one clicked node) via the CLI:
    drag-lint document --unit <FCurrentFile> --db <projDb> --apply
  Same --db reasoning as 'Document it' (document --unit still resolves through
  the index, so it needs --db, not just the file path). --apply writes the
  source file (+ .bak) directly; on exit 0 reload the buffer so the new
  comments appear and the Diagnostics/Code Elements tree refreshes. }
procedure TDragLintStructureForm.DocumentUnitClick(Sender: TObject);
var
  Db     : string ;
begin
  try
    if FCurrentFile = '' then Exit;
    Db:= ResolveDbForFile; { same DB resolver Find Usages / Fix-all / Document it use }
    if Db = '' then
    begin
      DLT('autodoc', 'Document unit: no index DB for ' + FCurrentFile);
      Exit;
    end;
    EnqueueVerbJob(FCurrentFile, 'Document unit',
      Format('"%s" document --unit "%s" --db "%s" --apply', [ResolveExePath, FCurrentFile, Db]), DOCUMENT_UNIT_STALL_MS);
  except
    on E: Exception do DLT('autodoc', 'DocumentUnitClick failed: ' + E.ClassName + ': ' + E.Message);
  end;
end; // procedure

{ 'Document project' -- generate/repair DocInsight comments for every public
  decl across the ACTIVE PROJECT's compile closure via the CLI:
    drag-lint document --project <activeDproj> --db <projDb> --apply
  The project path comes from GetActiveProjectFilePath (the true active .dproj,
  NOT ResolveDbForFile's file-owning-project walk); the --db is still the same
  shared resolver every other spawn site uses. Every open file the run changed is
  reloaded (ReloadAfterRun). }
procedure TDragLintStructureForm.DocumentProjectClick(Sender: TObject);
var
  ProjFile: string ;
  Db      : string ;
begin
  try
    ProjFile:= GetActiveProjectFilePath;
    if ProjFile = '' then
    begin
      DLT('autodoc', 'Document project: no active project');
      Exit;
    end;
    Db:= ResolveDbForFile;
    if Db = '' then
    begin
      DLT('autodoc', 'Document project: no index DB for ' + ProjFile);
      Exit;
    end;
    EnqueueVerbJob(FCurrentFile, 'Document project ' + ExtractFileName(ProjFile),
      Format('"%s" document --project "%s" --db "%s" --apply', [ResolveExePath, ProjFile, Db]), DOCUMENT_PROJECT_STALL_MS);
  except
    on E: Exception do DLT('autodoc', 'DocumentProjectClick failed: ' + E.ClassName + ': ' + E.Message);
  end;
end; // procedure

{ 'Fix all in unit' -- apply every fixable finding in the current file:
  drag-lint lint --file <FCurrentFile> --fix --apply.
  With any naming finding in the unit, previewed first with --fix-naming and always
  confirmed before the --apply run (EnqueueRenamePreviewJob). }
procedure TDragLintStructureForm.FixAllInUnitClick(Sender: TObject);
const
  CFixUnitTimeoutMs = 120000;
begin
  try
    if FCurrentFile = '' then Exit;
    { --db: the naming fixes need the index to find every use, and without it
      the engine neither applies an opted-in one nor says which are opted out. }
    var Db: string:= ResolveDbForFile;
    var Cmd: string:= Format('"%s" lint --file "%s" --fix', [ResolveExePath, FCurrentFile])
        + (if Db <> '' then Format(' --db "%s"', [Db]) else '');
    { any naming finding in the unit may rename across projects: preview first }
    var HasNaming: Boolean:= False;
    for var D: TDragLintDiagnostic in FDiags do
      if IsNamingFixRule(D.Code) then
      begin
        HasNaming:= True;
        Break;
      end;
    { --fix-naming: the naming fixes are consented to here, by the confirm that
      always follows the preview, not by an "autofix" entry in the config }
    var Project: string:= if Db <> '' then ChangeFileExt(ExtractFileName(Db), '')
                          else ChangeFileExt(ExtractFileName(GetActiveProjectFilePath), '');
    if HasNaming then
      EnqueueRenamePreviewJob(FCurrentFile, 'Fix all in unit', Cmd + ' --fix-naming', Cmd + ' --fix-naming --apply', Project, CFixUnitTimeoutMs)
    else RunFixJob('Fix all in unit', Cmd + ' --apply', CFixUnitTimeoutMs);
  except
    on E: Exception do DLT('autofix', 'FixAllInUnitClick failed: ' + E.ClassName + ': ' + E.Message);
  end;
end; // procedure

{ 'Fix all in project' -- apply every fixable finding across the indexed project:
  drag-lint lint-all --db <projDb> --fix --apply, where <projDb> is resolved the
  same way the outline uses (ResolveDbForFile = first/highest-priority index DB).
  Every open file the run changed is reloaded (ReloadAfterRun). }
procedure TDragLintStructureForm.FixAllInProjectClick(Sender: TObject);
const
  CFixProjectTimeoutMs = 600000;
var
  Db: string;
begin
  try
    Db:= ResolveDbForFile;
    if Db = '' then
    begin
      DLT('autofix', 'Fix all in project: no index DB resolved -- aborted');
      SetDragLintNote('Fix all in project: no index DB for this file -- nothing run');
      Exit;
    end;
    RunFixJob('Fix all in project',
      Format('"%s" lint-all --db "%s" --fix --apply', [ResolveExePath, Db]),
      CFixProjectTimeoutMs);
  except
    on E: Exception do DLT('autofix', 'FixAllInProjectClick failed: ' + E.ClassName + ': ' + E.Message);
  end;
end; // procedure

{ ---- public factory ---- }

procedure TDragLintStructureForm.RefreshActive;
begin
  RefreshForFile(GetActiveFilePath);
end;

procedure TDragLintStructureForm.RefreshDiagnosticsOnly;
begin
  if FCurrentFile = '' then
  begin
    FCurrentFile:= GetActiveFilePath;
    if FCurrentFile = '' then Exit;
  end;
  { re-read just the diagnostics (cheap) and rebuild the tree using the already
    cached symbols (BuildTree reads FSyms; no engine shell-out here). }
  FDiags:= Cache.GetForFile(FCurrentFile);
  DLT('structure', Format('RefreshDiagnosticsOnly %s -> %d diag(s)', [ExtractFileName(FCurrentFile), Length(FDiags)]));
  BuildTree(FSearch.Text);
end;

{ v0.42: embedded-in-a-tab factory. The form is created child-style (no border,
  fsNormal) and parented into AParent (a dock-panel TTabSheet), so the same
  tree + refresh logic serves both the standalone window and the dock tab.

  Batch D / Task 9: the constructor wires OnActivate := FormActivate for the
  STANDALONE window (so it self-refreshes when the user alt-tabs back to it).
  That is still a real TForm registered with Screen/Application even once
  embedded (TDragLintStructureForm = class(TForm), reparented rather than a
  true TFrame), so it keeps receiving CM_ACTIVATE whenever the IDE app
  activates -- e.g. on any tab switch, not just a Structure-tab switch. This
  is the one code-level anomaly distinguishing Structure's embed from its
  Search/Usages siblings (neither wires OnActivate), and the leading suspect
  for the dock's host window self-selecting to the front on tab switches. The
  dock's own timer (TDragLintDockFrame.HandleWatchTimer, 400ms) and
  HandlePageChange already drive RefreshActive/RefreshForFile for the
  embedded case, so FormActivate is redundant here -- drop it so the embedded
  instance carries no activation wiring at all. }
function CreateEmbeddedStructure(AOwner: TComponent; AParent: TWinControl): TForm;
var
  F: TDragLintStructureForm;
begin
  F:= TDragLintStructureForm.CreateStructure(AOwner, AParent, HostPPI(AParent));
  F.OnActivate := nil; { v0.96 Batch D Task 9: see comment above -- embedded tab must not react to app-level activation }
  EmbedForm(F, AParent);
  F.RefreshActive;
  Result:= F;
end;

procedure RefreshEmbeddedStructure(AForm: TForm);
begin
  if AForm is TDragLintStructureForm then TDragLintStructureForm(AForm).RefreshActive;
end;

procedure RefreshEmbeddedStructureDiagnostics(AForm: TForm);
begin
  if AForm is TDragLintStructureForm then TDragLintStructureForm(AForm).RefreshDiagnosticsOnly;
end;

procedure ScrollEmbeddedStructureToDiagnostics(AForm: TForm);
begin
  if (AForm is TDragLintStructureForm) and TDragLintStructureForm(AForm).HasDiagnostics then TDragLintStructureForm(AForm).ScrollToDiagnostics;
end;

function SelectEmbeddedStructureDiagnosticForLine(AForm: TForm; ALine: Integer): Boolean;
begin
  Result:= (AForm is TDragLintStructureForm)
           and TDragLintStructureForm(AForm).SelectDiagnosticForLine(ALine);
end;

procedure ShowDragLintStructure;
begin
  if GStructureForm = nil then GStructureForm:= TDragLintStructureForm.CreateStructure(nil);

  if not GStructureForm.Visible then GStructureForm.Show;

  GStructureForm.RefreshForFile(GStructureForm.GetActiveFilePath);
  GStructureForm.BringToFront;
end;

procedure HideDragLintStructure;
begin
  if GStructureForm <> nil then
  begin
    GStructureForm.Hide;
    FreeAndNil(GStructureForm);
  end;
end;

initialization
{ The IDE's wait cursor while a Fix it / Fix all job (Busy) is queued or
  running -- see EnqueueFixJob / EnqueueRenamePreviewJob (owner 2026-10-16). }
GJobQueueBusyHook:=
  procedure(ABusy: Boolean)
  begin
    Screen.Cursor:= if ABusy then crHourGlass else crDefault;
  end;

finalization
  FreeAndNil(GDbProbeRun);
  FreeAndNil(GDbForFileMemo);
GJobQueueBusyHook:= nil;
if JobQueueBusy then Screen.Cursor:= crDefault;
FreeAndNil(GStructureForm);
FreeAndNil(GLiveStructureForms);

end.
