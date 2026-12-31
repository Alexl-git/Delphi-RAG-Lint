unit ConvRules.MainForm;

{ ConvRulesEditor main window -- built entirely in code (no .dfm), plain VCL, no
  DevExpress. This is the v1 core loop:

    Load a conversion.rules file  ->  see its #convert rules in a library list with
    a % complete column  ->  select one to load the 3-column mapping grid (From /
    To-assigned / To-unassigned pool)  ->  assign/unassign properties  ->  Save
    (writes a .bak backup, re-emits canonical DSL, runs convert-validate).

  The property trees behind the grid come from the engine adapter (drag-lint
  proptree). All model edits go through TRuleBook so the DSL file stays the single
  source of truth. Directive tabs + a raw-DSL view expose the full grammar. }

interface

uses
  System.SysUtils
  , System.Classes
  , System.IOUtils
  , System.Generics.Collections
  , Winapi.Windows
  , Winapi.Messages // TMessage, WM_ENTERMENULOOP: message-method signatures
  , Winapi.ActiveX // IDropTarget: a field's type, so INTERFACE-visible
  , Vcl.Forms
  , Vcl.Controls
  , Vcl.StdCtrls
  , Vcl.CheckLst
  , Vcl.ComCtrls
  , Vcl.ExtCtrls
  , Vcl.Grids
  , Vcl.Dialogs
  , Vcl.Menus
  , Vcl.Graphics
  , Vcl.Themes
  , ConvRules.Model  // dl:unit ConvRules.Model accepted -- TRuleBook types a field; BOOK_DEPTH_MIN/MAX/DEFAULT travel with TRuleBook.Depth so the depth combo's 1..10 range cannot drift from the parser's
  , ConvRules.WorkList  // TPasUseRow types the Work list Migrate host (MigrateWorkRows); TWorkRun, the Convert host's WorkListReady parameter
  , ConvRules.Casts
  , ConvRules.CapabilityProbe  // StartupProbeVerdict: the probe's one decision, shared with the Convert tab
  , ConvRules.Engine  // dl:unit ConvRules.Engine accepted -- TEngineAdapter types a field; CAPABILITY_BOOK_DEPTH/PROGRESS_LINES travel with CapabilityNames, the one call that answers them
  , ConvRules.Platform
  , ConvRules.EngineProgress // TStreamingWork: RunLongCallTracked's signature, so INTERFACE-visible
  , DRagLint.Convert.CastLib
  , ConvRules.ConvCatalog
  , ConvRules.Theme
  , ConvRules.OpenSourceClient
  , ConvRules.Mappings
  , ConvRules.MappingForm
  , ConvRules.FormTypes
  , ConvRules.RuleCatalog
  , ConvRules.SkipList // TSkipList: a field's type, so this has to be INTERFACE-visible
  , ConvRules.Usage // TUsedUnitRef: a field's type, so this has to be INTERFACE-visible
  , ConvRules.UnitPicker // TUnitPickSide: a method parameter's type, so INTERFACE-visible
  , ConvRules.UsesHarvest // THarvestedUnit: a field's type, so INTERFACE-visible
  , ConvRules.UnitStatus  // dl:unit ConvRules.UnitStatus accepted -- TDestinationResolver types a field; STATUS_MISSING_TEXT travels with StatusText so the bold-MISSING draw cannot drift from the text it matches
  , ConvRules.UnitMask    // TUnitRow: a field's type
  , ConvRules.ConvertTab  // TConvertTab: a field's type
  , ConvRules.WorkListTab // TWorkListTab: a field's type
  , ConvRules.MembersPanel // A4: TMembersPanel, a field's type
  , ConvRules.ValidateScope // TValidateJob: a method parameter's type, so INTERFACE-visible
  , ConvRules.TextEncoding // TTextLevel: a field's type, so INTERFACE-visible; dl:unit ConvRules.TextEncoding accepted -- ASK_SAVE_FMT and LOST_CHARS_SHOWN are the save question's text and cap, they travel with PreSaveDecision's lost-character list
  , ConvRules.RuleChains // CHAIN-1: TRuleChain types a field, so INTERFACE-visible
  ;

const
  /// <summary>HKCU key holding this editor's per-user settings.</summary>
  EDITOR_REG_KEY = 'Software\DragLint\ConvRulesEditor';
  /// <summary>Value under EDITOR_REG_KEY holding the theme preference token
  /// (see ConvRules.Theme.ThemePrefToStr). The .dpr reads it at start-up; the
  /// View &gt; Theme menu writes it back.</summary>
  EDITOR_REG_THEME = 'Theme';
  /// <summary>Name of the registered window message the main form answers with its
  /// main menu's HMENU (see TConvRulesForm.WndProc). A GUI driver registers the
  /// same name to reach the menu while a VCL style has detached it from the
  /// window.</summary>
  MAIN_MENU_QUERY_MSG = 'ConvRulesEditor.MainMenuHandle';
  /// <summary>Name of the registered window message the main form answers with
  /// EDITOR_BUSY_ANSWER while it is busy (ConvRules.InputGate.EditorBusy: an engine wait
  /// or an hourglass section) and EDITOR_IDLE_ANSWER otherwise. A GUI driver sends it
  /// with a timeout before a click: no answer means the main thread is blocked, which is
  /// busy too (N7/N11: a click sent then is refused).</summary>
  EDITOR_BUSY_QUERY_MSG = 'ConvRulesEditor.Busy';
  /// <summary>EDITOR_BUSY_QUERY_MSG's answer while idle (0 is never an answer).</summary>
  EDITOR_IDLE_ANSWER = 1;
  /// <summary>EDITOR_BUSY_QUERY_MSG's answer while busy.</summary>
  EDITOR_BUSY_ANSWER = 2;
  /// <summary>Private window message that runs the --convert-request (see
  /// TConvRulesForm.PostPendingRequest).</summary>
  WM_APPLY_REQUEST = WM_APP + 1;
  /// <summary>Value under EDITOR_REG_KEY holding the folder the form-file Open
  /// dialog last started in, so browsing resumes where the user left off rather
  /// than at the process working directory.</summary>
  /// <remarks>Seeded by --form on the command line, then updated by every
  /// successful browse. A missing or stale folder is harmless: TOpenDialog falls
  /// back on its own when InitialDir does not exist.</remarks>
  EDITOR_REG_FORMDIR = 'LastFormDir';
  /// <summary>Measured cost, in seconds, of one DeclaringUnitCached miss against
  /// the multi-GB library index (~3.4 GB Win32). Used only to tell the user how
  /// long a cold standard-controls resolve will take; never a timeout.</summary>
  DECLARING_UNIT_RESOLVE_SECS = 1.7;

type
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (ConvRulesEditor.dpr)</para>
  /// <para>Used in units: ConvRulesEditor</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TConvRulesForm = class(TForm)
    private
      FBook     : TRuleBook     ;
      FEngine   : TEngineAdapter;
      FFilePath : string        ;
      FSnapshot : string        ; // FBook.Snapshot at load / New / last successful save
      FSavedLevel: TTextLevel   ; // FBookLevel at load / New / last successful save (with FSnapshot: BookIsDirty)
      FBookLevel: TTextLevel    ; // the open book's encoding: detected on open, tlAscii7 for a new book; File > Encoding sets it, Save checks against it
      FUtf16BomNoted: Boolean   ; // NOTE_UTF16_BOM_ADDED already shown for this book (D-B: said once)
      FMnuEncoding: array[TTextLevel] of TMenuItem; // File > Encoding radio items; tlUtf16 has none (D-B: never written without a BOM)
      FActiveHdr: Integer       ; // index of the selected #convert node (-1 none)
      { Set by OpenOwningRuleEntry immediately before a cross-book LoadFile call,
        cleared in a finally right after -- tells LoadFile's auto-select-first-rule
        block which entry to select, so it loads the TARGET block instead of
        FRules row 0. Without this, a cross-book open whose target is not row 0
        pays two proptree fetches: one wasted on row 0, one on the real target
        (fix wave, review-final-whole-branch.md Important 2). }
      FPendingSelectEntry   : TRuleCatalogEntry;
      FHasPendingSelectEntry: Boolean          ;
      FFromTree : TProptree     ; // active F property tree
      FToTree   : TProptree     ; // active T property tree

      FFromClasses: TArray<string>; // FROM picker: all TComponent descendants (Win32+Win64 union)
      FToClasses  : TArray<string>; // TO picker: TControl descendants (target platform)
      FUnitsLoaded: Boolean       ; // project-unit picker populated?

      { The unit picker's lists, each loaded on first use and kept for the session:
        measured 2026-09-24 at ~5.5 s per library index and ~0.9 s for the project
        DB, so re-asking on every open would make every + Use wait. }
      FPickProj      : TArray<string>;
      FPickWin32     : TArray<string>;
      FPickWin64     : TArray<string>;
      FPickProjLoaded: Boolean       ;
      FPickW32Loaded : Boolean       ;
      FPickW64Loaded : Boolean       ;
      FPickLoading   : Boolean       ; // EnsurePickLists' progress window is up: no second load from its pump
      FClassesLoading: Boolean       ; // LoadAllClasses' progress window is up: no second load from its pump
      FTabUnits     : TTabSheet             ; // the Unit Rules page; "is it active?" checks
      FTabConvert    : TTabSheet             ; // the Convert page; drops go to FConvertTab while it is active
      FConvertTab    : TConvertTab           ; // checked rule books x source units
      FTabWorkList   : TTabSheet             ; // the Work list page (Task 3, engine 1.27.0 pas_uses)
      FWorkListTab   : TWorkListTab          ; // what the last run's converted code still uses
      FMembersPanel  : TMembersPanel         ; // A4: the active block's #migrate lines
      FMigrateOk     : Boolean               ; // A4: engine reports migrate_members
      FMigrateIdOk   : Boolean               ; // 1.42 MIG-TYPE: engine reports migrate_identifiers
      FHarvestStrip  : TPanel                ; // the control strip above FUnitList
      FHarvestBtnRow : TFlowPanel            ; // Add source / Paste / Clear row (Task 7 adds none; Task 6 adds rows below)
      FDropTarget    : IDropTarget           ; // OLE target on the form's window; re-registered by CreateWnd
      FEdDest        : TEdit                 ; // destination .dproj
      FLblDestPlat   : TLabel                ; // 'Platform: <TO>' on the Destination row (ruling R17)
      FChkMissing    : TCheckBox             ; // Find missing
      FChkUnqualified: TCheckBox             ; // Include unqualified names
      FLblHarvest    : TLabel                ; // 'N listed, M masked, F filtered'
      FHarvest       : TArray<THarvestedUnit>; // accumulated, unclassified; session state only
      FHarvestRows   : TArray<TUnitRow>      ; // FHarvest classified by FResolver
      FClassifyPending: Boolean              ; // STARTUP: FHarvestRows wait for the Unit Rules tab (ClassifyDeferred)
      FResolver      : TDestinationResolver  ; // nil until a destination loads; rebuilt by every classify (EnsureResolver)
      FDestNote      : string                ; // appended to harvest status lines
      FDestWarn      : Boolean               ; // FDestNote holds a WARNING (degraded answer): report via SetError
      FEdMask        : TEdit                 ; // name mask
      FRbMaskRegex   : TRadioButton          ; // off = wildcard
      FChkHideLib    : TCheckBox             ;
      FChkHideProj   : TCheckBox             ;
      FChkHideQual   : TCheckBox             ;
      FEdMaskFolder  : TEdit                 ; // only a ROOTED path is applied (CurrentMask)

      FFromPlatform: TConvPlatform; // FROM picker library platform
      FToPlatform  : TConvPlatform; // TO picker library platform

      FThemeMode    : TThemeMode                    ; // mode currently applied (drives GridDrawCell)
      FMnuTheme     : array[TThemePref] of TMenuItem; // View > Theme radio items
      FStatusIsError: Boolean                       ; // last status was SetError (red bold)

      // main menu -- every action in this window, grouped File / Conversion / Mapping /
      // Uses Units / View. Only the items UpdateMenuEnabled gates, or whose check mark
      // flips at runtime, need a field; the rest are wired and dropped.
      FMnuFile       : TMenuItem  ; // File menu
      FMnuConversion : TMenuItem  ; // Conversion menu -- Task 6 appends Convert...
      FMiFileSave    : TMenuItem  ; // File > Save / Save As / Curate: disabled while a
      FMiFileSaveAs  : TMenuItem  ; //   Convert run is in progress (the run's later units
      FMiFileCurate  : TMenuItem  ; //   would otherwise see a changed book)
      FMiReindex     : TMenuItem  ; // Conversion > Reindex project (C17): disabled while a Convert run is in progress
      FMiAssign      : TMenuItem  ; // Mapping: gated by UpdateMenuEnabled
      FMiUnassign    : TMenuItem  ;
      FMiGlyphExpr   : TMenuItem  ; // Mapping > Glyph expression...: needs a loaded rule (C10, ruling B2)
      FMiFindInFrom  : TMenuItem  ;
      FMiOnlyType    : TMenuItem  ; // Mapping: CHECKED while the pool shows only one type
      FMiMappings    : TMenuItem  ;
      FMiAutoMatch   : TMenuItem  ; // Mapping > Auto-Match: needs a loaded rule (UpdateMenuEnabled)
      FMiScopeRenames: TMenuItem  ; // Uses Units: #useswap Name -> Scope.Name for "via scope" rows
      FMiExamine     : TMenuItem  ;
      FMiClearExamine: TMenuItem  ;
      FMenuOpen      : Boolean    ; // a main-menu loop is running: Application hints are menu hints
      FStatusBefore  : string     ; // status text to restore when the menu loop ends
      FUnitPopup     : TPopupMenu ; // unit rules: right-click menu on a row (the row IS the Old unit)
      FPopupItem     : TListItem  ; // the row under the cursor when FUnitPopup opened; nil = empty space
      FMiSwap        : TMenuItem  ; // "Swap <Old> with..."
      FMiScope       : TMenuItem  ; // "Accept scope rename"
      FMiUnuse       : TMenuItem  ; // "Remove unit (#unuse)"
      FMiDelete      : TMenuItem  ; // "Delete"
      FPanelTop      : TPanel     ;
      FLblFile       : TLabel     ;
      FLblStatus     : TLabel     ;
      FStatusBar     : TStatusBar ; // bottom-of-form status (mirrors FLblStatus)
      // new-conversion row
      FCbFrom       : TComboBox       ;
      FCbTo         : TComboBox       ;
      FCbUnit       : TComboBox       ; // From Unit picker (project units)
      FCbFromPlat   : TComboBox       ; // FROM platform (Win32/Win64/Both)
      FCbToPlat     : TComboBox       ; // TO platform
      FCbSurface    : TComboBox       ; // target surface: DFM (published) | PAS (public + fields)
      FSurfaceMinVis: string          ; // '' | 'published' | 'public' -- proptree --min-visibility
      FCbDepth      : TComboBox       ; // book #depth, 1..10 (engine 1.20.6 book_depth)
      FLblDepthNote : TLabel          ; // "(default)" / "(from book)" / invalid / duplicate
      FBookDepthOk  : Boolean         ; // engine reports book_depth
      FStartupProbed: Boolean         ; // R2b: the start-up capability probe was ANSWERED (a failed one is asked again)
      FProbeFailedAt: UInt64          ; // GetTickCount64 of the last failed start-up probe; 0 = none (StartupProbeDue)
      FDepthTimer   : TTimer          ; // debounces wheel / arrow-key steps on FCbDepth: one reload per committed change
      FDepthPending : Boolean         ; // a selection notification arrived on FCbDepth and is not committed yet
      FDepthCancelled: Boolean        ; // CBN_SELENDCANCEL seen WHILE the list was dropped: dismissed (Esc / focus loss), not picked from
      FDepthDropped : Boolean         ; // between CBN_DROPDOWN and CBN_CLOSEUP on FCbDepth
      FDepthComboWndProc: TWndMethod  ; // FCbDepth's own WindowProc, chained by DepthComboWndProc
      FTreeLoads    : Integer         ; // > 0 while a tree load or a proptree engine call runs (depth commits wait)
      FLostClickTimer: TTimer         ; // N1: shows the lost-Convert-click notice once the editor is idle (DepthCommitBlocked)
      FLostClickTitle: string         ; // N1: the progress title the Convert click was lost under; '' = no notice pending
      FBusyTitle    : string          ; // N1: the running long call's title (RunLongCallTracked); '' = none
      FLostCommand  : string          ; // N7/N11: CommandName of the refused click FLostClickTitle reports
      FGateHook     : HHOOK           ; // dlggap: the WH_GETMESSAGE hook that runs NativeLoopMessage; 0 = none
      FLastLoadCancelled: Boolean     ; // the LAST LoadGridForBlock was cancelled; callers reset it before a load they own
      FCancelStatus : string          ; // the status text that cancel wrote; SetStatusAfterCancel keeps it while it is on screen
      { Keys (TValidateJob.Key) of blocks whose validation a Cancel cut short. The
        book was already saved, so they no longer differ from FSnapshot; the next
        Save validates them anyway (ChangedBlockJobs' APending). Dropped whenever the
        book is replaced. }
      FValidatePending: TArray<string>;
      { CHAIN-1: Keys of the rule-chain findings the Rule chains dialog has listed this
        session, so File > Save offers each one once (spec 5.3 O1); cleared when the
        book is replaced (O5). FLastSaveChains: the findings of the last SaveBook, for
        the offer DoSaveClick / DoSaveAsClick make after it. }
      FChainsAsked   : TArray<string>;
      FLastSaveChains: TArray<TRuleChain>;
      FChainDialogUp : Boolean; // chainform: RunChainDialog is inside TChainForm.Run (no second one)
      FCastDefs   : TArray<TCastDef>; // shipped class-cast library (.castlib)
    { The ENUM half of the same file. LoadCastLib returns only the casts, so the
      enum blocks were parsed and thrown away; the conversion catalog needs them
      to offer an enum target (TabcButtonLayout -> TdxButtonLayout). }
    FEnumDefs     : TArray<TEnumDef>;
    { Targets the SELECTED From row could convert to. Populated on row change --
      see RefreshConvOptions. Read-only: it answers "what is possible", the pool
      above it is still where a target is chosen. }
    FConvList     : TListBox;
    FLblConv      : TLabel;
    { The options FConvList shows (same index) and the caption RefreshConvOptions gave
      FLblConv: selecting an option appends its ConvOptionHint to that caption. }
    FConvOpts     : TArray<TConvOption>;
    FConvCaption  : string;
    FConvHintBase : string; // FConvList's static hint; a selected option's hint is shown ABOVE it
      // rules library
      FRules : TListView;
      { Parallel to FRules.Items, same index -- RefreshRulesList fills both from
        one RulesForType call. Item.Data carries HeaderIndexFor's result (-1 for
        a cross-book entry, whose book is not FBook); RulesSelectItem needs the
        full TRuleCatalogEntry, not just that index, to route a -1 row through
        OpenOwningRuleEntry (Task 10's one shared cross-book prompt) rather than
        loading a nonsense header. }
      FRulesEntries: TArray<TRuleCatalogEntry>;
      // grid
      FGrid        : TStringGrid   ; // col0 From, col1 To-assigned, col2 cast
      FGridFindFrom: TEdit         ; // grid filter: From column substring
      FGridFindTo  : TEdit         ; // grid filter: To column substring
      FLblGridMatch: TLabel        ; // "N of M" count shown while a grid filter is active
      FUsedProps   : TArray<string>; // Examine result; empty = no examination active
      FUsedFiles   : TArray<string>; // the examined file set, retained for the session
      FExamineInfo : string        ; // status summary, re-shown when blocks change
      // Units harvested from the examined .pas files (ConvRules.Usage.ScanUsesClauses).
      // CANDIDATES ONLY -- never rules: RefreshUnitList shows them as extra rows under
      // the real #use/#unuse/#useswap ones and nothing here touches FBook, so an Examine
      // can never dirty the rule book. Filtered against the current rules at DISPLAY
      // time, so authoring a rule for one makes its candidate row go away by itself.
      FUnitCandidates: TArray<string>;
      // The SAME harvest, carrying the clause each unit was written in, so the Unit
      // Rules tab can mark interface vs implementation. Kept alongside the flat array
      // rather than replacing it: FUnitCandidates is what the derive/check paths
      // filter on, and both are written from one scan so they cannot drift.
      FUsedUnitRefs: TArray<TUsedUnitRef>;
      // --- form-types panel (leftmost): what is ON the examined form(s) ---
      // FFormTypeRows is the decorated model the list paints; ScanDfmTypes fills
      // TypeName/Count and RefreshFormTypes applies Visual/Ruled on top.
      // Skipped is the user's per-row mark and is preserved ACROSS a refilter and a
      // re-scan, which is the whole reason the mark lives on the row and is not
      // recomputed.
      FFormTypeList : TCheckListBox; // owner-drawn checklist: dfm [V] TOvcTable  (28)
      { "+ Add rule for this class" -- reachable even when the class has exactly
        one rule already, since the chooser (TRuleChooserForm) never opens for a
        single match. Without this button a second To for that From class (R3.5)
        would be unreachable. Enabled only while a row is selected. }
      FBtnAddRule   : TButton       ;
      FFormTypeRows : TFormTypeRows;
      // The .pas path HarvestUnitClasses last merged into FFormTypeRows, or ''
      // before any unit pick. Picking the SAME unit again (Browse a second time,
      // re-selecting the combo entry) MERGES, same as today; picking a DIFFERENT
      // unit resets FFormTypeRows first, so the list never silently accumulates
      // two units' classes into one "form" (finding 3, 2026-09-20 review).
      FHarvestedUnitPath: string    ;
      // List index -> FFormTypeRows index. The list shows only the rows the search
      // box leaves visible, so the two are NOT the same number. Every handler must
      // go through SelectedRowIndex; indexing FFormTypeRows with ItemIndex directly
      // addresses the wrong class the moment a search is active.
      FVisibleRows  : TArray<Integer>;
      FFilterMemo   : TMemo        ; // named filter: one exclusion regex per line
      FChkStdCtrls  : TCheckBox    ; // also exclude Vcl./FMX. declared types
      FFilterName   : TEdit        ; // named filter's name -- remembered in FSkipList.Filters on Apply
      FBtnApplyFilter: TButton     ; // "Mark matching" -- bulk-marks and saves, see ApplyNamedFilterClick
      FLblFormTypes : TLabel       ; // "N types, M shown"
      FFilterError  : string       ; // first malformed regex, surfaced in the label
      FSelectedFormType: string    ; // type selected in FFormTypeList (filter FRules to this type)
      FCatalog      : TRuleCatalog ; // every #convert the rules folder already has
      // Types claimed by MORE THAN ONE rule. A rule lives in exactly one
      // file; two claims mean two versions waiting to diverge, so the panel must
      // say so rather than let FindRuleForType silently pick the first.
      FCatalogDups : TCatalogDuplicates;
      { The scanned rules folder. PER-SESSION ONLY -- it is written by
      RescanRulesFolder and never read back from the registry, so it starts EMPTY
      on every launch. It said "registry-backed" until 2026-09-09; that comment is
      why the --form startup gap was easy to miss, because it implied the folder
      survived a restart and the marking would work from the second run on. It does
      not, and it did not. }
      FRulesFolder : string;
      { The parsed skip file for FRulesFolder -- classes marked "do not convert"
      and the named filters that set them in bulk. LoadSkipList/SaveSkipList own
      its lifecycle; ApplySkipMarks stamps it onto FFormTypeRows.Skipped. Starts
      Default(TSkipList) (empty), same per-session-until-a-folder-is-known
      lifecycle as FRulesFolder itself. }
      FSkipList : TSkipList;
      // True while FSkipList holds a mark/filter change SaveSkipList has folded
      // in but not (yet, or successfully) written to disk; cleared once the
      // write succeeds. RescanRulesFolder's flush gate reads this instead of
      // "FSkipList is non-empty" (fix wave, Minor 3).
      FSkipMarksDirty    : Boolean;
      FLastSkipLoadFailed: Boolean; // set by LoadSkipList; blocks that flush on a failed read
      FLastFormDir : string; // where the Open-form dialog resumes
      FStartupError: string; // a --form failure the --convert-request status must not hide (C12)
      FRequestPosted: Boolean; // PostPendingRequest posted WM_APPLY_REQUEST already
      // Three descendant sets, fetched ONCE each (~1.5 s per call, measured against
      // the 3.4 GB Win32 library). They replace a per-type DeclaringUnitOf, which
      // costs 1.7 s PER TYPE and blocked the UI for ~78 s on VARINSP's 46 types.
      FVisualSet    : TStringList                ; // TControl descendants    -> [V]
      FComponentSet : TStringList                ; // TComponent descendants  -> [N] when not TControl
      FPersistentSet: TStringList                ; // TPersistent descendants -> [N] (catches TField)
      FDeclUnits    : TDictionary<string, string>; // type -> declaring unit, memoised
      FPool         : TListBox                   ; // unassigned T pool
      FPoolFind     : TEdit                      ;
      // "Go to definition of <T>": ONE popup shared by the grid and the pool, because
      // both show cells in the same 'Path : Type' shape and TypeOfCell reads either.
      // PopupComponent tells the handler which control was clicked.
      FTypePopup     : TPopupMenu;
      FMnuGotoDef    : TMenuItem ;
      FCtxType       : string    ; // the type under the cursor when the menu opened
      FPoolTypeFilter: string    ; // active pool type-narrowing ('' = off)
      // directives / raw
      FTabs : TPageControl;
      FRaw  : TMemo       ;
      // unit rules tab + rules-library filter
      FUnitList   : TListView;
      FRulesFilter: TEdit    ;

      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: ConvRules.MainForm.TConvRulesForm.Create (ConvRules.MainForm.pas)</para>
      /// <para>Calls: ConvRules.ConvertTab.TConvertTab.Create, ConvRules.Engine.TEngineAdapter.ClearResolveCache, ConvRules.MainForm.TConvRulesForm.AddHarvest, ConvRules.MainForm.TConvRulesForm.AddPopupItem, ConvRules.MainForm.TConvRulesForm.BuildHarvestStrip, ConvRules.MainForm.TConvRulesForm.BuildMenu, ConvRules.MainForm.TConvRulesForm.BuildTypePopup, ConvRules.MainForm.TConvRulesForm.ConfirmDiscard, ConvRules.MainForm.TConvRulesForm.EngineDbSet, ConvRules.MainForm.TConvRulesForm.RulesFolderNow (+8 more)</para>
      /// <para>Reads: FStatusBar, FPanelTop, FLblStatus, FCbUnit, FCbSurface, FCbDepth, FDepthTimer, FLblDepthNote (+35 more)   Writes: FStatusBar, FPanelTop, FLblStatus, FCbUnit, FCbSurface, FCbDepth, FDepthComboWndProc, FDepthTimer (+34 more)</para>
      /// <seealso cref="ConvRules.ConvertTab.TConvertTab.Create"/>
      /// <seealso cref="ConvRules.Engine.TEngineAdapter.ClearResolveCache"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.AddHarvest"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.AddPopupItem"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.BuildHarvestStrip"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure BuildUI;
      { Enables only what the current selection supports; see the implementation for
      why the always-enabled-then-complain behaviour was worth replacing. }
      /// <summary><!-- drag-lint:auto sum -->Enables only what the current selection
      /// supports; see the implementation for why the always-enabled-then-complain
      /// behaviour was worth replacing.</summary>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: ConvRules.MainForm.TConvRulesForm.BuildUI (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.DepthChanged (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.DoAcceptScopeRenames (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.DoAssign (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.DoClearExamine (ConvRules.MainForm.pas) (+8 more)</para>
      /// <para>Calls: ConvRules.MainForm.TConvRulesForm.SelectedUnitRows</para>
      /// <para>Complexity: 11 (cyclomatic, outer body), 17 lines (full implementation)</para>
      /// <para>Reads: FMiAssign, FActiveHdr, FGrid, FPool, FMiUnassign, FMiFindInFrom, FMiExamine, FMiClearExamine (+6 more)</para>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.SelectedUnitRows"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveAppliedNames"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveConditionals"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveLinks"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.AddDerivedUnitRules"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure UpdateMenuEnabled;
      { FGrid.OnSelectCell -- re-gates the menu when the grid row changes. Never
      vetoes (CanSelect is left alone). }
      /// <summary><!-- drag-lint:auto sum -->FGrid.OnSelectCell -- re-gates the menu
      /// when the grid row changes. Never vetoes (CanSelect is left alone).</summary>
      /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
      /// <param name="ACol"><!-- drag-lint:auto type -->Integer</param>
      /// <param name="ARow"><!-- drag-lint:auto type -->Integer</param>
      /// <param name="CanSelect"><!-- drag-lint:auto type -->var Boolean</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: ConvRules.MainForm.TConvRulesForm.RefreshConvOptions, ConvRules.MainForm.TConvRulesForm.UpdateMenuEnabled</para>
      /// <para>Pure</para>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.RefreshConvOptions"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.UpdateMenuEnabled"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveAppliedNames"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveConditionals"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveLinks"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure GridSelectCell(Sender: TObject; ACol, ARow: Integer; var CanSelect: Boolean);
    /// <summary>Fill the conversion catalog list for the From property on ARow.</summary>
    /// <param name="ARow">Grid row; &lt; 1 or past the end clears the list.</param>
    /// <remarks>
    /// Read-only. Pass OnSelectCell's ARow, not FGrid.Row -- the grid has
    /// not committed the move when that event fires.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: ConvRules.MainForm.TConvRulesForm.GridSelectCell (ConvRules.MainForm.pas)</para>
    /// <para>Calls: ConvRules.Casts.IsUnknownType, ConvRules.ConvCatalog.ConversionsFor, ConvRules.ConvCatalog.ConvOptionText, ConvRules.MainForm.PathOfGridCell, ConvRules.MainForm.TConvRulesForm.LeafType, Format</para>
    /// <para>Reads: FConvList, FGrid, FLblConv, FFromTree, FCastDefs, FEnumDefs</para>
    /// <para>Pure</para>
    /// <seealso cref="ConvRules.Casts.IsUnknownType"/>
    /// <seealso cref="ConvRules.ConvCatalog.ConversionsFor"/>
    /// <seealso cref="ConvRules.ConvCatalog.ConvOptionText"/>
    /// <seealso cref="ConvRules.MainForm.PathOfGridCell"/>
    /// <seealso cref="ConvRules.MainForm.TConvRulesForm.LeafType"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure RefreshConvOptions(ARow: Integer);
      { FPool.OnClick -- re-gates the menu when the pool highlight changes. }
      /// <summary><!-- drag-lint:auto sum -->FPool.OnClick -- re-gates the menu when
      /// the pool highlight changes.</summary>
      /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: ConvRules.MainForm.TConvRulesForm.UpdateMenuEnabled</para>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.UpdateMenuEnabled"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveAppliedNames"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveConditionals"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveLinks"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.AddDerivedUnitRules"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure PoolSelectionChanged(Sender: TObject);
      /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
      /// <param name="Action"><!-- drag-lint:auto type -->var TCloseAction</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Mutates: Action (var)</para>
      /// <para>UI thread only -- touches Application</para>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveAppliedNames"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveConditionals"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveLinks"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.AddDerivedUnitRules"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.AddHarvest"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure FormCloseHandler(Sender: TObject; var Action: TCloseAction);
      /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: ConvRules.MainForm.TConvRulesForm.ConfirmDiscard, ConvRules.MainForm.TConvRulesForm.LoadFile</para>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ConfirmDiscard"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.LoadFile"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveAppliedNames"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveConditionals"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveLinks"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure DoLoad(Sender: TObject);
      /// <summary>Back the file up, write the canonical DSL, validate it and report.</summary>
      /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
      /// <returns>True when the file was written; False when nothing reached disk --
      /// the backup failed, or no target file was chosen. The status bar always
      /// carries the reason.</returns>
      /// <remarks>
      /// A Boolean, not a procedure, because DoCurate must NOT open the
      /// curation window (which reads the file from DISK and can later force a reload
      /// over the editor's buffer) after a save the user asked for and did not get.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: ConvRules.MainForm.TConvRulesForm.ChooseTargetForNewRule (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.DoCurate (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.DoSaveClick (ConvRules.MainForm.pas)</para>
      /// <para>Calls: ConvRules.MainForm.TConvRulesForm.SaveBook</para>
      /// <para>Returns: SaveBook(False)</para>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.SaveBook"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveAppliedNames"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveConditionals"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveLinks"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.AddDerivedUnitRules"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function DoSave(Sender: TObject): Boolean;
      /// <summary>OnClick shim for the Save button -- an event handler must be a
      /// procedure, so the result is dropped here and nowhere else.</summary>
      /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: ConvRules.MainForm.TConvRulesForm.DoSave</para>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.DoSave"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveAppliedNames"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveConditionals"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveLinks"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.AddDerivedUnitRules"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure DoSaveClick(Sender: TObject);
      /// <summary>Saves the book (.bak backup, write, validate, rescan).</summary>
      /// <param name="APromptPath">True for Save As: always ask for the path,
      /// starting at the current file. False: ask only for a never-saved book.</param>
      /// <returns>True once the bytes reached disk (a failed validation is a
      /// report, not a failure).</returns>
      /// <remarks>A save cancelled or failed BEFORE the bytes reach disk restores the
      /// previous path and title, so a later Save never writes to a file the user
      /// abandoned. Once the write has succeeded the new path is kept and the
      /// unsaved-changes snapshot is refreshed even when validation or the rescan
      /// afterwards raises; that exception still propagates to the caller.</remarks>
      function SaveBook(APromptPath: Boolean): Boolean;
      /// <summary>File > Save As: SaveBook with the path always asked for.</summary>
      /// <param name="Sender">The menu item; unused.</param>
      procedure DoSaveAsClick(Sender: TObject);
      /// <summary>CHAIN-1: after File > Save / Save As, shows the Rule chains dialog with
      /// every finding of that save when one of them can be merged or split and was not
      /// listed before this session (spec 5.3 O1).</summary>
      /// <remarks>Never called from SaveBook, so ConfirmDiscard (close, open) and
      /// LowerBookForConvert never show the dialog (O3).</remarks>
      procedure OfferRuleChains;
      /// <summary>CHAIN-1: runs the Rule chains dialog over AChains, records every listed
      /// key as asked, then merges (Merge) or splits (Split) the checked findings.</summary>
      /// <param name="AChains">Findings of FindRuleChains(FBook); not empty.</param>
      procedure RunChainDialog(const AChains: TArray<TRuleChain>);
      /// <summary>Conversion > Rule chains...: the dialog over the CURRENT model's
      /// findings, asked or not, without saving first (spec 5.3 O4).</summary>
      /// <param name="Sender">The menu item; unused.</param>
      procedure DoRuleChains(Sender: TObject);
      /// <summary>CHAIN-1 Merge (spec 5.4): composes each checked finding in the model,
      /// later headers first, re-finding each one by Key; never saves (A10).</summary>
      /// <param name="AChains">The checked findings; each CanMergeChain.</param>
      /// <remarks>A finding no longer found, or whose plan is refused (A11), is named in
      /// the status and left as it is.</remarks>
      procedure MergeChains(const AChains: TArray<TRuleChain>);
      /// <summary>CHAIN-1 Split (spec 5.5): writes every later stage to its
      /// &lt;base&gt;.stage&lt;k&gt;.rules book, then removes the moved blocks and saves the
      /// source.</summary>
      /// <param name="AChains">The checked findings; each CanSplitChain.</param>
      /// <remarks>Every encoding question is asked before the first write, so a Cancel
      /// writes nothing (S4). A source save that fails after the stage books were
      /// written says so: the blocks then exist in both files (S3).</remarks>
      procedure SplitChains(const AChains: TArray<TRuleChain>);
      /// <summary>File > New:after the unsaved-changes guard, opens an empty, unnamed book.</summary>
      /// <param name="Sender">The menu item; unused.</param>
      procedure DoNew(Sender: TObject);
      /// <summary>File > Exit: closes the form; FormCloseQueryHandler runs the guard.</summary>
      /// <param name="Sender">The menu item; unused.</param>
      /// <remarks>Named DoExitClick, not DoExit: TWinControl.DoExit is a dynamic
      /// method, and a same-named handler would hide it (W1010).</remarks>
      procedure DoExitClick(Sender: TObject);
      /// <summary>The unsaved-changes guard: when the book differs from its last
      /// load / New / save snapshot, asks Save / Don't Save / Cancel.</summary>
      /// <returns>True when the caller may proceed: nothing unsaved, the user saved
      /// successfully, or chose not to save; False on Cancel or a failed save.</returns>
      function ConfirmDiscard: Boolean;
      /// <summary>Whether the open book differs from what was last loaded or saved.</summary>
      /// <returns>False right after loading.</returns>
      function HasUnsavedEdits: Boolean;
      /// <summary>The Convert tab's TConvertHost.LowerBook: lowers a book's encoding before a
      /// run, after the user's Yes to ASK_LOWER_FMT.</summary>
      /// <param name="APath">The book file.</param>
      /// <param name="ALevel">The level offered (LowerCandidates' Offer).</param>
      /// <returns>'' = lowered and on disk; else the abort text (LOWER_ABORTED_FMT ...), the
      /// book unchanged.</returns>
      /// <remarks>Ruling I5. A book that is NOT the open one is re-encoded byte for byte
      /// (LowerBookFile: its own text, a .bak first) -- never LoadFile + SaveBook, which would
      /// replace the user's open book and drop incomplete #convert blocks. The open book with
      /// no unsaved edits takes the level (SetBookLevel) and a normal SaveBook. The open book
      /// WITH unsaved edits (the user chose to run the disk version) is re-encoded on disk too
      /// and takes the level, so its edits are neither written nor lost.</remarks>
      function LowerBookForConvert(APath: string; ALevel: TTextLevel): string;
      /// <summary>OnCloseQuery: the window closes only when ConfirmDiscard allows it.</summary>
      /// <param name="Sender">The form; unused.</param>
      /// <param name="CanClose">Set to ConfirmDiscard's answer.</param>
      procedure FormCloseQueryHandler(Sender: TObject; var CanClose: Boolean);
      /// <summary><!-- drag-lint:auto sum -->File &gt; Validate: the syntax pass plus the
      /// ACTIVE block with its own pair -- an explicit request, so it runs whether or not
      /// that block changed. It validates the text Save would write
      /// (SaveCompleteWithMap), so every "line N" maps to a rule; a block that maps
      /// nothing yet is not in that text and gets the syntax pass only.</summary>
      /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: ConvRules.MainForm.HourGlass, ConvRules.MainForm.TConvRulesForm.RunScopedValidate, ConvRules.MainForm.TConvRulesForm.SetError, ConvRules.MainForm.TConvRulesForm.SetStatus, ConvRules.Model.TRuleBook.SaveCompleteWithMap, ConvRules.ValidateScope.JobAtLine</para>
      /// <para>Reads: FFilePath, FBook, FActiveHdr</para>
      /// <seealso cref="ConvRules.MainForm.HourGlass"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.RunScopedValidate"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.SetError"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.SetStatus"/>
      /// <seealso cref="ConvRules.Model.TRuleBook.SaveCompleteWithMap"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure DoValidate(Sender: TObject);
      /// <summary>Run a scoped validation of AText and mark the rules it reports on.</summary>
      /// <param name="AText">The text being validated -- exactly what
      /// TRuleBook.SaveCompleteWithMap returned.</param>
      /// <param name="ALineNodes">That call's line map, so "line N" reaches its rule.</param>
      /// <param name="AJobs">The blocks to validate with their OWN From/To pair; the
      /// syntax-only pass always runs as well.</param>
      /// <param name="AIsError">True when an error diagnostic was kept (never the
      /// engine's exit code).</param>
      /// <returns>The verdict for the status line (ConvRules.ValidateScope.ValidateVerdict).</returns>
      /// <remarks>Each engine call is a separate convert-validate run (about 0.6 s for
      /// the syntax pass, 10-40 s per block on 2026-10-05), all behind the progress
      /// window (FEngine.LongCallRunner). Cancel stops the running pass and every one
      /// after it: blocks not validated keep their earlier marks and stay in
      /// FValidatePending, so the next Save validates them. Nothing here undoes the
      /// save or touches FSnapshot. Refreshes the rules list's Check column and the grid.</remarks>
      function RunScopedValidate(const AText: string; const ALineNodes: TArray<TRuleNode>; const AJobs: TArray<TValidateJob>; out AIsError: Boolean): string;
      /// <summary>Re-read every rules-list row's Check column from the book's marks,
      /// in place (no rebuild, so the selection and the loaded grid stay).</summary>
      procedure RefreshRuleMarks;
      // A4: the Migrate dialog for a pair + member; writes the pick, returns the status text ('' = cancelled).
      // ASelectedCount >= 2 offers 'DL_NONE for all selected rows' over ABulkRows (D5 = B).
      function RunMigrateDialog(const AFrom, ATo, AMember, ADetail: string; AOldEditable: Boolean; const ANew: string;
        ASelectedCount: Integer; const ABulkRows: TArray<TPasUseRow>): string;
      // D6 = B: the Work list's Migrate... -- opens the book that converted the rows (rules_file) when it
      // is not the open one, then RunMigrateDialog; returns the status text ('' = cancelled).
      function MigrateWorkRows(const ARows: TArray<TPasUseRow>): string;
      // A4: the views a #migrate edit changes (rule tree, raw text, Members list, Work list Rule cells).
      procedure RefreshMigrateViews;
      // A4: applies FMigrateOk (set by ProbeStartupCapabilities) to the Members list and the Work list.
      procedure ApplyMigrateCapability;
      procedure MembersAdd;
      procedure MembersEdit(ANode: TRuleNode);
      procedure MembersDelete(ANode: TRuleNode);
      /// <summary>FRules.OnInfoTip: the validation messages on the row's block.</summary>
      /// <param name="Sender">FRules; unused.</param>
      /// <param name="Item">The row under the mouse.</param>
      /// <param name="InfoTip">Set to the messages; left as is when the block has none.</param>
      procedure RulesInfoTip(Sender: TObject; Item: TListItem; var InfoTip: string);
      /// <summary>FGrid.OnMouseMove: the hint is the validation messages on the
      /// hovered cell's mark nodes (RowMarkNodes -- the ones GridDrawCell paints), ''
      /// when they have none.</summary>
      /// <param name="Sender">FGrid; unused.</param>
      /// <param name="Shift">Unused.</param>
      /// <param name="X">Client x.</param>
      /// <param name="Y">Client y.</param>
      procedure GridMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
      /// <summary>The rule nodes whose marks a grid cell shows: GridMarkNodes over the
      /// active block for the row's From. Shared by GridDrawCell and GridMouseMove, so
      /// the hint names exactly what the cell paints (the G[count] link's marks in the
      /// Glyph column included).</summary>
      /// <param name="ARow">A grid row; 0 (the header) or less gives [].</param>
      /// <param name="ACol">The grid column (GRID_GLYPH_COL adds the count link).</param>
      /// <returns>See GridMarkNodes; [] when the row's From has no link.</returns>
      function RowMarkNodes(ARow, ACol: Integer): TArray<TRuleNode>;
      /// <summary><!-- drag-lint:auto sum -->Open the curation window on the file
      /// currently loaded here. Curation moves VERBATIM block text and deliberately does
      /// NOT go through this form's canonical re-emitter, so a block that was merely
      /// moved stays byte-identical. It works on the file ON DISK, so unsaved edits here
      /// are invisible to it: Yes = save first, No = curate the on-disk version anyway,
      /// Cancel = out.</summary>
      /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: ConvRules.CurationForm.TCurationForm.Execute, ConvRules.MainForm.TConvRulesForm.CommitPendingDepth, ConvRules.MainForm.TConvRulesForm.DoSave, ConvRules.MainForm.TConvRulesForm.LoadFile, ConvRules.MainForm.TConvRulesForm.SetError, ConvRules.MainForm.TConvRulesForm.SetStatus, ExtractFileName, MessageDlg</para>
      /// <para>Reads: FFilePath, FBook, FFormTypeRows</para>
      /// <seealso cref="ConvRules.CurationForm.TCurationForm.Execute"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.CommitPendingDepth"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.DoSave"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.LoadFile"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.SetError"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure DoCurate(Sender: TObject);
      /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: ConvRules.Engine.TEngineAdapter.GetProptree, ConvRules.MainForm.HourGlass, ConvRules.MainForm.TConvRulesForm.AddDerivedUnitRules, ConvRules.MainForm.TConvRulesForm.ChooseTargetForNewRule, ConvRules.MainForm.TConvRulesForm.CommitPendingDepth, ConvRules.MainForm.TConvRulesForm.DoAutoMatch, ConvRules.MainForm.TConvRulesForm.LoadGridForBlock, ConvRules.MainForm.TConvRulesForm.PrepareEngineForTrees, ConvRules.MainForm.TConvRulesForm.RefreshRulesList, ConvRules.MainForm.TConvRulesForm.SetError (+8 more)</para>
      /// <para>Complexity: 24 (cyclomatic, outer body), 124 lines (full implementation)</para>
      /// <para>Reads: FCbFrom, FCbTo, FEngine, FActiveHdr, FBook, FRules, FLastLoadCancelled   Writes: FLastLoadCancelled</para>
      /// <para>UI thread only -- touches Application</para>
      /// <seealso cref="ConvRules.Engine.TEngineAdapter.GetProptree"/>
      /// <seealso cref="ConvRules.MainForm.HourGlass"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.AddDerivedUnitRules"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ChooseTargetForNewRule"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.CommitPendingDepth"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure DoNewConversion(Sender: TObject);
      /// <summary>Decides WHERE a new rule should be written, prompting as needed.</summary>
      /// <param name="AFrom">From type, already resolved.</param>
      /// <param name="ATo">To type, already resolved.</param>
      /// <param name="ACompletingStub">True when the selected rule is a From-only stub
      /// for AFrom -- finishing that is not authoring a second rule, so both prompts
      /// are skipped.</param>
      /// <returns>True to go on creating the rule in the current book, whose FFilePath
      /// may by then point at a fresh rule file. False when the caller must abandon: the user
      /// cancelled, or was routed to the existing rule instead.</returns>
      /// <remarks>
      /// Split out of DoNewConversion so that routine keeps one exit for this
      /// whole decision. Everything here is prompting and bookkeeping; no rule is
      /// created and no file is written -- the unchanged save path does that.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: ConvRules.MainForm.TConvRulesForm.DoNewConversion (ConvRules.MainForm.pas)</para>
      /// <para>Calls: ConvRules.MainForm.TConvRulesForm.DoSave, ConvRules.MainForm.TConvRulesForm.OpenOwningRule, ConvRules.MainForm.TConvRulesForm.RefreshDepthControl, ConvRules.MainForm.TConvRulesForm.RefreshRulesList, ConvRules.MainForm.TConvRulesForm.RefreshUnitList, ConvRules.MainForm.TConvRulesForm.RescanRulesFolder, ConvRules.MainForm.TConvRulesForm.SetError, ConvRules.MainForm.TConvRulesForm.SetStatus, ConvRules.Model.TRuleBook.Clear, ConvRules.Model.TRuleBook.Snapshot (+9 more)</para>
      /// <para>Returns: False; True</para>
      /// <para>Complexity: 20 (cyclomatic, outer body), 121 lines (full implementation)</para>
      /// <para>Reads: FCatalog, FFilePath, FCbFrom, FRulesFolder, FBook, FLblFile   Writes: FSnapshot, FValidatePending, FFilePath, FActiveHdr</para>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.DoSave"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.OpenOwningRule"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.RefreshDepthControl"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.RefreshRulesList"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.RefreshUnitList"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function ChooseTargetForNewRule(const AFrom, ATo: string; ACompletingStub: Boolean): Boolean;
      /// <summary><!-- drag-lint:auto sum -->Auto-Match: for every UNassigned From leaf,
      /// if exactly ONE unassigned To leaf matches by leaf-name (case-insensitive) AND is
      /// castable, create the #link. Skips ambiguous names (more than one candidate) so
      /// the user resolves those by hand.</summary>
      /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: ConvRules.MainForm.TConvRulesForm.DoNewConversion (ConvRules.MainForm.pas)</para>
      /// <para>Calls: ConvRules.Casts.ResolveUnknownTypes, ConvRules.MainForm.HourGlass, ConvRules.MainForm.TConvRulesForm.ActiveConditionals, ConvRules.MainForm.TConvRulesForm.ActiveLinks, ConvRules.MainForm.TConvRulesForm.AssignLink, ConvRules.MainForm.TConvRulesForm.CanCast, ConvRules.MainForm.TConvRulesForm.DoAutoMatch.LeafName, ConvRules.MainForm.TConvRulesForm.FindLinkForFrom, ConvRules.MainForm.TConvRulesForm.LoadGridForBlock, ConvRules.MainForm.TConvRulesForm.RefreshRulesList (+9 more)</para>
      /// <para>Complexity: 19 (cyclomatic, outer body), 132 lines (full implementation)</para>
      /// <para>Reads: FActiveHdr, FToTree, FFromTree</para>
      /// <seealso cref="ConvRules.Casts.ResolveUnknownTypes"/>
      /// <seealso cref="ConvRules.MainForm.HourGlass"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveConditionals"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveLinks"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.AssignLink"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure DoAutoMatch(Sender: TObject);
      /// <summary><!-- drag-lint:auto sum -->The rules that convert the selected class.
      /// Retired on 2026-09-16 when the tab was hidden and never rebuilt, which left the
      /// list permanently empty while it was still the grid's selection model. It is now
      /// driven by the class list above it: Items[k].Data carries the catalogue index, as
      /// it always did. FRulesEntries is filled in lockstep so RulesSelectItem can
      /// recover the full entry for a row whose header index is -1 (a cross-book rule).</summary>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: ConvRules.MainForm.TConvRulesForm.ChooseTargetForNewRule (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.DepthChanged (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.DoAddRuleForSelectedClass (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.DoAssign (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.DoAutoMatch (ConvRules.MainForm.pas) (+10 more)</para>
      /// <para>Calls: ConvRules.MainForm.TConvRulesForm.RefreshRuleMarks, ConvRules.RuleCatalog.HeaderIndexFor, ConvRules.RuleCatalog.RulesForType, ExtractFileName, NativeInt, Pointer</para>
      /// <para>Reads: FRules, FSelectedFormType, FCatalog, FBook   Writes: FRulesEntries</para>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.RefreshRuleMarks"/>
      /// <seealso cref="ConvRules.RuleCatalog.HeaderIndexFor"/>
      /// <seealso cref="ConvRules.RuleCatalog.RulesForType"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveAppliedNames"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveConditionals"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure RefreshRulesList;
      /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
      /// <param name="Item"><!-- drag-lint:auto type -->TListItem</param>
      /// <param name="Selected"><!-- drag-lint:auto type -->Boolean</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: ConvRules.MainForm.TConvRulesForm.LoadGridForBlock, ConvRules.MainForm.TConvRulesForm.SetStatus, ConvRules.RuleCatalog.BareTypeName, ExtractFileName, Format, Integer</para>
      /// <para>Reads: FRulesEntries</para>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.LoadGridForBlock"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.SetStatus"/>
      /// <seealso cref="ConvRules.RuleCatalog.BareTypeName"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveAppliedNames"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveConditionals"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure RulesSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
      /// <summary>Opens the cross-book prompt for the selected FRules row, via
      /// OpenOwningRuleEntry -- the ONE place that prompt can fire from FRules.
      /// A same-book row needs no action: RulesSelectItem already loaded it.</summary>
      /// <param name="Sender">Unused; matches TNotifyEvent.</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: ConvRules.MainForm.TConvRulesForm.OpenOwningRuleEntry, Integer</para>
      /// <para>Reads: FRules, FRulesEntries</para>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.OpenOwningRuleEntry"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveAppliedNames"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveConditionals"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveLinks"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.AddDerivedUnitRules"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure RulesDblClick(Sender: TObject);
      /// <param name="AHdrIdx"><!-- drag-lint:auto type -->Integer</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: ConvRules.MainForm.TConvRulesForm.DepthChanged (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.DoAutoMatch (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.DoMappings (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.DoNewConversion (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.OpenOwningRuleEntry (ConvRules.MainForm.pas) (+2 more)</para>
      /// <para>Calls: ConvRules.Engine.TEngineAdapter.GetProptree, ConvRules.MainForm.HourGlass, ConvRules.MainForm.TConvRulesForm.PrepareEngineForTrees, ConvRules.MainForm.TConvRulesForm.RefreshGrid, ConvRules.MainForm.TConvRulesForm.RefreshPool, ConvRules.MainForm.TConvRulesForm.SetStatus, ConvRules.MainForm.TConvRulesForm.UpdateMenuEnabled, Default, Format, Trim</para>
      /// <para>Complexity: 12 (cyclomatic, outer body), 109 lines (full implementation)</para>
      /// <para>Reads: FMiOnlyType, FBook, FCbFrom, FCbTo, FFromTree, FSurfaceMinVis, FEngine, FToTree (+7 more)   Writes: FTreeLoads, FActiveHdr, FPoolTypeFilter, FFromTree, FToTree, FLastLoadCancelled, FCancelStatus</para>
      /// <para>UI thread only -- touches Application</para>
      /// <seealso cref="ConvRules.Engine.TEngineAdapter.GetProptree"/>
      /// <seealso cref="ConvRules.MainForm.HourGlass"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.PrepareEngineForTrees"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.RefreshGrid"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.RefreshPool"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure LoadGridForBlock(AHdrIdx: Integer);
      /// <summary><!-- drag-lint:auto sum -->A From leaf with no #link may still be
      /// spoken for: an applied #mapping can decide it conditionally, and such a row
      /// shows '&lt;conditional: N cases&gt;' in the To column rather than reading as
      /// unassigned. The conditional list is built ONCE per refresh (the two passes below
      /// both consult it), because the alternative is rescanning every node for every
      /// leaf.</summary>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: ConvRules.MainForm.TConvRulesForm.DoClearGridFindFrom (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.DoClearGridFindTo (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.GridFilterChange (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.LoadGridForBlock (ConvRules.MainForm.pas)</para>
      /// <para>Calls: ConditionalCasesOf, ConvRules.MainForm.GridRowMatchesFilter, ConvRules.MainForm.TConvRulesForm.ActiveConditionals, ConvRules.MainForm.TConvRulesForm.FindLinkForFrom, ConvRules.MainForm.TConvRulesForm.RefreshGrid.ToCellFor, ConvRules.Model.PropCellText, Format, LeafType, Max, Trim</para>
      /// <para>Complexity: 10 (cyclomatic, outer body), 77 lines (full implementation)</para>
      /// <para>Reads: FGridFindFrom, FGridFindTo, FFromTree, FGrid, FLblGridMatch</para>
      /// <seealso cref="ConvRules.MainForm.GridRowMatchesFilter"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveConditionals"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.FindLinkForFrom"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.RefreshGrid.ToCellFor"/>
      /// <seealso cref="ConvRules.Model.PropCellText"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure RefreshGrid;
      /// <summary><!-- drag-lint:auto sum -->Shared OnChange for both grid filter boxes
      /// -- narrows the grid to the current From/To substrings on every keystroke.
      /// Guarded like PoolFilter: no active block means no trees to filter yet.</summary>
      /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: ConvRules.MainForm.TConvRulesForm.RefreshGrid</para>
      /// <para>Reads: FActiveHdr</para>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.RefreshGrid"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveAppliedNames"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveConditionals"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveLinks"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.AddDerivedUnitRules"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure GridFilterChange(Sender: TObject);
      /// <summary><!-- drag-lint:auto sum -->Clear button for the From grid filter:
      /// empties only its own box and refreshes.</summary>
      /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: ConvRules.MainForm.TConvRulesForm.RefreshGrid</para>
      /// <para>Reads: FGridFindFrom, FActiveHdr</para>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.RefreshGrid"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveAppliedNames"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveConditionals"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveLinks"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.AddDerivedUnitRules"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure DoClearGridFindFrom(Sender: TObject);
      /// <summary><!-- drag-lint:auto sum -->Clear button for the To grid filter: empties
      /// only its own box and refreshes.</summary>
      /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: ConvRules.MainForm.TConvRulesForm.RefreshGrid</para>
      /// <para>Reads: FGridFindTo, FActiveHdr</para>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.RefreshGrid"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveAppliedNames"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveConditionals"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveLinks"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.AddDerivedUnitRules"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure DoClearGridFindTo(Sender: TObject);
      /// <summary>Prompts for one or more .dfm/.pas files, scans them via
      /// ConvRules.Usage.ComputeUsage for the active rule's From class, and marks the
      /// used From properties green in the grid. No-op with a status message when no
      /// conversion is selected.</summary>
      /// <summary>Harvests the component types of the examined .dfm file(s) into the
      /// form-types panel.</summary>
      /// <param name="ADfmTexts">The .dfm contents Examine just read.</param>
      /// <remarks>
      /// Deliberately independent of FActiveHdr: the panel exists to CHOOSE
      /// a From class, so it must work before any conversion is selected. Skip marks
      /// are re-applied after every rebuild (ApplySkipMarks, from the persisted skip
      /// file), so a re-Examine of the same form never undoes a mark. Also calls ApplySkipMarks after the rebuild
      /// (fix round 1/5, Task 9 CRITICAL #1) -- this is the "Open form..."/Examine
      /// BUTTON path, a different entry point from LoadFile's --form path, and it
      /// did not re-stamp from the persisted skip file: a class already marked
      /// skip on disk came back unmarked, and the next save then erased the mark.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: ConvRules.MainForm.TConvRulesForm.LoadFormFiles (ConvRules.MainForm.pas)</para>
      /// <para>Calls: ConvRules.FormTypes.MergeFormTypes, ConvRules.FormTypes.ScanDfmTypes, ConvRules.MainForm.HourGlass, ConvRules.MainForm.TConvRulesForm.ApplySkipMarks, ConvRules.MainForm.TConvRulesForm.LoadDescendantSet, ConvRules.MainForm.TConvRulesForm.RefreshFormTypes, ConvRules.MainForm.TConvRulesForm.RescanRulesFolder, SameText</para>
      /// <para>Reads: FFormTypeRows, FVisualSet, FCatalog   Writes: FFormTypeRows, FHarvestedUnitPath, FVisualSet, FComponentSet, FPersistentSet</para>
      /// <seealso cref="ConvRules.FormTypes.MergeFormTypes"/>
      /// <seealso cref="ConvRules.FormTypes.ScanDfmTypes"/>
      /// <seealso cref="ConvRules.MainForm.HourGlass"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ApplySkipMarks"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.LoadDescendantSet"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure HarvestFormTypes(const ADfmTexts: TArray<string>);
      /// <summary>Re-applies Visual/Ruled decoration and repaints the list.</summary>
      /// <remarks>
      /// Cheap and idempotent -- called on every filter keystroke. The
      /// TypeIsExcluded filter pass lives on the Apply button (ApplyNamedFilterClick);
      /// this only tallies RowState.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: ConvRules.MainForm.TConvRulesForm.ApplyNamedFilterClick (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.ClassSearchChange (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.FormTypeCheckClick (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.HarvestFormTypes (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.HarvestUnitClasses (ConvRules.MainForm.pas) (+4 more)</para>
      /// <para>Calls: ConvRules.FormTypes.CountRows, ConvRules.FormTypes.FormTypesProgressCaption, ConvRules.FormTypes.VisibleRowIndexes, ConvRules.MainForm.TConvRulesForm.ClassSearchText, ConvRules.RuleCatalog.RulesForType, ExtractFileName</para>
      /// <para>Complexity: 12 (cyclomatic, outer body), 66 lines (full implementation)</para>
      /// <para>Reads: FFormTypeList, FFilterMemo, FFormTypeRows, FVisualSet, FComponentSet, FPersistentSet, FCatalog, FVisibleRows (+2 more)   Writes: FFormTypeRows, FVisibleRows</para>
      /// <seealso cref="ConvRules.FormTypes.CountRows"/>
      /// <seealso cref="ConvRules.FormTypes.FormTypesProgressCaption"/>
      /// <seealso cref="ConvRules.FormTypes.VisibleRowIndexes"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ClassSearchText"/>
      /// <seealso cref="ConvRules.RuleCatalog.RulesForType"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure RefreshFormTypes;
      /// <summary>The FFormTypeRows index the user has selected, or -1.</summary>
      /// <returns>-1 when FFormTypeList does not exist yet, nothing is selected, or
      /// the selection maps (via FVisibleRows) to a row index that no longer fits
      /// FFormTypeRows.</returns>
      /// <remarks>
      /// The one legal way to turn a FFormTypeList.ItemIndex into a
      /// FFormTypeRows index -- the two are the same number only when nothing is
      /// filtered, so every handler routes through this rather than indexing
      /// FFormTypeRows with ItemIndex directly. The bounds logic itself is
      /// ConvRules.FormTypes.ResolveSelectedRow, tested there headlessly; this is
      /// just the UI-facing wrapper that supplies FFormTypeList.ItemIndex.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: ConvRules.MainForm.TConvRulesForm.DoAddRuleForSelectedClass (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.FormTypeCheckClick (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.FormTypeClick (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.FormTypeDblClick (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.ToggleFormTypeSkip (ConvRules.MainForm.pas)</para>
      /// <para>Calls: ConvRules.FormTypes.ResolveSelectedRow</para>
      /// <para>Returns: -1; ResolveSelectedRow(FVisibleRows, FFormTypeList.ItemIndex, Length(FFormTypeRows))</para>
      /// <para>Reads: FFormTypeList, FVisibleRows, FFormTypeRows</para>
      /// <seealso cref="ConvRules.FormTypes.ResolveSelectedRow"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveAppliedNames"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveConditionals"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveLinks"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.AddDerivedUnitRules"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function SelectedRowIndex: Integer;
      /// <summary>The class-search text, or '' when the search box does not exist
      /// yet.</summary>
      /// <returns><!-- drag-lint:auto -->string -- Observed: ''; Trim(FRulesFilter.Text).</returns>
      /// <remarks>
      /// FRulesFilter is the class search box: a partial, case-insensitive match
      /// against form-type class names. It changes only which rows RefreshFormTypes
      /// shows -- never a check state.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: ConvRules.MainForm.TConvRulesForm.RefreshFormTypes (ConvRules.MainForm.pas)</para>
      /// <para>Calls: Trim</para>
      /// <para>Reads: FRulesFilter</para>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveAppliedNames"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveConditionals"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveLinks"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.AddDerivedUnitRules"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.AddHarvest"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function ClassSearchText: string;
      /// <summary>Rescans FRulesFolder into FCatalog and rewrites its index file.</summary>
      /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: ConvRules.MainForm.TConvRulesForm.ChooseTargetForNewRule (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.HarvestFormTypes (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.LoadText (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.SaveBook (ConvRules.MainForm.pas)</para>
      /// <para>Calls: ConvRules.MainForm.TConvRulesForm.ApplySkipMarks, ConvRules.MainForm.TConvRulesForm.LoadSkipList, ConvRules.MainForm.TConvRulesForm.RefreshFormTypes, ConvRules.MainForm.TConvRulesForm.RulesFolderNow, ConvRules.MainForm.TConvRulesForm.SaveSkipList, ConvRules.MainForm.TConvRulesForm.SetError, ConvRules.MainForm.TConvRulesForm.SetStatus, ConvRules.RuleCatalog.CatalogToIndexText, ConvRules.RuleCatalog.FindDuplicates, ConvRules.RuleCatalog.SameBookDups, ConvRules.RuleCatalog.ScanRulesFolder, ExtractFileName, Format</para>
      /// <para>Reads: FCatalog, FSkipMarksDirty, FLastSkipLoadFailed, FCatalogDups   Writes: FCatalog, FCatalogDups, FRulesFolder</para>
      /// <para>Catches: Exception (swallowed)</para>
      /// <para>Touches: file system</para>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ApplySkipMarks"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.LoadSkipList"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.RefreshFormTypes"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.RulesFolderNow"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.SaveSkipList"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure RescanRulesFolder(Sender: TObject);
      /// <summary>Single-click SELECTS a row -- shows its state on the status
      /// line and touches nothing else.</summary>
      /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
      /// <remarks>
      /// Deliberately does not write FCbFrom, FCbTo or the grid: the class
      /// list is navigated with the keyboard as much as the mouse, and an arrow key
      /// that rewrote the From box and reloaded the grid on every move would make
      /// browsing destructive. Loading From/To and the grid is FormTypeDblClick's
      /// job. Also enables/disables FBtnAddRule to match whether a row is selected.
      /// Fires whether the row is greyed or not, by design: a greyed row is
      /// a hint, never a prohibition.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: ConvRules.FormTypes.RowState, ConvRules.MainForm.TConvRulesForm.RefreshRulesList, ConvRules.MainForm.TConvRulesForm.SelectedRowIndex, ConvRules.MainForm.TConvRulesForm.SetStatus, Format</para>
      /// <para>Reads: FBtnAddRule, FFormTypeRows   Writes: FSelectedFormType</para>
      /// <seealso cref="ConvRules.FormTypes.RowState"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.RefreshRulesList"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.SelectedRowIndex"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.SetStatus"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveAppliedNames"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure FormTypeClick(Sender: TObject);
      /// <summary>Double-click ACTS: loads From (and To, when unambiguous) and
      /// the grid.</summary>
      /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
      /// <remarks>
      /// With no rule yet for the class, only From is set -- the user picks a
      /// To class and chooses Conversion &gt; New Conversion. With exactly ONE rule, that rule
      /// opens directly, via OpenOwningRuleEntry. With SEVERAL (RulesForType,
      /// ConvRules.RuleCatalog.pas), TRuleChooserForm.Execute
      /// (ConvRules.RuleChooser.pas) lets the user pick which one to open, or say
      /// "Add a new rule..." for a different To on the same From -- one From class
      /// may legitimately convert to several To classes across rule books (owner
      /// ruling 2026-09-20). Every "open" path, single-rule or chosen from the
      /// picker, goes through OpenOwningRuleEntry -- the one implementation of the
      /// cross-book save/discard prompt.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: ConvRules.MainForm.TConvRulesForm.OpenOwningRuleEntry, ConvRules.MainForm.TConvRulesForm.RefreshRulesList, ConvRules.MainForm.TConvRulesForm.SelectedRowIndex, ConvRules.MainForm.TConvRulesForm.SetStatus, ConvRules.RuleCatalog.RulesForType, ConvRules.RuleChooser.TRuleChooserForm.Execute, ExtractFileName, Format</para>
      /// <para>Reads: FCbFrom, FFormTypeRows, FCatalog, FCbTo, FLastLoadCancelled   Writes: FSelectedFormType</para>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.OpenOwningRuleEntry"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.RefreshRulesList"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.SelectedRowIndex"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.SetStatus"/>
      /// <seealso cref="ConvRules.RuleCatalog.RulesForType"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure FormTypeDblClick(Sender: TObject);
      /// <summary>Looks up ATypeName's FIRST catalogued rule (FindRuleForType)
      /// and opens it.</summary>
      /// <param name="ATypeName">A bare or qualified type name.</param>
      /// <returns>False when nothing was opened -- not catalogued, the user cancelled,
      /// a save failed, or the index is stale. The reason is already on the status bar.</returns>
      /// <remarks>
      /// Thin wrapper kept for the callers that still name a TYPE rather than
      /// an already-chosen entry (New Conversion when it finds the type already
      /// ruled). The actual opening -- the cross-book save/discard prompt, the
      /// block lookup, selecting it in FRules -- is OpenOwningRuleEntry, so a type
      /// name and a picker-chosen entry both open through the SAME code.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: ConvRules.MainForm.TConvRulesForm.ChooseTargetForNewRule (ConvRules.MainForm.pas)</para>
      /// <para>Calls: ConvRules.MainForm.TConvRulesForm.OpenOwningRuleEntry, ConvRules.MainForm.TConvRulesForm.SetError, ConvRules.RuleCatalog.FindRuleForType, Format</para>
      /// <para>Returns: False; OpenOwningRuleEntry(Entry)</para>
      /// <para>Reads: FCatalog</para>
      /// <para>Pure</para>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.OpenOwningRuleEntry"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.SetError"/>
      /// <seealso cref="ConvRules.RuleCatalog.FindRuleForType"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveAppliedNames"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveConditionals"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function OpenOwningRule(const ATypeName: string): Boolean;
      /// <summary>Opens an ALREADY-CHOSEN catalog entry: when it lives in another
      /// book, the unsaved-changes guard (ConfirmDiscard) and that book's load; then
      /// selects its block.</summary>
      /// <param name="AEntry">A catalog entry -- from FindRuleForType (the "first
      /// rule" case) or from the user's pick in TRuleChooserForm (the "several
      /// rules" case).</param>
      /// <returns>False when nothing was opened -- the user cancelled the
      /// unsaved-changes prompt, a save failed, or AEntry's book no longer has a
      /// #convert for it (a stale index). The reason is already on the status bar.</returns>
      /// <remarks>
      /// A cross-book open is an Open, so it asks only when the book has unsaved
      /// changes (ConfirmDiscard, as File > Open) -- a saved book switches silently.
      /// Extracted from OpenOwningRule's body (from the "is this a different book"
      /// test onward) so FormTypeDblClick's chooser path can open the entry the
      /// USER picked -- not necessarily FindRuleForType's first -- through the
      /// exact same guard, rather than a second copy of it. Displays
      /// BareTypeName(AEntry.FromType) rather than a caller-supplied string, since
      /// the caller may only have the entry.
      /// Whether the target block still needs loading is FActiveHdr = Hdr, not
      /// FRules.Items[Sel].Selected -- LoadFile's own auto-select-first-rule (A4,
      /// 2026-09-20) can select a row before this routine ever looks at it, so
      /// Selected no longer means "this routine hasn't loaded it yet" (fix
      /// round 1, review-task-1.md Important 1).
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: ConvRules.MainForm.TConvRulesForm.FormTypeDblClick (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.OpenOwningRule (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.RulesDblClick (ConvRules.MainForm.pas)</para>
      /// <para>Calls: ConvRules.MainForm.TConvRulesForm.ConfirmDiscard, ConvRules.MainForm.TConvRulesForm.DuplicateSitesFor, ConvRules.MainForm.TConvRulesForm.LoadFile, ConvRules.MainForm.TConvRulesForm.LoadGridForBlock, ConvRules.MainForm.TConvRulesForm.SetError, ConvRules.MainForm.TConvRulesForm.SetStatus, ConvRules.RuleCatalog.BareTypeName, ConvRules.RuleCatalog.HeaderIndexFor, ExtractFileName, Format, Integer, SameText</para>
      /// <para>Returns: False; True</para>
      /// <para>Complexity: 11 (cyclomatic, outer body), 88 lines (full implementation)</para>
      /// <para>Reads: FFilePath, FBook, FRules, FActiveHdr, FLastLoadCancelled   Writes: FLastLoadCancelled, FPendingSelectEntry, FHasPendingSelectEntry</para>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ConfirmDiscard"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.DuplicateSitesFor"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.LoadFile"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.LoadGridForBlock"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.SetError"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function OpenOwningRuleEntry(const AEntry: TRuleCatalogEntry): Boolean;
      /// <summary>"+ Add rule for this class": sets From to the selected row's
      /// type and clears To, same as double-clicking an UNRULED class.</summary>
      /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
      /// <remarks>
      /// Exists because a class with exactly ONE rule never opens
      /// TRuleChooserForm (FormTypeDblClick opens that rule directly), so without
      /// this button a second To for the same From class (R3.5) would be
      /// unreachable from a single-ruled row. Enabled/disabled by FormTypeClick.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: ConvRules.MainForm.TConvRulesForm.RefreshRulesList, ConvRules.MainForm.TConvRulesForm.SelectedRowIndex, ConvRules.MainForm.TConvRulesForm.SetStatus, Format</para>
      /// <para>Reads: FCbFrom, FFormTypeRows, FCbTo   Writes: FSelectedFormType</para>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.RefreshRulesList"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.SelectedRowIndex"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.SetStatus"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveAppliedNames"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveConditionals"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure DoAddRuleForSelectedClass(Sender: TObject);
      /// <summary>Toggles the selected row's Skipped mark.</summary>
      /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: ConvRules.FormTypes.ListIndexForRow, ConvRules.MainForm.TConvRulesForm.RefreshFormTypes, ConvRules.MainForm.TConvRulesForm.SaveSkipList, ConvRules.MainForm.TConvRulesForm.SelectedRowIndex</para>
      /// <para>Reads: FFormTypeRows, FVisibleRows, FFormTypeList   Writes: FFormTypeRows</para>
      /// <seealso cref="ConvRules.FormTypes.ListIndexForRow"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.RefreshFormTypes"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.SaveSkipList"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.SelectedRowIndex"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveAppliedNames"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure ToggleFormTypeSkip(Sender: TObject);
      /// <summary>Applies the checklist's ticked state to the selected row's
      /// Skipped flag and persists it immediately.</summary>
      /// <param name="Sender">Unused; required by TCheckListBox.OnClickCheck.</param>
      /// <remarks>
      /// Checked means "we are not converting this class" -- an explicit user
      /// decision, saved on the spot rather than at some later Save the user
      /// may never reach.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: ConvRules.MainForm.TConvRulesForm.RefreshFormTypes, ConvRules.MainForm.TConvRulesForm.SaveSkipList, ConvRules.MainForm.TConvRulesForm.SelectedRowIndex</para>
      /// <para>Reads: FFormTypeRows, FFormTypeList   Writes: FFormTypeRows</para>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.RefreshFormTypes"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.SaveSkipList"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.SelectedRowIndex"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveAppliedNames"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveConditionals"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure FormTypeCheckClick(Sender: TObject);
      /// <summary>Owner-draws one form-type row: V/N/? mark, name, count, why dimmed.</summary>
      /// <param name="AControl"><!-- drag-lint:auto type -->TWinControl</param>
      /// <param name="AIndex"><!-- drag-lint:auto type -->Integer</param>
      /// <param name="ARect"><!-- drag-lint:auto type -->TRect</param>
      /// <param name="AState"><!-- drag-lint:auto type -->TOwnerDrawState</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: ConvRules.FormTypes.DescribeFormTypeRow, ConvRules.FormTypes.ResolveSelectedRow, ConvRules.FormTypes.RowState, TCheckListBox</para>
      /// <para>Reads: FVisibleRows, FFormTypeRows</para>
      /// <para>UI thread only -- touches AControl</para>
      /// <para>Pure</para>
      /// <seealso cref="ConvRules.FormTypes.DescribeFormTypeRow"/>
      /// <seealso cref="ConvRules.FormTypes.ResolveSelectedRow"/>
      /// <seealso cref="ConvRules.FormTypes.RowState"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveAppliedNames"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveConditionals"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure FormTypeDrawItem(AControl: TWinControl; AIndex: Integer; ARect: TRect; AState: TOwnerDrawState);
      /// <summary>Bare names of every descendant of AAncestor, as a fast lookup set.</summary>
      /// <param name="AAncestor">e.g. 'TControl'. One engine call, ~1.5 s.</param>
      /// <returns>An owned list; EMPTY (never nil) when the engine cannot answer, so
      /// callers cannot mistake "no answer" for "not a descendant".</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: ConvRules.MainForm.TConvRulesForm.HarvestFormTypes (ConvRules.MainForm.pas)</para>
      /// <para>Calls: ConvRules.Engine.TEngineAdapter.ListDescendantsOf/3, Trim</para>
      /// <para>Returns: TStringList.Create</para>
      /// <para>Reads: FEngine</para>
      /// <para>Owns returned: new (caller owns)</para>
      /// <seealso cref="ConvRules.Engine.TEngineAdapter.ListDescendantsOf"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveAppliedNames"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveConditionals"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveLinks"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.AddDerivedUnitRules"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function LoadDescendantSet(const AAncestor: string; out AErr: string): TStringList;
      /// <summary>How many rules in the catalog claim ATypeName; 0 or 1 is healthy.</summary>
      /// <param name="ATypeName">A bare or qualified type name.</param>
      /// <returns>The number of sites, so a caller can render "+N DUPLICATE".</returns>
      /// <remarks>
      /// <!-- drag-lint:auto -->The same .pas texts are also run through ScanUsesClauses, and the
      /// units they name become CANDIDATE rows on the Unit Rules tab -- a work list, not an edit.
      /// The rule book is not touched by any of this.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: ConvRules.MainForm.TConvRulesForm.OpenOwningRuleEntry (ConvRules.MainForm.pas)</para>
      /// <para>Calls: ConvRules.RuleCatalog.BareTypeName, SameText</para>
      /// <para>Returns: 0; Length(Dup.Entries)</para>
      /// <para>Reads: FCatalogDups</para>
      /// <seealso cref="ConvRules.RuleCatalog.BareTypeName"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveAppliedNames"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveConditionals"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveLinks"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.AddDerivedUnitRules"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function DuplicateSitesFor(const ATypeName: string): Integer;
      /// <summary>The declaring unit of ATypeName, memoised for the session.</summary>
      /// <param name="ATypeName"><!-- drag-lint:auto type -->const string</param>
      /// <returns>'' when the engine cannot resolve it -- which must NOT be read as
      /// "not a standard control".</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: ConvRules.MainForm.TConvRulesForm.ApplyNamedFilterClick (ConvRules.MainForm.pas)</para>
      /// <para>Calls: ConvRules.Engine.TEngineAdapter.DeclaringUnitOf, UpperCase</para>
      /// <para>Returns: FEngine.DeclaringUnitOf(ATypeName)</para>
      /// <para>Reads: FDeclUnits, FEngine   Writes: FDeclUnits</para>
      /// <seealso cref="ConvRules.Engine.TEngineAdapter.DeclaringUnitOf"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveAppliedNames"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveConditionals"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveLinks"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.AddDerivedUnitRules"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function DeclaringUnitCached(const ATypeName: string): string;
      /// <summary>Browses for form/source files, starting in the last-used folder.</summary>
      /// <param name="AFiles">Receives the chosen paths, sibling-expanded.</param>
      /// <returns>False when the user cancels; AFiles is then untouched.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: ConvRules.MainForm.TConvRulesForm.DoBrowseFromUnit (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.DoExamine (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.DoOpenForm (ConvRules.MainForm.pas)</para>
      /// <para>Calls: ConvRules.MainForm.TConvRulesForm.ExpandUnitSiblings, ConvRules.MainForm.TConvRulesForm.SetLastFormDir, ExtractFileDir</para>
      /// <para>Returns: False; Length(AFiles) &gt; 0</para>
      /// <para>Reads: FLastFormDir</para>
      /// <para>Mutates: AFiles (out)</para>
      /// <para>Touches: file system</para>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ExpandUnitSiblings"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.SetLastFormDir"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveAppliedNames"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveConditionals"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveLinks"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function PickFormFiles(out AFiles: TArray<string>): Boolean;
      /// <summary>Reads the given files, harvests their types, and -- only when a
      /// conversion is selected -- marks its used From properties.</summary>
      /// <param name="AFiles">Absolute paths; unreadable ones are reported, not fatal.</param>
      /// <remarks>
      /// The single load path. The Conversion menu's Examine, the panel's Open form
      /// button and --form all funnel through here, so none of them can drift.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: ConvRules.MainForm.TConvRulesForm.Create (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.DoExamine (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.DoOpenForm (ConvRules.MainForm.pas)</para>
      /// <para>Calls: ConvRules.MainForm.HourGlass, ConvRules.MainForm.TConvRulesForm.HarvestFormTypes, ConvRules.MainForm.TConvRulesForm.HarvestUsedUnits, ConvRules.MainForm.TConvRulesForm.RefreshUnitList, ConvRules.MainForm.TConvRulesForm.SetStatus, ConvRules.MainForm.TConvRulesForm.ShowUsageReport, ConvRules.MainForm.TConvRulesForm.UpdateMenuEnabled, ConvRules.Usage.ComputeUsage, Copy, ExtractFileExt, ExtractFileName, Format, LastDelimiter, SameText</para>
      /// <para>Complexity: 10 (cyclomatic, outer body), 104 lines (full implementation)</para>
      /// <para>Reads: FUsedFiles, FActiveHdr, FFormTypeRows, FExamineInfo, FFromTree, FBook, FUnitCandidates, FGrid   Writes: FUsedFiles, FExamineInfo, FUsedProps</para>
      /// <para>Catches: Exception (swallowed)</para>
      /// <para>Touches: file system</para>
      /// <seealso cref="ConvRules.MainForm.HourGlass"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.HarvestFormTypes"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.HarvestUsedUnits"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.RefreshUnitList"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.SetStatus"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure LoadFormFiles(const AFiles: TArray<string>);
      /// <summary>Adds each path's sibling .pas/.dfm when it exists.</summary>
      /// <param name="APaths">Chosen paths.</param>
      /// <returns>The input plus any siblings, de-duplicated.</returns>
      /// <remarks>
      /// A Delphi form IS the pair: the .dfm carries the component types and
      /// the .pas carries the uses clause and the property access sites. Opening one
      /// and silently ignoring the other would answer half of every question.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: ConvRules.MainForm.TConvRulesForm.Create (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.PickFormFiles (ConvRules.MainForm.pas)</para>
      /// <para>Calls: ChangeFileExt, ConvRules.MainForm.TConvRulesForm.ExpandUnitSiblings.Take, ExtractFileExt, LowerCase, Trim</para>
      /// <para>Returns: nil</para>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ExpandUnitSiblings.Take"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveAppliedNames"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveConditionals"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveLinks"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.AddDerivedUnitRules"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function ExpandUnitSiblings(const APaths: TArray<string>): TArray<string>;
      /// <summary>Records and persists the folder the Open dialog should start in.</summary>
      /// <param name="ADir"><!-- drag-lint:auto type -->const string</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: ConvRules.MainForm.TConvRulesForm.DoAddSource (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.PickFormFiles (ConvRules.MainForm.pas)</para>
      /// <para>Calls: ConvRules.MainForm.TConvRulesForm.SetStatus, Trim</para>
      /// <para>Writes: FLastFormDir</para>
      /// <para>Catches: ERegistryException (swallowed)</para>
      /// <para>Touches: registry</para>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.SetStatus"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveAppliedNames"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveConditionals"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveLinks"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.AddDerivedUnitRules"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure SetLastFormDir(const ADir: string);
      /// <summary>Put a NON-PROJECT unit into the From Unit box: browse for a
      /// loose .pas/.dfm pair and select its path in the combo.</summary>
      /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
      /// <remarks>
      /// The combo itself only ever lists project members
      /// (<see cref="CbLoadUnits"/>), so this is the only route to converting a
      /// unit the project has never included.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: ConvRules.MainForm.TConvRulesForm.HarvestUnitFile, ConvRules.MainForm.TConvRulesForm.PickFormFiles, ConvRules.MainForm.TConvRulesForm.SetStatus, ExtractFileExt, ExtractFileName, Format, SameText</para>
      /// <para>Reads: FCbUnit, FUnitCandidates</para>
      /// <para>Pure</para>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.HarvestUnitFile"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.PickFormFiles"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.SetStatus"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveAppliedNames"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveConditionals"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure DoBrowseFromUnit(Sender: TObject);
      /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: ConvRules.MainForm.TConvRulesForm.DoAddSource, ConvRules.MainForm.TConvRulesForm.LoadFormFiles, ConvRules.MainForm.TConvRulesForm.PickFormFiles</para>
      /// <para>Reads: FTabs, FTabUnits</para>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.DoAddSource"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.LoadFormFiles"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.PickFormFiles"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveAppliedNames"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveConditionals"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure DoOpenForm      (Sender: TObject);
      /// <summary>Panel button: browse for a form, then load it.</summary>
      /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: ConvRules.MainForm.TConvRulesForm.LoadFormFiles, ConvRules.MainForm.TConvRulesForm.PickFormFiles</para>
      /// <para>Pure</para>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.LoadFormFiles"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.PickFormFiles"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveAppliedNames"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveConditionals"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveLinks"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure DoExamine(Sender: TObject);
      /// <summary>Drops the current examination (FUsedProps/FUsedFiles/FExamineInfo)
      /// and repaints the grid with no rows marked.</summary>
      /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: ConvRules.MainForm.TConvRulesForm.RefreshRulesList, ConvRules.MainForm.TConvRulesForm.RefreshUnitList, ConvRules.MainForm.TConvRulesForm.SetStatus, ConvRules.MainForm.TConvRulesForm.UpdateMenuEnabled</para>
      /// <para>Reads: FGrid   Writes: FUsedProps, FUsedFiles, FUnitCandidates, FUsedUnitRefs, FExamineInfo, FSelectedFormType</para>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.RefreshRulesList"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.RefreshUnitList"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.SetStatus"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.UpdateMenuEnabled"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveAppliedNames"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure DoClearExamine(Sender: TObject);
      /// <summary>Shows a small read-only report window listing used property names
      /// that matched no From-tree leaf (ConvRules.Usage TUsageSet.Missing).</summary>
      /// <param name="AMissing"><!-- drag-lint:auto type -->const TArray&lt;string&gt;</param>
      /// <param name="ALoose"><!-- drag-lint:auto type -->const TArray&lt;string&gt;</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: ConvRules.MainForm.TConvRulesForm.LoadFormFiles (ConvRules.MainForm.pas)</para>
      /// <para>Calls: Format</para>
      /// <para>UI thread only -- touches F</para>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveAppliedNames"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveConditionals"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveLinks"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.AddDerivedUnitRules"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.AddHarvest"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure ShowUsageReport(const AMissing, ALoose: TArray<string>);
      /// <summary>FGrid.OnDrawCell: paints a row green when its From path is used per
      /// the active examination (FUsedProps), else the normal fixed/selected/window
      /// colours. Every colour is resolved through StyleServices, so the grid follows
      /// the active VCL style. Requires FGrid.DefaultDrawing = False to own painting.</summary>
      /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
      /// <param name="ACol"><!-- drag-lint:auto type -->Integer</param>
      /// <param name="ARow"><!-- drag-lint:auto type -->Integer</param>
      /// <param name="Rect"><!-- drag-lint:auto type -->TRect</param>
      /// <param name="State"><!-- drag-lint:auto type -->TGridDrawState</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: ColorToRGB, ConvRules.MainForm.PathOfGridCell, ConvRules.MainForm.TConvRulesForm.FindLinkForFrom, ConvRules.Theme.ExamineRowColor, ConvRules.Usage.IsRowUsed, ConvRules.ValidateScope.MarksText, Integer, TColor</para>
      /// <para>Complexity: 13 (cyclomatic, outer body), 46 lines (full implementation)</para>
      /// <para>Reads: FGrid, FUsedProps, FThemeMode</para>
      /// <seealso cref="ConvRules.MainForm.PathOfGridCell"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.FindLinkForFrom"/>
      /// <seealso cref="ConvRules.Theme.ExamineRowColor"/>
      /// <seealso cref="ConvRules.Usage.IsRowUsed"/>
      /// <seealso cref="ConvRules.ValidateScope.MarksText"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure GridDrawCell(Sender: TObject; ACol, ARow: Integer; Rect: TRect; State: TGridDrawState);
      { Builds the main menu (File / Conversion / Mapping / Uses Units / View). Called
      first from BuildUI so the menu bar is in place before the panels claim the
      client area. }
      /// <summary><!-- drag-lint:auto sum -->Builds the main menu (File / Conversion /
      /// Mapping / Uses Units / View). Called first from BuildUI so the menu bar is in
      /// place before the panels claim the client area.</summary>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: ConvRules.MainForm.TConvRulesForm.BuildUI (ConvRules.MainForm.pas)</para>
      /// <para>Calls: ConvRules.MainForm.TConvRulesForm.AddMenuCmd, ConvRules.MainForm.TConvRulesForm.BuildMenu.Top, ShortCut</para>
      /// <para>Reads: FMnuFile, FMnuConversion, FMnuTheme   Writes: FMnuFile, FMiFileSave, FMiFileSaveAs, FMiFileCurate, FMnuConversion, FMiExamine, FMiClearExamine, FMiAutoMatch (+7 more)</para>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.AddMenuCmd"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.BuildMenu.Top"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveAppliedNames"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveConditionals"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveLinks"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure BuildMenu;
      /// <summary>Appends a command item to a main-menu group.</summary>
      /// <param name="AParent">The top-level menu (File, Mapping, ...).</param>
      /// <param name="ACaption">Item caption; '-' makes a separator.</param>
      /// <param name="AHint">Shown on the status line while the item is highlighted.</param>
      /// <param name="AHandler">OnClick; nil for a separator.</param>
      /// <param name="AShortCut">0 for none. Never a bare key -- it would fire in every edit.</param>
      /// <returns>The item, owned by the form.</returns>
      function AddMenuCmd(AParent: TMenuItem; const ACaption, AHint: string; AHandler: TNotifyEvent; AShortCut: TShortCut = 0): TMenuItem;
      procedure WMEnterMenuLoop(var Msg: TMessage); message WM_ENTERMENULOOP;
      procedure WMExitMenuLoop(var Msg: TMessage); message WM_EXITMENULOOP;
      /// <summary>Application.OnHint: shows a menu item's hint on the status line
      /// only while a menu is open, so control tooltips never overwrite status
      /// messages.</summary>
      /// <param name="Sender">The Application; unused.</param>
      procedure AppHint(Sender: TObject);
      { View > Theme item handler; the item's Tag is Ord(TThemePref). }
      /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
      /// <remarks>
      /// <!-- drag-lint:auto -->View &gt; Theme item handler; the item's Tag is Ord(TThemePref).
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: ConvRules.MainForm.TConvRulesForm.SetThemePref, TThemePref</para>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.SetThemePref"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveAppliedNames"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveConditionals"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveLinks"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.AddDerivedUnitRules"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure ThemeMenuClick(Sender: TObject);
      /// <summary>File &gt; Encoding item handler: sets the open book's encoding to the
      /// item's level (Tag = Ord(TTextLevel)). Nothing is written; the next Save /
      /// Save As checks the text against it and asks when it would lose characters.</summary>
      /// <param name="Sender">The clicked TMenuItem.</param>
      procedure EncodingMenuClick(Sender: TObject);
      /// <summary>Makes ALevel the open book's encoding: FBookLevel, the File &gt;
      /// Encoding radio check, and the file label's suffix '  [&lt;LevelName&gt;]'.</summary>
      /// <param name="ALevel">The level; tlUtf16 checks no menu item (there is none).</param>
      /// <remarks>Call it AFTER anything that rewrites FLblFile.Caption: it replaces an
      /// existing '  [' suffix, so calling it twice never stacks two.</remarks>
      procedure SetBookLevel(ALevel: TTextLevel);
      { Builds FTypePopup and hangs it on both the grid and the pool. Called from
      BuildUI after both controls exist. }
      /// <summary><!-- drag-lint:auto sum -->Builds FTypePopup and hangs it on both the
      /// grid and the pool. Called from BuildUI after both controls exist.</summary>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: ConvRules.MainForm.TConvRulesForm.BuildUI (ConvRules.MainForm.pas)</para>
      /// <para>Reads: FMnuGotoDef, FTypePopup, FGrid, FPool   Writes: FTypePopup, FMnuGotoDef</para>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveAppliedNames"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveConditionals"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveLinks"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.AddDerivedUnitRules"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.AddHarvest"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure BuildTypePopup;
      { The type token of the grid or pool cell at client position APos, via
      TypeOfCell. '' when that position shows no type -- the header row, the cast
      column, blank space past the last row. ASender selects which control. }
      /// <summary><!-- drag-lint:auto sum -->The type token of the grid or pool cell at
      /// client position APos, via TypeOfCell. '' when that position shows no type -- the
      /// header row, the cast column, blank space past the last row. ASender selects
      /// which control.</summary>
      /// <param name="ASender"><!-- drag-lint:auto type -->TObject</param>
      /// <param name="APos"><!-- drag-lint:auto type -->const TPoint</param>
      /// <returns><!-- drag-lint:auto -->string -- Observed: '';
      /// TypeOfCell(FPool.Items[Idx]); TypeOfCell(FGrid.Cells[C, r]).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: ConvRules.MainForm.TConvRulesForm.GridPoolContextPopup (ConvRules.MainForm.pas)</para>
      /// <para>Calls: ConvRules.MainForm.TypeOfCell</para>
      /// <para>Reads: FPool, FGrid</para>
      /// <seealso cref="ConvRules.MainForm.TypeOfCell"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveAppliedNames"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveConditionals"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveLinks"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.AddDerivedUnitRules"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function TypeAtPos(ASender: TObject; const APos: TPoint): string;
      { FGrid/FPool.OnContextPopup -- caches the type under the cursor and re-titles
      the item. Sets Handled (suppressing the menu ENTIRELY, rather than popping an
      empty frame with one hidden item) when the cell shows no type. }
      /// <summary><!-- drag-lint:auto sum -->FGrid/FPool.OnContextPopup -- caches the
      /// type under the cursor and re-titles the item. Sets Handled (suppressing the menu
      /// ENTIRELY, rather than popping an empty frame with one hidden item) when the cell
      /// shows no type.</summary>
      /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
      /// <param name="MousePos"><!-- drag-lint:auto type -->TPoint</param>
      /// <param name="Handled"><!-- drag-lint:auto type -->var Boolean</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: ConvRules.MainForm.TConvRulesForm.TypeAtPos</para>
      /// <para>Reads: FCtxType, FMnuGotoDef   Writes: FCtxType</para>
      /// <para>Mutates: Handled (var)</para>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.TypeAtPos"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveAppliedNames"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveConditionals"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveLinks"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.AddDerivedUnitRules"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure GridPoolContextPopup(Sender: TObject; MousePos: TPoint; var Handled: Boolean);
      { FMnuGotoDef.OnClick -- resolves FCtxType and asks the running IDE to open it.
      Degrades to file:line in the status bar + on the clipboard when no IDE is
      listening; appends the member list when the type is an enum. }
      /// <summary><!-- drag-lint:auto sum -->FMnuGotoDef.OnClick -- resolves FCtxType and
      /// asks the running IDE to open it. Degrades to file:line in the status bar + on
      /// the clipboard when no IDE is listening; appends the member list when the type is
      /// an enum.</summary>
      /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: ChangeFileExt, ConvRules.Engine.TEngineAdapter.EnumMembersOf/3, ConvRules.Engine.TEngineAdapter.ResolveTypeLocation/5, ConvRules.MainForm.HourGlass, ConvRules.MainForm.TConvRulesForm.SetError, ConvRules.MainForm.TConvRulesForm.SetStatus, ConvRules.OpenSourceClient.SendOpenSource, ExtractFileName, Format</para>
      /// <para>Reads: FCtxType, FEngine</para>
      /// <para>Catches: Exception (swallowed)</para>
      /// <seealso cref="ConvRules.Engine.TEngineAdapter.EnumMembersOf"/>
      /// <seealso cref="ConvRules.Engine.TEngineAdapter.ResolveTypeLocation"/>
      /// <seealso cref="ConvRules.MainForm.HourGlass"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.SetError"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.SetStatus"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure DoGoToDefinition(Sender: TObject);
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: ConvRules.MainForm.TConvRulesForm.DoAssign (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.DoOnlyType (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.DoUnassign (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.LoadGridForBlock (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.PoolFilter (ConvRules.MainForm.pas)</para>
      /// <para>Calls: ConvRules.MainForm.TConvRulesForm.ActiveAppliedNames, ConvRules.MainForm.TConvRulesForm.ActiveLinks, ConvRules.Mappings.MappedTargetPaths, ConvRules.Model.PropCellText, LowerCase, Pos, SameText, Trim</para>
      /// <para>Reads: FBook, FPoolFind, FPool, FToTree, FPoolTypeFilter</para>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveAppliedNames"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveLinks"/>
      /// <seealso cref="ConvRules.Mappings.MappedTargetPaths"/>
      /// <seealso cref="ConvRules.Model.PropCellText"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveConditionals"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure RefreshPool;
      /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: ConvRules.Casts.ResolveUnknownTypes, ConvRules.MainForm.PathOfGridCell, ConvRules.MainForm.TConvRulesForm.ActiveConditionals, ConvRules.MainForm.TConvRulesForm.AssignLink, ConvRules.MainForm.TConvRulesForm.CanCast, ConvRules.MainForm.TConvRulesForm.FindLinkForFrom, ConvRules.MainForm.TConvRulesForm.LeafType, ConvRules.MainForm.TConvRulesForm.LeafWritable, ConvRules.MainForm.TConvRulesForm.RefreshPool, ConvRules.MainForm.TConvRulesForm.RefreshRulesList (+9 more)</para>
      /// <para>Reads: FActiveHdr, FPool, FGrid, FFromTree, FToTree</para>
      /// <seealso cref="ConvRules.Casts.ResolveUnknownTypes"/>
      /// <seealso cref="ConvRules.MainForm.PathOfGridCell"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveConditionals"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.AssignLink"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.CanCast"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure DoAssign(Sender: TObject);
      /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: ConvRules.MainForm.PathOfGridCell, ConvRules.MainForm.TConvRulesForm.FindLinkForFrom, ConvRules.MainForm.TConvRulesForm.RefreshPool, ConvRules.MainForm.TConvRulesForm.RefreshRulesList, ConvRules.MainForm.TConvRulesForm.SetStatus, ConvRules.MainForm.TConvRulesForm.SyncRawFromModel, ConvRules.MainForm.TConvRulesForm.UpdateMenuEnabled</para>
      /// <para>Reads: FActiveHdr, FGrid, FBook</para>
      /// <para>Pure</para>
      /// <seealso cref="ConvRules.MainForm.PathOfGridCell"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.FindLinkForFrom"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.RefreshPool"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.RefreshRulesList"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.SetStatus"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure DoUnassign(Sender: TObject);
      /// <summary>Mapping > Glyph expression...: sets, changes or clears the selected
      /// grid row's link G[I/N] expression through RunGlyphExprDialog, and adds, keeps or
      /// removes the block's G[count] link for that From (C10 E6-E8, ruling R4).</summary>
      /// <param name="Sender">The menu item; unused.</param>
      /// <remarks>Disabled while no rule is loaded (UpdateMenuEnabled, ruling B2). Every
      /// decision is ConvRules.Glyph's; an insert re-finds FActiveHdr by node (R3).</remarks>
      procedure DoGlyphExpr(Sender: TObject);
      /// <summary>Removes the active block's G[count] link from AFromPath when NO
      /// image link from that From is left for it (OrphanedCountLink, K = 0).</summary>
      /// <param name="AFromPath">The bare From path.</param>
      /// <returns>The removed link as '#link To &lt;- From G[count]', or ''.</returns>
      function DropOrphanCountLink(const AFromPath: string): string;
      /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: ConvRules.MainForm.TConvRulesForm.RefreshPool</para>
      /// <para>Reads: FActiveHdr</para>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.RefreshPool"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveAppliedNames"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveConditionals"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveLinks"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.AddDerivedUnitRules"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure PoolFilter(Sender: TObject);
      /// <summary><!-- drag-lint:auto sum -->Align the highlighted To leaf to the From
      /// side: select the From-grid row whose property has the SAME last-segment name
      /// (case-insensitive), so the two sides can be assigned by name. Reports when no
      /// From property carries that name.</summary>
      /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: ConvRules.MainForm.LeafNameOf, ConvRules.MainForm.PathOfGridCell, ConvRules.MainForm.TConvRulesForm.SetStatus, ConvRules.MainForm.TConvRulesForm.SetStatusAfterCancel, Format, SameText</para>
      /// <para>Reads: FActiveHdr, FPool, FGrid</para>
      /// <seealso cref="ConvRules.MainForm.LeafNameOf"/>
      /// <seealso cref="ConvRules.MainForm.PathOfGridCell"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.SetStatus"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.SetStatusAfterCancel"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveAppliedNames"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure DoFindInFrom(Sender: TObject);
      /// <summary><!-- drag-lint:auto sum -->Toggle a pool type-narrowing: first press
      /// restricts the pool to leaves whose TYPE matches the highlighted leaf (e.g. only
      /// Boolean targets); a second press clears it. Cleared automatically when a
      /// different rule is loaded.</summary>
      /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: ConvRules.MainForm.TConvRulesForm.RefreshPool, ConvRules.MainForm.TConvRulesForm.SetStatus, ConvRules.MainForm.TConvRulesForm.SetStatusAfterCancel, ConvRules.MainForm.TypeOfCell, Format</para>
      /// <para>Reads: FActiveHdr, FPoolTypeFilter, FMiOnlyType, FPool   Writes: FPoolTypeFilter</para>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.RefreshPool"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.SetStatus"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.SetStatusAfterCancel"/>
      /// <seealso cref="ConvRules.MainForm.TypeOfCell"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveAppliedNames"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure DoOnlyType(Sender: TObject);
      /// <summary>Opens the conditional #mapping editor for one named mapping, splices the
      /// result back into the book and makes sure the active block #applies it.</summary>
      /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
      /// <remarks>
      /// Needs an active block: the live validation is done against that block's
      /// To tree and To class, and a mapping only reaches a block through an #apply.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: ConvRules.MainForm.TConvRulesForm.LoadGridForBlock, ConvRules.MainForm.TConvRulesForm.RefreshRulesList, ConvRules.MainForm.TConvRulesForm.SetStatus, ConvRules.MainForm.TConvRulesForm.SetStatusAfterCancel, ConvRules.MainForm.TConvRulesForm.SyncRawFromModel, ConvRules.MappingForm.TMappingForm.EditMapping, ConvRules.Mappings.MappingNames, ConvRules.Model.TRuleBook.MappingNodesNamed, ConvRules.Model.TRuleBook.NodesInBlock, ConvRules.Model.TRuleBook.ReplaceMapping, Format, IfThen, InputQuery, SameText, Trim</para>
      /// <para>Complexity: 13 (cyclomatic, outer body), 71 lines (full implementation)</para>
      /// <para>Reads: FActiveHdr, FBook, FEngine, FToTree   Writes: FActiveHdr</para>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.LoadGridForBlock"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.RefreshRulesList"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.SetStatus"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.SetStatusAfterCancel"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.SyncRawFromModel"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure DoMappings(Sender: TObject);
      { The mapping names the ACTIVE block #applies; [] when no block is selected. }
      /// <summary><!-- drag-lint:auto sum -->The mapping names the ACTIVE block #applies;
      /// [] when no block is selected.</summary>
      /// <returns><!-- drag-lint:auto -->TArray&lt;string&gt; -- Observed: nil;
      /// AppliedMappingNames(FBook.NodesInBlock(FActiveHdr)).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: ConvRules.MainForm.TConvRulesForm.ActiveConditionals (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.RefreshPool (ConvRules.MainForm.pas)</para>
      /// <para>Calls: ConvRules.Mappings.AppliedMappingNames, ConvRules.Model.TRuleBook.NodesInBlock</para>
      /// <para>Reads: FActiveHdr, FBook</para>
      /// <seealso cref="ConvRules.Mappings.AppliedMappingNames"/>
      /// <seealso cref="ConvRules.Model.TRuleBook.NodesInBlock"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveConditionals"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveLinks"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.AddDerivedUnitRules"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function ActiveAppliedNames: TArray<string>;
      { The From paths those applied mappings decide conditionally, with a case count each.
      Recomputed per caller rather than cached: a mapping edit, a block switch and a raw
      tab edit would each have to invalidate a cache, and the node list is short. }
      /// <summary><!-- drag-lint:auto sum -->The From paths those applied mappings decide
      /// conditionally, with a case count each. Recomputed per caller rather than cached:
      /// a mapping edit, a block switch and a raw tab edit would each have to invalidate
      /// a cache, and the node list is short.</summary>
      /// <returns><!-- drag-lint:auto -->TArray&lt;TConditionalFrom&gt; -- Observed: nil;
      /// ConditionalFromPaths(FBook.Nodes.ToArray, ActiveAppliedNames).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: ConvRules.MainForm.TConvRulesForm.DoAssign (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.DoAutoMatch (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.RefreshGrid (ConvRules.MainForm.pas)</para>
      /// <para>Calls: ConvRules.MainForm.TConvRulesForm.ActiveAppliedNames, ConvRules.Mappings.ConditionalFromPaths</para>
      /// <para>Reads: FActiveHdr, FBook</para>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveAppliedNames"/>
      /// <seealso cref="ConvRules.Mappings.ConditionalFromPaths"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveLinks"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.AddDerivedUnitRules"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.AddHarvest"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function ActiveConditionals: TArray<TConditionalFrom>;
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: ConvRules.MainForm.TConvRulesForm.DepthChanged (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.DoAcceptScopeRenames (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.DoAddUnuse (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.DoAddUse (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.DoAssign (ConvRules.MainForm.pas) (+9 more)</para>
      /// <para>Calls: ConvRules.Model.TRuleBook.SaveToString</para>
      /// <para>Reads: FRaw, FBook</para>
      /// <seealso cref="ConvRules.Model.TRuleBook.SaveToString"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveAppliedNames"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveConditionals"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveLinks"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.AddDerivedUnitRules"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure SyncRawFromModel;
      /// <summary>Fill the Unit Rules tab's candidate rows from the `uses` clauses of
      /// APasTexts, each marked with the clause it was written in.</summary>
      /// <param name="APasTexts">One entry per .pas file. Scanned PER TEXT and merged:
      /// the interface/implementation latch is per-unit, so scanning a concatenation
      /// would mislabel every clause after the first file's `implementation`.</param>
      /// <remarks>
      /// Writes FUsedUnitRefs and FUnitCandidates from ONE scan so the two
      /// cannot disagree, and calls RefreshUnitList. Purely additive -- it never
      /// touches FBook, so both callers stay read-only with respect to the rule book.
      /// First occurrence wins across texts, as it does within one.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: ConvRules.MainForm.TConvRulesForm.HarvestUnitFile (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.LoadFormFiles (ConvRules.MainForm.pas)</para>
      /// <para>Calls: ConvRules.MainForm.TConvRulesForm.RefreshUnitList, ConvRules.Usage.MergeUsage, ConvRules.Usage.ScanUsesClauses, ConvRules.Usage.ScanUsesClausesSectioned, SameText</para>
      /// <para>Reads: FUsedUnitRefs   Writes: FUsedUnitRefs, FUnitCandidates</para>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.RefreshUnitList"/>
      /// <seealso cref="ConvRules.Usage.MergeUsage"/>
      /// <seealso cref="ConvRules.Usage.ScanUsesClauses"/>
      /// <seealso cref="ConvRules.Usage.ScanUsesClausesSectioned"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveAppliedNames"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure HarvestUsedUnits(const APasTexts: TArray<string>);
      /// <summary>Fill the class list for the picked unit: the .dfm component
      /// classes already in FFormTypeRows, UNIONED with the classes the unit
      /// declares.</summary>
      /// <param name="AUnitText">The unit's .pas text -- feeds ScanClassesDeclared,
      /// the fallback used only when the engine cannot list the unit's
      /// classes.</param>
      /// <param name="APasPath">Full path to the .pas, passed to
      /// TEngineAdapter.OutlineClasses for the declared-class half.</param>
      /// <returns>'' when there is nothing to say; otherwise a status-line
      /// suffix -- either noting a one-time scratch index build, or that the
      /// engine could not answer and a text-scan fallback (blind to
      /// conditionals and comments) was used instead.</returns>
      /// <remarks>
      /// MERGES into FFormTypeRows, never overwrites it. Before
      /// 2026-09-20 this rebuilt FFormTypeRows from the text scan alone, so
      /// picking a unit replaced its form's already-harvested component
      /// classes with the two or three classes the .pas happens to
      /// declare.
      /// <!-- drag-lint:auto -->The status-line branching (indexed-now / already-answered / failed)
      /// is ConvRules.FormTypes.DescribeOutlineOutcome, a PURE function with its own tests -- moved
      /// there because this unit is outside the tests project's compile closure and the branching
      /// would otherwise have zero coverage.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: ConvRules.MainForm.TConvRulesForm.HarvestUnitFile (ConvRules.MainForm.pas)</para>
      /// <para>Calls: ChangeFileExt, ConvRules.Engine.TEngineAdapter.OutlineClasses, ConvRules.FormTypes.DescribeOutlineOutcome, ConvRules.FormTypes.MergeClassRows, ConvRules.FormTypes.ScanDfmTypes, ConvRules.MainForm.HourGlass, ConvRules.MainForm.TConvRulesForm.ApplySkipMarks, ConvRules.MainForm.TConvRulesForm.RefreshFormTypes, ConvRules.MainForm.TConvRulesForm.SetStatus, ConvRules.Usage.ScanClassesDeclared, ExtractFileName, Format, SameText</para>
      /// <para>Reads: FHarvestedUnitPath, FEngine, FFormTypeRows   Writes: FFormTypeRows, FHarvestedUnitPath</para>
      /// <para>Catches: Exception (swallowed)</para>
      /// <para>UI thread only -- touches Application</para>
      /// <para>Touches: file system</para>
      /// <seealso cref="ConvRules.Engine.TEngineAdapter.OutlineClasses"/>
      /// <seealso cref="ConvRules.FormTypes.DescribeOutlineOutcome"/>
      /// <seealso cref="ConvRules.FormTypes.MergeClassRows"/>
      /// <seealso cref="ConvRules.FormTypes.ScanDfmTypes"/>
      /// <seealso cref="ConvRules.MainForm.HourGlass"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function HarvestUnitClasses(const AUnitText, APasPath: string): string;
      /// <summary>Reads the skip file for FRulesFolder into FSkipList.</summary>
      /// <remarks>
      /// Silent when there is no file yet -- a rules folder that has never had a
      /// class marked is the normal first state, not an error. A read failure
      /// (permissions, a corrupt file) is reported via SetError but does not
      /// raise: the session continues with FSkipList reset to empty, same as a
      /// missing file, rather than leaving a half-read value in place.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: ConvRules.MainForm.TConvRulesForm.RescanRulesFolder (ConvRules.MainForm.pas)</para>
      /// <para>Calls: ConvRules.MainForm.TConvRulesForm.SetError, ConvRules.SkipList.MergePendingMarks, ConvRules.SkipList.ParseSkipList, ConvRules.SkipList.SkipFilePath, Default, ExtractFileName, Format</para>
      /// <para>Reads: FSkipList, FRulesFolder   Writes: FSkipList, FLastSkipLoadFailed</para>
      /// <para>Catches: Exception (swallowed)</para>
      /// <para>Touches: file system</para>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.SetError"/>
      /// <seealso cref="ConvRules.SkipList.MergePendingMarks"/>
      /// <seealso cref="ConvRules.SkipList.ParseSkipList"/>
      /// <seealso cref="ConvRules.SkipList.SkipFilePath"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveAppliedNames"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure LoadSkipList;
      /// <summary>Stamps FSkipList's marks onto FFormTypeRows.Skipped.</summary>
      /// <remarks>
      /// The file is the source of truth: a class not currently in FSkipList
      /// comes back UNMARKED even if a row was marked before this call, so a
      /// hand-edited file (or a class removed from the skip list some other way)
      /// takes effect on the next harvest. See
      /// ConvRules.FormTypes.StampSkipMarks for the pure stamping logic.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: ConvRules.MainForm.TConvRulesForm.HarvestFormTypes (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.HarvestUnitClasses (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.LoadText (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.RescanRulesFolder (ConvRules.MainForm.pas)</para>
      /// <para>Calls: ConvRules.FormTypes.StampSkipMarks</para>
      /// <para>Reads: FFormTypeRows, FSkipList   Writes: FFormTypeRows</para>
      /// <seealso cref="ConvRules.FormTypes.StampSkipMarks"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveAppliedNames"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveConditionals"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveLinks"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.AddDerivedUnitRules"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure ApplySkipMarks;
      /// <summary>Persists FFormTypeRows' Skipped marks to the skip file so they
      /// survive a restart.</summary>
      /// <remarks>
      /// Writes EVERY row -- marked AND unmarked -- via
      /// ConvRules.FormTypes.SkipListFromRows, which is what makes UN-marking a
      /// class persist rather than merely omitting a "skip" line that was never
      /// there. A class absent from the current FFormTypeRows (not on the
      /// current unit/form) is left untouched in the file. No rules folder yet
      /// means no file: the marks stay in memory and are flushed once
      /// LoadSkipList/RescanRulesFolder have made FRulesFolder known -- the same
      /// timing trap the --form startup comment on LoadFile documents.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: ConvRules.MainForm.TConvRulesForm.ApplyNamedFilterClick (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.FormTypeCheckClick (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.RescanRulesFolder (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.ToggleFormTypeSkip (ConvRules.MainForm.pas)</para>
      /// <para>Calls: ConvRules.FormTypes.SkipListFromRows, ConvRules.MainForm.TConvRulesForm.SetError, ConvRules.SkipList.EmitSkipList, ConvRules.SkipList.SkipFilePath, DeleteFile, ExtractFileName, Format, MoveFileEx, PChar</para>
      /// <para>Reads: FSkipList, FFormTypeRows, FRulesFolder   Writes: FSkipList, FSkipMarksDirty</para>
      /// <para>Catches: Exception (swallowed)</para>
      /// <para>Touches: file system</para>
      /// <seealso cref="ConvRules.FormTypes.SkipListFromRows"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.SetError"/>
      /// <seealso cref="ConvRules.SkipList.EmitSkipList"/>
      /// <seealso cref="ConvRules.SkipList.SkipFilePath"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveAppliedNames"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure SaveSkipList;
      /// <summary>"Mark matching" button: bulk-marks every class the named
      /// filter's patterns (and, optionally, the standard-controls flag)
      /// accept as "do not convert", and saves.</summary>
      /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
      /// <remarks>
      /// This is bulk AUTHORING, not a live view: unlike the retired
      /// FilterChanged, it acts once on Apply and persists the result, rather
      /// than recomputing on every keystroke. The standard-controls box is
      /// honoured here and ONLY here, because resolving a declaring unit costs
      /// an index lookup per type (measured 1.7 s each) and must never run on a
      /// plain refresh. When FFilterName.Text is non-blank, the pattern set is
      /// also remembered by name in FSkipList.Filters so a future session could
      /// re-apply it (re-application itself is not wired to anything yet --
      /// only the record is kept).
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: ConvRules.FormTypes.ApplyNamedFilterToRows, ConvRules.MainForm.HourGlass, ConvRules.MainForm.TConvRulesForm.DeclaringUnitCached, ConvRules.MainForm.TConvRulesForm.RefreshFormTypes, ConvRules.MainForm.TConvRulesForm.SaveSkipList, ConvRules.MainForm.TConvRulesForm.SetError, ConvRules.MainForm.TConvRulesForm.SetStatus, ConvRules.SkipList.SetNamedFilter, Default, Format, Trim, UpperCase</para>
      /// <para>Complexity: 10 (cyclomatic, outer body), 54 lines (full implementation)</para>
      /// <para>Reads: FFilterMemo, FChkStdCtrls, FFormTypeRows, FDeclUnits, FFilterError, FFilterName, FSkipList   Writes: FFormTypeRows, FSkipList</para>
      /// <para>UI thread only -- touches Application</para>
      /// <seealso cref="ConvRules.FormTypes.ApplyNamedFilterToRows"/>
      /// <seealso cref="ConvRules.MainForm.HourGlass"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.DeclaringUnitCached"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.RefreshFormTypes"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.SaveSkipList"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure ApplyNamedFilterClick(Sender: TObject);
      /// <summary>Fill the Unit Rules tab and the left class list from the TEXT of
      /// AUnitName's .pas -- the file, never the index, so a browsed or orphan unit
      /// (VARINSP) answers. This is the "unit selected" half of Fill From-classes:
      /// every path that PICKS a unit (Browse..., the From Unit drop-down, the button)
      /// goes through here, so picking is what fills the tab.</summary>
      /// <param name="AUnitName">A bare project unit name (resolved through the
      /// engine) or a full path to a .pas/.dfm (its .pas sibling is read).</param>
      /// <returns>'' on success; otherwise a status-line suffix saying WHY the tab is
      /// empty (' Unit list unavailable: ...'). Never raises: the list is a
      /// convenience and must not stop the caller.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: ConvRules.MainForm.TConvRulesForm.CbUnitSelected (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.DoBrowseFromUnit (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.DoLoadUnit (ConvRules.MainForm.pas)</para>
      /// <para>Calls: ChangeFileExt, ConvRules.Engine.TEngineAdapter.ResolveUnitFile, ConvRules.MainForm.TConvRulesForm.HarvestUnitClasses, ConvRules.MainForm.TConvRulesForm.HarvestUsedUnits, ExtractFileExt, ExtractFileName, Format, SameText</para>
      /// <para>Reads: FEngine</para>
      /// <para>Catches: Exception (swallowed)</para>
      /// <para>Touches: file system</para>
      /// <seealso cref="ConvRules.Engine.TEngineAdapter.ResolveUnitFile"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.HarvestUnitClasses"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.HarvestUsedUnits"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveAppliedNames"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveConditionals"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function HarvestUnitFile(const AUnitName: string): string;
      /// <summary>From Unit drop-down pick: harvest the chosen unit into the Unit Rules
      /// tab at once, without waiting for Fill From-classes.</summary>
      /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: ConvRules.MainForm.TConvRulesForm.DoPickFromUnit (ConvRules.MainForm.pas)</para>
      /// <para>Calls: ConvRules.MainForm.TConvRulesForm.HarvestUnitFile, ConvRules.MainForm.TConvRulesForm.SetStatus, ExtractFileName, Format, Trim</para>
      /// <para>Reads: FCbUnit, FUnitCandidates</para>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.HarvestUnitFile"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.SetStatus"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveAppliedNames"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveConditionals"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveLinks"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure CbUnitSelected(Sender: TObject);
      /// <summary>Rebuilds the Unit Rules list from current state: the rule book's unit
      /// directives first, then the harvested (used) rows that ConvRules.UnitMask.FilterHarvestRows
      /// lets through, then the Examine candidates that still have no rule and no LISTED
      /// harvested twin. Re-filters only -- it never reclassifies (that is ReclassifyHarvest),
      /// so a check box or mask change is cheap.</summary>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: ConvRules.MainForm.TConvRulesForm.AddDerivedUnitRules (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.ChooseTargetForNewRule (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.DoAcceptScopeRenames (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.DoAddUnuse (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.DoAddUse (ConvRules.MainForm.pas) (+11 more)</para>
      /// <para>Calls: ConvRules.MainForm.TConvRulesForm.CurrentMask, ConvRules.MainForm.TConvRulesForm.RefreshUnitList.InConflict, ConvRules.MainForm.TConvRulesForm.RefreshUnitList.SectionOf, ConvRules.MainForm.TConvRulesForm.UnitHasRule, ConvRules.Model.TRuleBook.UnitNodes, ConvRules.UnitMask.FilterHarvestRows, ConvRules.UnitMask.IndexOfRow, ConvRules.Units.NormalizeUnitSets, ConvRules.UnitStatus.StatusText, ConvRules.UsesHarvest.HarvestFlagText, Format, IfThen, Pointer, SameText</para>
      /// <para>Reads: FUnitList, FBook, FHarvestRows, FChkMissing, FChkUnqualified, FUnitCandidates, FLblHarvest</para>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.CurrentMask"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.RefreshUnitList.InConflict"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.RefreshUnitList.SectionOf"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.UnitHasRule"/>
      /// <seealso cref="ConvRules.Model.TRuleBook.UnitNodes"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure RefreshUnitList;
      /// <summary><!-- drag-lint:auto sum -->---- Unit Rules tab ----</summary>
      /// <param name="ANode"><!-- drag-lint:auto type -->TRuleNode</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: ConvRules.MainForm.TConvRulesForm.AddDerivedUnitRules (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.DoAcceptScopeRenames (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.DoAddUnuse (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.DoAddUse (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.SwapUnit (ConvRules.MainForm.pas)</para>
      /// <para>Calls: ConvRules.MainForm.TConvRulesForm.RefreshRulesList, ConvRules.Model.TRuleBook.Add, ConvRules.Model.TRuleBook.ConvertHeaders</para>
      /// <para>Reads: FBook, FActiveHdr   Writes: FActiveHdr</para>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.RefreshRulesList"/>
      /// <seealso cref="ConvRules.Model.TRuleBook.Add"/>
      /// <seealso cref="ConvRules.Model.TRuleBook.ConvertHeaders"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveAppliedNames"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveConditionals"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure InsertUnitNode(ANode: TRuleNode);
      /// <summary><!-- drag-lint:auto sum -->Uses Units menu: Swap. The selected row IS the Old
      /// unit when exactly one row is selected -- any kind but #use -- so only the
      /// replacement picker opens. With no such row the Old unit is asked for first. The
      /// list is rebuilt after every rule change, which drops the selection: asking for
      /// Old from a pre-filled picker that looked exactly like the replacement picker is
      /// how a replacement once became an Old unit (2026-09-29).</summary>
      /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: ConvRules.MainForm.TConvRulesForm.PickUnit, ConvRules.MainForm.TConvRulesForm.RowOldUnit, ConvRules.MainForm.TConvRulesForm.SwapUnit</para>
      /// <para>Reads: FUnitList</para>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.PickUnit"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.RowOldUnit"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.SwapUnit"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveAppliedNames"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveConditionals"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure DoAddSwap(Sender: TObject);
      /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: ConvRules.MainForm.TConvRulesForm.InsertUnitNode, ConvRules.MainForm.TConvRulesForm.PickUnit, ConvRules.MainForm.TConvRulesForm.RefreshUnitList, ConvRules.MainForm.TConvRulesForm.SetStatus, ConvRules.MainForm.TConvRulesForm.SyncRawFromModel</para>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.InsertUnitNode"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.PickUnit"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.RefreshUnitList"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.SetStatus"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.SyncRawFromModel"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure DoAddUse(Sender: TObject);
      /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: ConvRules.MainForm.TConvRulesForm.InsertUnitNode, ConvRules.MainForm.TConvRulesForm.PickUnit, ConvRules.MainForm.TConvRulesForm.RefreshUnitList, ConvRules.MainForm.TConvRulesForm.SelectedUnitRows, ConvRules.MainForm.TConvRulesForm.SetStatus, ConvRules.MainForm.TConvRulesForm.SyncRawFromModel, Format</para>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.InsertUnitNode"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.PickUnit"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.RefreshUnitList"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.SelectedUnitRows"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.SetStatus"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure DoAddUnuse(Sender: TObject);
      /// <summary>Replaces AOld with the units picked in the replacement picker, with
      /// no confirmation: #useswap AOld -> New1[, New2 ...].</summary>
      /// <param name="AOld">The unit being replaced; must not be ''.</param>
      /// <remarks>Merges into an existing #useswap for AOld (any case) rather than
      /// adding a second rule for the same unit; AOld itself is never accepted as a
      /// replacement (AddPickedUnit). Cancel changes nothing.</remarks>
      procedure SwapUnit(const AOld: string);
      /// <summary>The Old unit a unit-list row names.</summary>
      /// <param name="AItem">The row; may be nil.</param>
      /// <returns>The Old column (SubItems[0]) for every row kind -- harvested,
      /// candidate, #unuse and #useswap alike; '' for a #use row (it replaces nothing)
      /// and for nil.</returns>
      function RowOldUnit(AItem: TListItem): string;
      /// <summary>Opens the replacement (multi-pick) picker for the TO or FROM side.</summary>
      /// <param name="ACaption">Window caption.</param>
      /// <param name="AExclude">The unit being replaced; refused as a replacement.</param>
      /// <param name="ASide">Which platform's library the picker lists.</param>
      /// <param name="AUnits">Receives the picked units in pick order.</param>
      /// <returns>True when OK was pressed with at least one unit.</returns>
      function PickUnits(const ACaption, AExclude: string; ASide: TUnitPickSide; out AUnits: TArray<string>): Boolean;
      /// <summary>Right-click menu: remembers the row under the cursor and enables
      /// only the actions that row supports.</summary>
      /// <param name="Sender">The popup menu.</param>
      procedure UnitPopupPopup(Sender: TObject);
      /// <summary>"Swap &lt;Old&gt; with...": SwapUnit on the right-clicked row.</summary>
      /// <param name="Sender">The menu item.</param>
      procedure PopSwapClick(Sender: TObject);
      /// <summary>Appends one item to APopup ('-' makes a separator).</summary>
      /// <param name="APopup">The menu to extend; owns nothing -- the item is owned by the form.</param>
      /// <param name="ACaption">Item caption.</param>
      /// <param name="AOnClick">Click handler; nil for a separator.</param>
      /// <returns>The new item, so the caller can re-caption or disable it later.</returns>
      function AddPopupItem(APopup: TPopupMenu; const ACaption: string; AOnClick: TNotifyEvent): TMenuItem;
      /// <summary><!-- drag-lint:auto sum -->Acts on EVERY selected row: a rule row (Data
      /// &lt;&gt; nil) deletes its node; a harvested '(used)' row or an Examine
      /// '(candidate)' row (Data = nil, NOT a rule) is dismissed from its own session set
      /// only. More than one row asks first.</summary>
      /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: ConvRules.MainForm.TConvRulesForm.RefreshRulesList, ConvRules.MainForm.TConvRulesForm.SetStatus, ConvRules.MainForm.TConvRulesForm.SyncRawFromModel, ConvRules.MainForm.TConvRulesForm.UpdateMenuEnabled, ConvRules.UsesHarvest.WithoutUnit, Format, MatchText, MessageDlg, TRuleNode</para>
      /// <para>Complexity: 14 (cyclomatic, outer body), 80 lines (full implementation)</para>
      /// <para>Reads: FUnitList, FActiveHdr, FBook, FUnitCandidates, FHarvest   Writes: FActiveHdr, FUnitCandidates, FHarvest</para>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.RefreshRulesList"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.SetStatus"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.SyncRawFromModel"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.UpdateMenuEnabled"/>
      /// <seealso cref="ConvRules.UsesHarvest.WithoutUnit"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure DoDeleteUnit(Sender: TObject);
      /// <summary><!-- drag-lint:auto sum -->Setting a conversion already adds its unit
      /// rules (AddDerivedUnitRules); this button is for books written before that, and
      /// is idempotent -- a second press adds nothing.</summary>
      /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: ConvRules.MainForm.HourGlass, ConvRules.MainForm.TConvRulesForm.AddDerivedUnitRules, ConvRules.MainForm.TConvRulesForm.SetStatus, ConvRules.MainForm.TConvRulesForm.SyncRawFromModel, ConvRules.Model.TRuleBook.ConvertHeaders, Format</para>
      /// <para>Reads: FBook</para>
      /// <seealso cref="ConvRules.MainForm.HourGlass"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.AddDerivedUnitRules"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.SetStatus"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.SyncRawFromModel"/>
      /// <seealso cref="ConvRules.Model.TRuleBook.ConvertHeaders"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure DoDeriveUnits(Sender: TObject);
      /// <summary>Loads (once per session) the unit lists the picker needs for
      /// APlatform: the project DB's always, plus Win32 and/or Win64.</summary>
      /// <param name="APlatform">The picking side's platform.</param>
      procedure EnsurePickLists(APlatform: TConvPlatform);
      /// <summary>Opens the unit picker for one side of the conversion.</summary>
      /// <param name="ACaption">Window caption naming what the unit is for.</param>
      /// <param name="AInitial">Pre-filled name ('' for none).</param>
      /// <param name="ASide">psFrom lists the FROM platform's library, psTo the TO one.</param>
      /// <param name="AUnit">Receives the chosen name.</param>
      /// <returns>False when the user cancelled.</returns>
      function PickUnit(const ACaption, AInitial: string; ASide: TUnitPickSide; out AUnit: string): Boolean;
      procedure BuildHarvestStrip(AParent: TWinControl);
      /// <summary>Builds FResolver afresh for the destination in FEdDest and the TO
      /// platform (cpBoth classifies as Win64).</summary>
      /// <returns>True when FResolver is ready to classify. False when FEdDest is
      /// empty, the .dproj does not exist, it names no existing MainSource .dpr, or
      /// reading it raised; FResolver is then nil.</returns>
      /// <remarks>Cache contract (ruling R13): NOTHING about the destination is
      /// cached between calls. Every call frees FResolver and re-reads the .dproj
      /// and its .dpr, and the new resolver lists each folder at most once, for this
      /// classify only -- so a unit copied into the destination is found by the next
      /// harvest. Only the library unit list is cached, by EnsurePickLists (the
      /// engine query is the expensive part). Side effects: FDestNote is reset and
      /// then carries every note for the status line (destination unreadable,
      /// library list unavailable, macro entries skipped, TO = Both); FDestWarn is
      /// set when the note is a warning that must go out through SetError. Errors
      /// are reported through FDestNote/FDestWarn, never raised.
      /// ALoadLibrary = False (STARTUP: a deferred classify, ClassifyDeferred) skips
      /// EnsurePickLists: the resolver gets an empty library list and must not
      /// classify; the .dproj/.dpr checks and their notes run as always.</remarks>
      function  EnsureResolver(ALoadLibrary: Boolean): Boolean;
      /// <summary>Unit Rules tab OnShow: classifies a harvest whose classification
      /// was deferred while the tab was not on screen (FClassifyPending).</summary>
      /// <param name="Sender">The Unit Rules tab sheet (unused).</param>
      procedure UnitsTabShow(Sender: TObject);
      /// <summary>Classifies every harvested unit against the destination
      /// (EnsureResolver, so the destination is re-read) into FHarvestRows, then
      /// refreshes the list.</summary>
      /// <remarks>Only user actions call this: a harvest (AddHarvest), a destination
      /// commit (DestChanged), a platform change and dismissing harvested rows
      /// (DoDeleteUnit). A check box or mask change does
      /// NOT reclassify -- it only re-filters (RefreshUnitList). With no usable
      /// destination every row is UnknownStatus. A classification that raises part
      /// way leaves the remaining rows UnknownStatus, appends the error to FDestNote
      /// and sets FDestWarn; errors are reported, never raised -- the caller puts
      /// FDestNote on the status line. STARTUP: when ClassifyDeferred says so (no
      /// rows, or the Unit Rules tab not showing) the library unit list is NOT read,
      /// every row stays UnknownStatus, FClassifyPending is set for rows and
      /// FDestNote says so; UnitsTabShow classifies them.</remarks>
      procedure ReclassifyHarvest;
      /// <summary>Merges AAdded into the harvest, reclassifies and reports.</summary>
      /// <param name="AAdded">Harvested units.</param>
      /// <param name="AErrors">Files that could not be read.</param>
      /// <param name="AWhat">Where they came from, for the status line.</param>
      /// <param name="AActivate">False = stay on the current tab (the Convert
      /// tab feeds its sources in the background).</param>
      procedure AddHarvest(const AAdded: TArray<THarvestedUnit>; const AErrors: TArray<string>; const AWhat: string; AActivate: Boolean = True);
      /// <summary>The rules folder as of now: FRulesFolder once known, else the
      /// open book's folder.</summary>
      /// <returns>The folder, or '' when neither is known.</returns>
      function RulesFolderNow: string;
      /// <summary>The Convert tab became visible: re-list its books and re-read which listed units are indexed.</summary>
      /// <param name="Sender">FTabConvert.</param>
      procedure ConvertTabShow(Sender: TObject);
      /// <summary>Conversion &gt; Convert...: shows the Convert tab.</summary>
      /// <param name="Sender">The menu item.</param>
      procedure DoShowConvertTab(Sender: TObject);
      /// <summary>The Work list tab became visible: its summary goes to the status line.</summary>
      /// <param name="Sender">FTabWorkList.</param>
      procedure WorkListTabShow(Sender: TObject);
      /// <summary>View &gt; Work list: shows the Work list tab.</summary>
      /// <param name="Sender">The menu item.</param>
      procedure DoShowWorkList(Sender: TObject);
      /// <summary>Conversion &gt; Reindex project (C17): an incremental `index --project`
      /// of ProjectFileForDb(GEditorProjectDb) behind the cancellable progress window.
      /// Refused (ReindexRefusal, red) while a Convert run is in progress or when the
      /// project file is missing; afterwards the resolve cache is cleared and the Convert
      /// tab re-reads which units are indexed. Status: ReindexOutcomeText.</summary>
      /// <param name="Sender">The menu item.</param>
      procedure DoReindexProject(Sender: TObject);
      /// <summary>C12 E1-E5: reads the IDE's request file, prepares it
      /// (PrepareConvertRequest: parse, validate against this editor's project DB /
      /// file, the index's existence, the rules folder -- request, --rules-folder, else
      /// RulesFolderNow -- and the .dfm scope) and hands it to the Convert tab.
      /// Queued from Create, so it runs once the window is up.</summary>
      /// <param name="APath">The --convert-request file.</param>
      /// <remarks>A refused request leaves the editor as a plain --form launch, on the
      /// Classes tab, with the reason in red. Never starts the run, never deletes the
      /// file.</remarks>
      procedure ApplyConvertRequest(const APath: string);
      procedure ConvListClick(Sender: TObject);
      /// <summary>Runs the --convert-request once PostPendingRequest posted it.</summary>
      /// <param name="Message">WM_APPLY_REQUEST; unused.</param>
      procedure WMApplyRequest(var Message: TMessage); message WM_APPLY_REQUEST;
      function ApplyConvertRequestText(const APath: string): Boolean;
      procedure AddSourceFiles(const APaths: TArray<string>);
      procedure AddSourceText(const AText: string);
      procedure DoAddSource(Sender: TObject);
      procedure DoPasteUnits(Sender: TObject);
      procedure UnitListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
      procedure DoClearHarvest(Sender: TObject);
      procedure DoBrowseDest(Sender: TObject);
      procedure DestChanged(Sender: TObject);
      procedure DestKeyPress(Sender: TObject; var Key: Char);
      procedure HarvestOptionClick(Sender: TObject);
      procedure HarvestRowResize(Sender: TObject);
      function  UnitHasRule(const AUnit: string): Boolean;
      function  SelectedUnitRows: TArray<TListItem>;
      function  CanonicalLibraryName(const AName: string): string;
      procedure DoAcceptScopeRenames(Sender: TObject);
      procedure UnitListSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
      procedure UnitListCustomDrawItem(Sender: TCustomListView; Item: TListItem; State: TCustomDrawState; var DefaultDraw: Boolean);
      /// <summary>The session masks as the mask controls set them.</summary>
      /// <returns>Default(TUnitMask) before the strip is built. Folder is '' unless the
      /// folder edit holds a rooted path: a relative one would expand against the
      /// process's current directory.</returns>
      function  CurrentMask: TUnitMask;
      procedure MaskChanged(Sender: TObject);
      procedure DoBrowseMaskFolder(Sender: TObject);
      /// <summary>Adds #unuse (From type's unit) and #use (To type's unit) for
      /// the #convert blocks at AHeads, skipping any the book already says.</summary>
      /// <param name="AHeads">Node indices of #convert headers.</param>
      /// <returns>The directives added, e.g. '#unuse Ovcef'; empty when none.</returns>
      /// <remarks>Inserting unit nodes shifts every #convert index; FActiveHdr is
      /// re-derived by InsertUnitNode, but any OTHER index the caller holds is
      /// stale afterwards and must be re-found by node.</remarks>
      function AddDerivedUnitRules(const AHeads: TArray<Integer>): TArray<string>;
      /// <summary>From Unit "Pick..." button: choose the unit to examine with the
      /// unit picker instead of the drop-down.</summary>
      /// <param name="Sender">The button.</param>
      procedure DoPickFromUnit(Sender: TObject);
      /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: ConvRules.MainForm.TConvRulesForm.RefreshUnitList, ConvRules.MainForm.TConvRulesForm.SetError, ConvRules.MainForm.TConvRulesForm.SetStatus, ConvRules.Units.NormalizeUnitSets, Format</para>
      /// <para>Reads: FBook</para>
      /// <para>Pure</para>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.RefreshUnitList"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.SetError"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.SetStatus"/>
      /// <seealso cref="ConvRules.Units.NormalizeUnitSets"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveAppliedNames"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure DoCheckUnits(Sender: TObject);
      /// <summary>TNotifyEvent shim so the class search box can re-run RefreshFormTypes.</summary>
      /// <param name="Sender">The class search TEdit (FRulesFilter); unused.</param>
      /// <remarks>
      /// Search only narrows FVisibleRows via RefreshFormTypes/VisibleRowIndexes; it
      /// never changes a check state, so the progress line stays truthful.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: ConvRules.MainForm.TConvRulesForm.RefreshFormTypes</para>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.RefreshFormTypes"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveAppliedNames"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveConditionals"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveLinks"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.AddDerivedUnitRules"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure ClassSearchChange(Sender: TObject);
      /// <param name="S"><!-- drag-lint:auto type -->const string</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: ConvRules.MainForm.TConvRulesForm.AddHarvest (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.ApplyNamedFilterClick (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.BuildUI (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.CbLoadClasses (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.CbLoadUnits (ConvRules.MainForm.pas) (+43 more)</para>
      /// <para>Calls: ConvRules.MainForm.TConvRulesForm.RefreshStatusColor</para>
      /// <para>Reads: FLblStatus, FStatusBar   Writes: FStatusIsError</para>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.RefreshStatusColor"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveAppliedNames"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveConditionals"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveLinks"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.AddDerivedUnitRules"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure SetStatus(const S: string);
      /// <summary><!-- drag-lint:auto sum -->Show a message in RED bold -- for blocked
      /// assignments and errors.</summary>
      /// <param name="S"><!-- drag-lint:auto type -->const string</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: ConvRules.MainForm.TConvRulesForm.AddHarvest (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.ApplyNamedFilterClick (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.ApplyTheme (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.BuildUI (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.CbLoadUnits (ConvRules.MainForm.pas) (+21 more)</para>
      /// <para>Calls: ConvRules.MainForm.TConvRulesForm.RefreshStatusColor</para>
      /// <para>Reads: FLblStatus, FStatusBar   Writes: FStatusIsError</para>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.RefreshStatusColor"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveAppliedNames"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveConditionals"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveLinks"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.AddDerivedUnitRules"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure SetError(const S: string);
      /// <summary>SetStatus that does not erase a cancelled property-tree load's message:
      /// while FLastLoadCancelled is set and FCancelStatus is still on screen, S is
      /// appended to it; otherwise this is SetStatus(S).</summary>
      /// <param name="S">The command's own status text.</param>
      /// <remarks>Used by the commands that need a loaded rule (Auto-Match, Mappings,
      /// Assign, Find in From, Only this type) and by SurfaceChanged. After a cancel the
      /// grid is empty and FActiveHdr is -1, so their "Select or create a rule first."
      /// would otherwise replace the only line that says why. The on-screen check keeps
      /// a cancel from an earlier book from coming back once anything else wrote the
      /// status line, and appending to FCancelStatus (not to the current text) keeps
      /// repeated clicks from stacking.</remarks>
      procedure SetStatusAfterCancel(const S: string);
      /// <summary>Shows S on the status line (caption + hint, the hint keeps the whole
      /// text when the line clips it) and re-fits the line's height.</summary>
      /// <param name="S">The message; '' clears the line.</param>
      procedure ShowStatusText(const S: string);
      /// <summary>Sizes the status line to its text: full panel width, word-wrapped,
      /// StatusRows rows high (at most STATUS_MAX_ROWS). Every control of the top
      /// panel below the line, and the panel itself, move by the height change, so a
      /// long (red) message never covers the From Unit row.</summary>
      /// <remarks>Measures with the line's current font (SetError's bold included);
      /// call after the caption or the font changes, and on a top-panel resize.</remarks>
      procedure FitStatusLine;
      /// <summary>One group of the grid filter bar: controls that stay together when the bar goes to a further row.</summary>
      /// <param name="pBar">The flow panel of the bar.</param>
      /// <param name="pWidth">Width of the group at 96 dpi.</param>
      /// <returns>A panel owned by the form.</returns>
      function NewFilterGroup(pBar: TFlowPanel; pWidth: Integer): TPanel;
      /// <summary>FPanelTop.OnResize: a new width re-wraps the status line.</summary>
      /// <param name="Sender">The top panel.</param>
      procedure PanelTopResize(Sender: TObject);
      { Re-applies FLblStatus's font for the kind of message currently shown. }
      /// <summary><!-- drag-lint:auto sum -->Re-applies FLblStatus's font for the kind of
      /// message currently shown.</summary>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: ConvRules.MainForm.TConvRulesForm.ApplyTheme (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.SetError (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.SetStatus (ConvRules.MainForm.pas)</para>
      /// <para>Reads: FLblStatus, FStatusIsError</para>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveAppliedNames"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveConditionals"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveLinks"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.AddDerivedUnitRules"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.AddHarvest"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure RefreshStatusColor;
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: ConvRules.MainForm.TConvRulesForm.CbLoadClasses (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.PlatformChanged (ConvRules.MainForm.pas)</para>
      /// <para>Calls: ConvRules.Engine.TEngineAdapter.ListDescendantsOf/4, ConvRules.MainForm.TConvRulesForm.FromDbSet, ConvRules.MainForm.TConvRulesForm.ToDbSet</para>
      /// <para>Reads: FFromClasses, FToClasses, FEngine, FCbFrom, FCbTo   Writes: FFromClasses, FToClasses</para>
      /// <seealso cref="ConvRules.Engine.TEngineAdapter.ListDescendantsOf"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.FromDbSet"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ToDbSet"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveAppliedNames"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveConditionals"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function LoadAllClasses: Boolean;
      /// <summary><!-- drag-lint:auto sum -->Falls back to a tiny built-in set if either
      /// query yields nothing so the New Conversion flow always works. Each side's DB set
      /// = its platform's library index + the shared project DB (additive, so
      /// project-declared component types still resolve).</summary>
      /// <returns><!-- drag-lint:auto -->TArray&lt;string&gt; -- Observed:
      /// LibDbsFor(FFromPlatform, GEditorLibDir) + [GEditorProjectDb].</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: ConvRules.MainForm.TConvRulesForm.EngineDbSet (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.LoadAllClasses (ConvRules.MainForm.pas)</para>
      /// <para>Calls: ConvRules.Platform.LibDbsFor</para>
      /// <para>Reads: FFromPlatform</para>
      /// <seealso cref="ConvRules.Platform.LibDbsFor"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveAppliedNames"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveConditionals"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveLinks"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.AddDerivedUnitRules"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function FromDbSet: TArray<string>;
      /// <returns><!-- drag-lint:auto -->TArray&lt;string&gt; -- Observed:
      /// LibDbsFor(FToPlatform, GEditorLibDir) + [GEditorProjectDb].</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: ConvRules.MainForm.TConvRulesForm.EngineDbSet (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.LoadAllClasses (ConvRules.MainForm.pas)</para>
      /// <para>Calls: ConvRules.Platform.LibDbsFor</para>
      /// <para>Reads: FToPlatform</para>
      /// <seealso cref="ConvRules.Platform.LibDbsFor"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveAppliedNames"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveConditionals"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveLinks"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.AddDerivedUnitRules"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function ToDbSet: TArray<string>;
      /// <summary><!-- drag-lint:auto sum -->The engine's default DB set
      /// (proptree/scaffold/validate/qname-resolve) must resolve BOTH sides' types +
      /// project units -- the deduped union of both sides.</summary>
      /// <returns><!-- drag-lint:auto type -->TArray&lt;string&gt;</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: ConvRules.MainForm.TConvRulesForm.BuildUI (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.Create (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.PlatformChanged (ConvRules.MainForm.pas)</para>
      /// <para>Calls: ConvRules.MainForm.TConvRulesForm.FromDbSet, ConvRules.MainForm.TConvRulesForm.ToDbSet, LowerCase</para>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.FromDbSet"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ToDbSet"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveAppliedNames"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveConditionals"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveLinks"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function EngineDbSet: TArray<string>;
      /// <summary><!-- drag-lint:auto sum -->A platform dropdown changed: recompute both
      /// sides' platforms from the combos, update the engine's default DB set, clear the
      /// class caches, and reload the pickers so they now list the newly-selected
      /// platforms' types.</summary>
      /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: ConvRules.Engine.TEngineAdapter.SetDbs, ConvRules.MainForm.TConvRulesForm.EngineDbSet, ConvRules.MainForm.TConvRulesForm.LoadAllClasses, ConvRules.MainForm.TConvRulesForm.ReclassifyHarvest, ConvRules.MainForm.TConvRulesForm.SetError, ConvRules.MainForm.TConvRulesForm.SetStatus, ConvRules.Platform.PlatformToStr, ConvRules.UsesHarvest.DestPlatformLabel, Format, TConvPlatform</para>
      /// <para>Reads: FCbFromPlat, FCbToPlat, FFromPlatform, FToPlatform, FLblDestPlat, FEngine, FCbFrom, FCbTo (+5 more)   Writes: FFromPlatform, FToPlatform, FFromClasses, FToClasses</para>
      /// <para>UI thread only -- touches Screen</para>
      /// <seealso cref="ConvRules.Engine.TEngineAdapter.SetDbs"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.EngineDbSet"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.LoadAllClasses"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ReclassifyHarvest"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.SetError"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure PlatformChanged(Sender: TObject);
      /// <summary><!-- drag-lint:auto sum -->Target surface changed (DFM published
      /// &lt;-&gt; PAS public+fields): remember the new --min-visibility and re-fetch the
      /// active rule's From/To trees at that surface.</summary>
      /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: ConvRules.MainForm.TConvRulesForm.LoadGridForBlock, ConvRules.MainForm.TConvRulesForm.SetStatusAfterCancel</para>
      /// <para>Reads: FCbSurface, FActiveHdr, FSurfaceMinVis   Writes: FSurfaceMinVis</para>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.LoadGridForBlock"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.SetStatusAfterCancel"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveAppliedNames"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveConditionals"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveLinks"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure SurfaceChanged(Sender: TObject);
      /// <summary>Commits the depth combo's value: writes the book's #depth (SetDepth, which also
      /// repairs a book with several #depth lines) and reloads the active block's trees once.
      /// A no-op only when TRuleBook.DepthPickWrites says the book already holds that value.</summary>
      /// <param name="Sender">The depth combo.</param>
      procedure DepthChanged(Sender: TObject);
      /// <summary>FCbDepth.OnChange: a step from the wheel or the arrow keys only (re)starts
      /// FDepthTimer; while the list is dropped down it does nothing (OnCloseUp commits).</summary>
      /// <param name="Sender">The depth combo.</param>
      procedure DepthComboChange(Sender: TObject);
      /// <summary>FCbDepth.OnCloseUp: commits a pending pick now (DepthChanged), defers it while
      /// DepthCommitBlocked, and drops it when the list was dismissed (Esc).</summary>
      /// <param name="Sender">The depth combo.</param>
      procedure DepthComboCloseUp(Sender: TObject);
      /// <summary>FDepthTimer.OnTimer: the steps have settled -- commit once (DepthChanged); while
      /// DepthCommitBlocked it stays armed and the step stays pending.</summary>
      /// <param name="Sender">The timer.</param>
      procedure DepthTimerFire(Sender: TObject);
      /// <summary>Runs a long call behind the progress window (RunWithProgressDialog): the
      /// engine adapter's LongCallRunner and the Convert tab's RunLongCall. Counts FTreeLoads
      /// (depth commits wait) and holds ATitle in FBusyTitle for WMSetCursor (N1).</summary>
      /// <param name="ATitle">The window's title; also names the busy work in a lost-click notice.</param>
      /// <param name="AWork">The engine call.</param>
      /// <returns>AWork's result, or ENGINE_OUTCOME_CANCELLED.</returns>
      /// <exception cref="Exception">Re-raised from the worker (RunWithProgressDialog).</exception>
      function RunLongCallTracked(const ATitle: string; const AWork: TStreamingWork): Integer;
      /// <summary>R2: runs the Convert tab's capability probe behind the wait window that ASKS
      /// whether to keep waiting (RunWithWaitQuestion); the Convert tab's RunProbeCall. Counts
      /// FTreeLoads and holds ATitle in FBusyTitle exactly as RunLongCallTracked does, so the
      /// N7/N11 InputGate refuses main-form commands while the question is open.</summary>
      /// <param name="ATitle">The window's title; also names the busy work in a lost-click notice.</param>
      /// <param name="AShowAfterMs">How long the call may run before the window appears.</param>
      /// <param name="AAskAfterMs">How long it may run before the window asks.</param>
      /// <param name="AQuestion">The question text, asked on the UI thread each time it is shown.</param>
      /// <param name="AWork">The engine call.</param>
      /// <param name="AGaveUp">True when the user chose not to wait.</param>
      /// <returns>AWork's result, or ENGINE_OUTCOME_CANCELLED.</returns>
      /// <exception cref="Exception">Re-raised from the worker (RunWithWaitQuestion).</exception>
      function RunProbeCallTracked(const ATitle: string; AShowAfterMs, AAskAfterMs: Cardinal; const AQuestion: TFunc<string>; const AWork: TStreamingWork; out AGaveUp: Boolean): Integer;
      /// <summary>N1: a left press on the Convert button while a long call holds the editor
      /// disabled never reaches the button (Windows drops it; this message, hit test HTERROR,
      /// is its only trace). ConvertClickLost decides; a lost click arms FLostClickTimer.</summary>
      /// <param name="Msg">The WM_SETCURSOR; always passed on (the beep / flash stay).</param>
      procedure WMSetCursor(var Msg: TWMSetCursor); message WM_SETCURSOR;
      /// <summary>FLostClickTimer.OnTimer: once LostNoticeDeferred says the operation that
      /// held the progress window has finished and written its own status, appends the
      /// LostCommandStatus notice to the status line, red. Stays armed while deferred --
      /// but not while merely another application is active (DRV-2b).</summary>
      /// <param name="Sender">The timer.</param>
      procedure LostClickTimerFire(Sender: TObject);
      /// <summary>Application.OnMessage (N7/N11): every VCL message pump -- the top-level
      /// loop, the progress window's modal loop, an hourglass section's ProcessMessages --
      /// passes each queued message here first. While EditorBusy, GateVerdict refuses a
      /// click or command for the main form (Handled, never dispatched, so no handler runs
      /// inside the pump and nothing is queued) and arms FLostClickTimer to report it.</summary>
      /// <param name="Msg">The queued message.</param>
      /// <param name="Handled">Set True to swallow it.</param>
      /// <remarks>Covers what ShowModal's disabled windows do not: a posted WM_COMMAND (no
      /// enabled check at all) and input that queued while the main thread was blocked.
      /// Sent messages never pass a queue and are not filtered.</remarks>
      procedure AppMessage(var Msg: TMsg; var Handled: Boolean);
      /// <summary>The queue filter inside a native common dialog's own loop (dlggap): the
      /// WH_GETMESSAGE hook passes every message removed from the queue here while NativeDialogUp.
      /// A command for the main form (NativeLoopVerdict gvRefuse) becomes WM_NULL and arms
      /// FLostClickTimer to report it once the dialog is gone; other main-form input (gvDrop)
      /// becomes WM_NULL silently.</summary>
      /// <param name="AMsg">The message the loop is about to dispatch; rewritten to WM_NULL when refused or dropped.</param>
      /// <remarks>AppMessage cannot do this: Application.OnMessage is called by VCL pumps only,
      /// never by a TOpenDialog / TSaveDialog / SelectDirectory loop, which therefore ran a posted
      /// Save, Convert or Delete under the dialog. Main thread only.</remarks>
      procedure NativeLoopMessage(var AMsg: TMsg);
      /// <summary>The caption of what a refused message would have clicked: a menu item
      /// (WM_COMMAND from a menu) or a TButton; '' when it is neither.</summary>
      /// <param name="AMsg">The refused message.</param>
      /// <returns>The raw caption, hotkey marker included (CommandName strips it).</returns>
      function GateTargetCaption(const AMsg: TMsg): string;
      /// <summary>The class name a press target is judged by (R6): the ClassName of the nearest VCL
      /// control at or above the window (GetClassName of a VCL control is the Delphi name), else the
      /// Win32 class name of the window itself.</summary>
      /// <param name="AWnd">The message's window; 0 = none.</param>
      /// <returns>The name for IsSelectionClass; '' when AWnd is 0.</returns>
      function GateTargetClass(AWnd: HWND): string;
      /// <summary>FCbDepth.WindowProc hook: tracks CBN_DROPDOWN .. CBN_CLOSEUP (FDepthDropped) and a
      /// CBN_SELENDCANCEL inside that window (FDepthCancelled), which VCL does not surface, so a
      /// dismissed list (Esc, focus loss while open) cancels the pending pick. A SELENDCANCEL with
      /// the list closed (every focus loss) is ignored; CBN_SETFOCUS clears a stale cancel.</summary>
      /// <param name="AMsg">The message; always passed on to the combo's own WindowProc.</param>
      /// <remarks>FDepthDropped is cleared after CBN_CLOSEUP in a finally, so an exception
      /// from the close-up's commit cannot leave it set.</remarks>
      procedure DepthComboWndProc(var AMsg: TMessage);
      /// <summary>True while committing a depth pick would run inside another operation:
      /// a tree load or proptree call, a main-menu loop (FMenuOpen) or a popup / system
      /// menu loop (InMenuLoop), or any modal window or dialog.</summary>
      /// <returns>True = defer the commit.</returns>
      function DepthCommitBlocked: Boolean;
      /// <summary>Commits a pending depth pick NOW (DepthChanged, one reload), so the
      /// unsaved-changes guard and Save see it. Called first by ConfirmDiscard, SaveBook,
      /// DoCurate and DoNewConversion -- before any dialog or a book replacement.</summary>
      /// <remarks>While a tree load runs it re-arms the timer instead (never nests a load).</remarks>
      procedure CommitPendingDepth;
      /// <summary>Shows the book's depth in FCbDepth (no events fire): used whenever a
      /// cancelled or dropped pick would leave the combo showing a value the book does not hold.</summary>
      procedure SyncDepthCombo;
      /// <summary>True while this thread is in a menu, popup-menu or system-menu loop.</summary>
      /// <returns>GetGUIThreadInfo's GUI_INMENUMODE / GUI_POPUPMENUMODE / GUI_SYSTEMMENUMODE.</returns>
      function InMenuLoop: Boolean;
      /// <summary>Shows the book's depth, its state note and the capability gate on the depth combo.</summary>
      procedure RefreshDepthControl;
      /// <summary>R2b: the start-up `info --json` probe behind the depth combo (book_depth) and --progress-interval (progress_lines).</summary>
      /// <remarks>An answer is cached for the session (FStartupProbed); a failed or timed-out probe is NOT cached, switches both features off for now, says so in the status line, and is asked again by a later RefreshDepthControl -- but not within STARTUP_REPROBE_MS of the failure and never while an engine wait is open (StartupProbeDue). Decision: ConvRules.CapabilityProbe.StartupProbeVerdict.</remarks>
      procedure ProbeStartupCapabilities;
      /// <summary>Sets the engine's --depth for the next proptree calls: the book's depth, or 0 (omit) on an engine without book_depth.</summary>
      procedure PrepareEngineForTrees;
      /// <summary><!-- drag-lint:auto sum -->Lazy-load the class list the first time a
      /// picker is dropped down (enumerating every indexed class is slow, so we defer it
      /// until actually needed).</summary>
      /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: ConvRules.MainForm.TConvRulesForm.LoadAllClasses, ConvRules.MainForm.TConvRulesForm.SetStatus, Format</para>
      /// <para>Reads: FFromClasses, FToClasses</para>
      /// <para>UI thread only -- touches Screen, Application</para>
      /// <para>Pure</para>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.LoadAllClasses"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.SetStatus"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveAppliedNames"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveConditionals"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveLinks"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure CbLoadClasses(Sender: TObject);
      /// <summary><!-- drag-lint:auto sum -->Lazy-load the project unit list the first
      /// time the From-Unit picker drops.</summary>
      /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: ConvRules.Engine.TEngineAdapter.ListProjectUnits, ConvRules.MainForm.TConvRulesForm.SetError, ConvRules.MainForm.TConvRulesForm.SetStatus, Format</para>
      /// <para>Reads: FUnitsLoaded, FEngine, FCbUnit   Writes: FUnitsLoaded</para>
      /// <para>UI thread only -- touches Screen, Application</para>
      /// <para>Touches: file system</para>
      /// <seealso cref="ConvRules.Engine.TEngineAdapter.ListProjectUnits"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.SetError"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.SetStatus"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveAppliedNames"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveConditionals"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure CbLoadUnits(Sender: TObject);
      /// <summary><!-- drag-lint:auto sum -->"Fill From-classes": read the chosen unit's
      /// .dfm components and add one FROM-ONLY conversion row per distinct component
      /// CLASS to the rules library (To unassigned). These are CLASSES, not properties,
      /// so they go in the rules list -- NOT the grid's property column. Selecting a
      /// From-only row shows that class's flattened property list; assigning a To class
      /// then auto-matches. A row with no To (and no links) is scratch: SaveComplete
      /// drops it, so nothing is written until the user picks a To. Existing From classes
      /// are skipped (no duplicates). Best-effort: a non-form unit (no .dfm) adds
      /// nothing. (A11, 2026-09-20 whole-branch review: moved here from above
      /// HarvestUnitFile, the routine it actually described -- this is DoLoadUnit's own
      /// behaviour.)</summary>
      /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: ConvRules.Engine.TEngineAdapter.ListControlTypesInUnit, ConvRules.MainForm.TConvRulesForm.HarvestUnitFile, ConvRules.MainForm.TConvRulesForm.RefreshRulesList, ConvRules.MainForm.TConvRulesForm.SetError, ConvRules.MainForm.TConvRulesForm.SetStatus, ConvRules.MainForm.TConvRulesForm.SyncRawFromModel, ConvRules.Model.TRuleBook.Add, ConvRules.Model.TRuleBook.ConvertHeaders, Format, Integer, Trim</para>
      /// <para>Complexity: 11 (cyclomatic, outer body), 95 lines (full implementation)</para>
      /// <para>Reads: FCbUnit, FEngine, FBook, FRules, FUnitCandidates</para>
      /// <para>UI thread only -- touches Screen, Application</para>
      /// <para>Pure</para>
      /// <seealso cref="ConvRules.Engine.TEngineAdapter.ListControlTypesInUnit"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.HarvestUnitFile"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.RefreshRulesList"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.SetError"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.SetStatus"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure DoLoadUnit(Sender: TObject);
      /// <summary><!-- drag-lint:auto sum -->Create or update the #link mapping ToPath
      /// &lt;- FromPath in the active block, choosing a default cast from the leaf types
      /// (identity when same type). Shared by the manual Assign and the Auto-Match pass.
      /// Does NOT touch the grid/UI -- callers refresh. Assumes CanCast(AFromType,
      /// AToType) was already checked.</summary>
      /// <param name="AFromPath"><!-- drag-lint:auto type -->const string</param>
      /// <param name="AToPath"><!-- drag-lint:auto type -->const string</param>
      /// <param name="AFromType"><!-- drag-lint:auto type -->const string</param>
      /// <param name="AToType"><!-- drag-lint:auto type -->const string</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: ConvRules.MainForm.TConvRulesForm.DoAssign (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.DoAutoMatch (ConvRules.MainForm.pas)</para>
      /// <para>Calls: ConvRules.Casts.CastFnName, ConvRules.Casts.SameFamily, ConvRules.Casts.ValidCasts, ConvRules.MainForm.TConvRulesForm.ClassCastName, ConvRules.MainForm.TConvRulesForm.FindLinkForFrom, SameText</para>
      /// <para>Reads: FActiveHdr, FBook</para>
      /// <para>Pure</para>
      /// <seealso cref="ConvRules.Casts.CastFnName"/>
      /// <seealso cref="ConvRules.Casts.SameFamily"/>
      /// <seealso cref="ConvRules.Casts.ValidCasts"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ClassCastName"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.FindLinkForFrom"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure AssignLink(const AFromPath, AToPath, AFromType, AToType: string);
      /// <returns><!-- drag-lint:auto -->TArray&lt;TRuleNode&gt; -- Observed: nil;
      /// FBook.LinksForBlock(FActiveHdr).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: ConvRules.MainForm.TConvRulesForm.DoAutoMatch (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.FindLinkForFrom (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.RefreshPool (ConvRules.MainForm.pas)</para>
      /// <para>Calls: ConvRules.Model.TRuleBook.LinksForBlock</para>
      /// <para>Reads: FActiveHdr, FBook</para>
      /// <seealso cref="ConvRules.Model.TRuleBook.LinksForBlock"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveAppliedNames"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveConditionals"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.AddDerivedUnitRules"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.AddHarvest"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function ActiveLinks: TArray<TRuleNode>;
      /// <param name="AFromPath"><!-- drag-lint:auto type -->const string</param>
      /// <returns><!-- drag-lint:auto -->TRuleNode -- Observed: nil; N.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: ConvRules.MainForm.TConvRulesForm.AssignLink (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.DoAssign (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.DoAutoMatch (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.DoUnassign (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.GridDrawCell (ConvRules.MainForm.pas) (+2 more)</para>
      /// <para>Calls: ConvRules.MainForm.TConvRulesForm.ActiveLinks, SameText</para>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveLinks"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveAppliedNames"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveConditionals"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.AddDerivedUnitRules"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.AddHarvest"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function FindLinkForFrom(const AFromPath: string): TRuleNode;
      /// <summary><!-- drag-lint:auto sum -->Resolve a leaf's declared type from a
      /// proptree ('' if not found).</summary>
      /// <param name="ATree"><!-- drag-lint:auto type -->const TProptree</param>
      /// <param name="APath"><!-- drag-lint:auto type -->const string</param>
      /// <returns><!-- drag-lint:auto -->string -- Observed: ''; L.TypeName.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: ConvRules.MainForm.TConvRulesForm.DoAssign (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.RefreshConvOptions (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.RefreshGrid.ToCellFor (ConvRules.MainForm.pas) ?</para>
      /// <para>Calls: SameText</para>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveAppliedNames"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveConditionals"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveLinks"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.AddDerivedUnitRules"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.AddHarvest"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function LeafType(const ATree: TProptree; const APath: string): string;
      /// <summary><!-- drag-lint:auto sum -->Whether a leaf is a writable assignment
      /// target. Defaults True when the leaf is not found or the engine is proptree/1
      /// (IsWritable defaults True) -- never block on missing data.</summary>
      /// <param name="ATree"><!-- drag-lint:auto type -->const TProptree</param>
      /// <param name="APath"><!-- drag-lint:auto type -->const string</param>
      /// <returns><!-- drag-lint:auto -->Boolean -- Observed: True; L.IsWritable.</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: ConvRules.MainForm.TConvRulesForm.DoAssign (ConvRules.MainForm.pas)</para>
      /// <para>Calls: SameText</para>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveAppliedNames"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveConditionals"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveLinks"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.AddDerivedUnitRules"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.AddHarvest"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function LeafWritable(const ATree: TProptree; const APath: string): Boolean;
      /// <summary><!-- drag-lint:auto sum -->The library class-cast name bridging
      /// AFromType -&gt; AToType, or '' if none.</summary>
      /// <param name="AFromType"><!-- drag-lint:auto type -->const string</param>
      /// <param name="AToType"><!-- drag-lint:auto type -->const string</param>
      /// <returns><!-- drag-lint:auto -->string -- Observed: ClassCastFor(FCastDefs,
      /// AFromType, AToType).</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: ConvRules.MainForm.TConvRulesForm.AssignLink (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.CanCast (ConvRules.MainForm.pas)</para>
      /// <para>Calls: DRagLint.Convert.CastLib.ClassCastFor</para>
      /// <para>Reads: FCastDefs</para>
      /// <seealso cref="DRagLint.Convert.CastLib.ClassCastFor"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveAppliedNames"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveConditionals"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveLinks"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.AddDerivedUnitRules"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function ClassCastName(const AFromType, AToType: string): string;
      /// <summary><!-- drag-lint:auto sum -->Castable when the scalar classifier allows
      /// it OR a library class cast bridges it.</summary>
      /// <param name="AFromType"><!-- drag-lint:auto type -->const string</param>
      /// <param name="AToType"><!-- drag-lint:auto type -->const string</param>
      /// <returns><!-- drag-lint:auto -->Boolean -- Observed: IsCastable(AFromType,
      /// AToType) or (ClassCastName(AFromType, AToType) &lt;&gt; '').</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: ConvRules.MainForm.TConvRulesForm.DoAssign (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.DoAutoMatch (ConvRules.MainForm.pas)</para>
      /// <para>Calls: ConvRules.Casts.IsCastable, ConvRules.MainForm.TConvRulesForm.ClassCastName</para>
      /// <para>Pure</para>
      /// <seealso cref="ConvRules.Casts.IsCastable"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ClassCastName"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveAppliedNames"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveConditionals"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveLinks"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      function CanCast(const AFromType, AToType: string): Boolean;
    protected
      /// <summary>Registers the OLE drop target on every new window handle.</summary>
      /// <remarks>A VCL style switch recreates the handle, so this runs more than once;
      /// the target object is created on the first call and reused.</remarks>
      procedure CreateWnd; override;
      /// <summary>Revokes the drop target before the window handle goes.</summary>
      /// <remarks>Overrides DestroyWindowHandle, not DestroyWnd: TWinControl.Destroy
      /// calls DestroyWindowHandle directly, so a DestroyWnd override would miss the
      /// form's final teardown and leave the target registered on a dying window.</remarks>
      procedure DestroyWindowHandle; override;
      /// <summary>Answers the registered message MAIN_MENU_QUERY_MSG with the main
      /// menu's HMENU (0 when there is no menu); every other message goes to the
      /// inherited WndProc.</summary>
      /// <param name="Message">The window message.</param>
      /// <remarks>An automation hook for the driven GUI checks. While a VCL style is
      /// active, TFormStyleHook detaches the native menu (SetMenu(Handle, 0)) and
      /// paints its own bar, so GetMenu on this window returns 0 and a driver has no
      /// other way to reach the menu's item IDs. The HMENU itself stays valid: the
      /// styled bar drops down its sub-menus with TrackPopupMenu, and a WM_COMMAND
      /// with an item ID dispatches through Menu.DispatchCommand either way.</remarks>
      procedure WndProc(var Message: TMessage); override;
    public
      { Application.CreateForm calls this standard Create(AOwner); we route it to
      CreateNew (no .dfm) and build the UI in code. Being created via CreateForm
      makes this the Application.MainForm, which is what keeps Application.Run's
      message loop alive -- a manually-shown CreateNew form does not, and Run
      returns immediately. Engine/db config is read from the globals below. }
      /// <summary><!-- drag-lint:auto sum -->Application.CreateForm calls this standard
      /// Create(AOwner); we route it to CreateNew (no .dfm) and build the UI in code.
      /// Being created via CreateForm makes this the Application.MainForm, which is what
      /// keeps Application.Run's message loop alive -- a manually-shown CreateNew form
      /// does not, and Run returns immediately. Engine/db config is read from the globals
      /// below.</summary>
      /// <param name="AOwner"><!-- drag-lint:auto type -->TComponent</param>
      /// <exception cref="Exception"><!-- drag-lint:auto exc -->via ConvRules.EngineWait.RunWithProgressDialog</exception>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: ConvRules.Engine.TEngineAdapter.CapabilityNames, ConvRules.Engine.TEngineAdapter.Create, ConvRules.EngineWait.RunWithProgressDialog, ConvRules.MainForm.ReadLastFormDir, ConvRules.MainForm.TConvRulesForm.ApplyTheme, ConvRules.MainForm.TConvRulesForm.BuildUI, ConvRules.MainForm.TConvRulesForm.EngineDbSet, ConvRules.MainForm.TConvRulesForm.ExpandUnitSiblings, ConvRules.MainForm.TConvRulesForm.LoadFormFiles, ConvRules.MainForm.TConvRulesForm.RefreshDepthControl (+11 more)</para>
      /// <para>constructor</para>
      /// <para>Reads: FBook, FEngine, FEdDest   Writes: FBook, FSnapshot, FFromPlatform, FToPlatform, FEngine, FTreeLoads, FBookDepthOk, FActiveHdr (+4 more)</para>
      /// <para>UI thread only -- touches Application</para>
      /// <para>Touches: file system</para>
      /// <para>Directives: override</para>
      /// <seealso cref="ConvRules.Engine.TEngineAdapter.CapabilityNames"/>
      /// <seealso cref="ConvRules.Engine.TEngineAdapter.Create"/>
      /// <seealso cref="ConvRules.EngineWait.RunWithProgressDialog"/>
      /// <seealso cref="ConvRules.MainForm.ReadLastFormDir"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ApplyTheme"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      constructor Create(AOwner: TComponent); override;
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: TMethod</para>
      /// <para>Reads: FEngine, FBook, FVisualSet, FComponentSet, FPersistentSet, FDeclUnits, FResolver</para>
      /// <para>UI thread only -- touches Application</para>
      /// <para>Directives: override</para>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveAppliedNames"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveConditionals"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveLinks"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.AddDerivedUnitRules"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.AddHarvest"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      destructor Destroy; override;
      /// <param name="APath"><!-- drag-lint:auto type -->const string</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: ConvRules.MainForm.TConvRulesForm.DoCurate (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.DoLoad (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.OpenOwningRuleEntry (ConvRules.MainForm.pas), declaration (ConvRulesEditor.dpr) ?</para>
      /// <para>Calls: ConvRules.MainForm.TConvRulesForm.LoadText, ConvRules.MainForm.TConvRulesForm.SetStatus</para>
      /// <para>Touches: file system</para>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.LoadText"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.SetStatus"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveAppliedNames"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveConditionals"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveLinks"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure LoadFile(const APath: string);
      /// <summary>Posts the --convert-request to the message queue, once.</summary>
      /// <remarks>Called by the .dpr AFTER its command-line LoadFile and before
      /// Application.Run: LoadFile may pump messages (EngineWait), and a request queued
      /// from Create would then run before the file finished loading. A no-op without
      /// --convert-request and on the second call.</remarks>
      procedure PostPendingRequest;
      /// <summary>Makes AText the open book: parses it, resets grid / pool /
      /// lists / Raw DSL exactly as a file load does, and takes the unsaved-
      /// changes snapshot.</summary>
      /// <param name="AText">Rules text; '' is an empty (New) book.</param>
      /// <param name="APath">The file it came from; '' for a New book.</param>
      procedure LoadText(const AText, APath: string);

      /// <summary>Switches the application to the light or dark VCL style and
      /// repaints the owner-drawn grid in that mode.</summary>
      /// <param name="AMode">The mode to apply.</param>
      /// <param name="AInteractive">True when the user asked for this from the menu.
      /// Only then is a fallback reported; start-up stays silent, because a modal or
      /// an error banner before the window is even up helps nobody.</param>
      /// <remarks>
      /// Falls back to the built-in system style when the requested style is
      /// not linked into the executable (TStyleManager.TrySetStyle returns False) --
      /// the window then stays usable rather than half-themed. Records AMode either
      /// way, so GridDrawCell keeps tinting the Examine marking for the mode the user
      /// asked for. Does not persist anything; see SetThemePref.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: ConvRules.MainForm.TConvRulesForm.Create (ConvRules.MainForm.pas), ConvRules.MainForm.TConvRulesForm.SetThemePref (ConvRules.MainForm.pas)</para>
      /// <para>Calls: ConvRules.MainForm.TConvRulesForm.RefreshStatusColor, ConvRules.MainForm.TConvRulesForm.SetError</para>
      /// <para>Reads: FGrid   Writes: FThemeMode</para>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.RefreshStatusColor"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.SetError"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveAppliedNames"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveConditionals"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveLinks"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure ApplyTheme(AMode: TThemeMode; AInteractive: Boolean = False);

      /// <summary>Records the user's theme preference, persists it under
      /// EDITOR_REG_KEY, and applies the mode it resolves to.</summary>
      /// <param name="APref">The new preference; tpFollowIde re-reads GEditorIdeTheme.</param>
      /// <remarks>
      /// A failed registry write is swallowed: the preference still takes
      /// effect for this session, it simply will not survive a restart. Also syncs the
      /// View &gt; Theme radio items, so it is safe to call from outside the menu.
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: ConvRules.MainForm.TConvRulesForm.ThemeMenuClick (ConvRules.MainForm.pas)</para>
      /// <para>Calls: ConvRules.MainForm.TConvRulesForm.ApplyTheme, ConvRules.MainForm.TConvRulesForm.SetStatus, ConvRules.Theme.ResolveThemeMode, ConvRules.Theme.ThemePrefToStr</para>
      /// <para>Reads: FMnuTheme   Writes: FMnuTheme</para>
      /// <para>Catches: ERegistryException (swallowed)</para>
      /// <para>Touches: registry</para>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ApplyTheme"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.SetStatus"/>
      /// <seealso cref="ConvRules.Theme.ResolveThemeMode"/>
      /// <seealso cref="ConvRules.Theme.ThemePrefToStr"/>
      /// <seealso cref="ConvRules.MainForm.TConvRulesForm.ActiveAppliedNames"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure SetThemePref(APref: TThemePref);
  end;

var
  GEditorExe: string = '';
  { Library index directory + shared project DB. Each side's picker DB set is
    LibDbsFor(<side platform>, GEditorLibDir) + GEditorProjectDb -- the platform
    selects the library, the project DB is always-on and additive. }
  GEditorLibDir   : string = '';
  GEditorProjectDb: string = '';
  { Path to the shipped class-cast library (.castlib); '' = class casts unavailable
    (scalar-only, today's behavior). Resolved + set by the .dpr before CreateForm. }
  GEditorCastLib: string = '';
  { A form (.dfm or .pas) to load at start-up, from --form on the command line.
    Exists so a debug run lands straight on the unit under study instead of
    browsing to it every time. Its FOLDER also seeds the Open dialog, so a browse
    from a --form session starts beside the unit that was passed. }
  GEditorFormPath: string = '';
  { --convert-request <file>: the IDE plugin's request (C12); '' = none. Read once,
    queued from Create after the --form load (ApplyConvertRequest). }
  GEditorConvertRequest: string = '';
  { --rules-folder <dir>: the rules folder a --convert-request uses when its file has
    no rules_folder (ruling B1); '' = none. }
  GEditorRulesFolderArg: string = '';
  { Defaults come from ConvRules.Platform so the .dpr and this unit cannot drift
    apart; the .dpr overwrites both from --from-platform / --to-platform, which
    still accept win32|win64|both. FROM was cpBoth until 2026-07-29 -- see
    DEFAULT_FROM_PLATFORM for the measurements behind the change. }
  GEditorFromPlatform: TConvPlatform = DEFAULT_FROM_PLATFORM;
  GEditorToPlatform  : TConvPlatform = DEFAULT_TO_PLATFORM  ;
  { Theme. Both are read from the registry and set by the .dpr before CreateForm;
    the constructor applies ResolveThemeMode(GEditorThemePref, GEditorIdeTheme).
    GEditorIdeTheme is the IDE's raw theme name -- kept (not pre-resolved) because
    switching back to "Follow IDE" at runtime has to re-resolve against it. }
  GEditorThemePref: TThemePref = tpFollowIde;
  GEditorIdeTheme : string     = ''             ;

implementation

uses
  DragLint.Plugin.WindowFit,
  DRagLint.Core.Encoding,
  DRagLint.UI.Theme,
  System.StrUtils
  , System.Math
  , System.Generics.Defaults // CHAIN-1: TComparer, MergeChains' order
  , System.Win.Registry
  , Vcl.Clipbrd
  , ConvRules.Units
  , ConvRules.WorkingSet
  , ConvRules.CurationForm
  , ConvRules.RuleChooser
  , ConvRules.UnitPick // usmRegex / IsValidUnitSearch for the mask row
  , ConvRules.StatusLine // StatusRows: the status line's measured height
  , Vcl.FileCtrl       // SelectDirectory for the mask folder
  , Winapi.ShellAPI    // HDROP for a pasted Explorer file list
  , ConvRules.DropTarget
  , ConvRules.EngineWait // RunWithProgressDialog: proptree behind a cancellable window
  , ConvRules.Glyph     // dl:unit ConvRules.Glyph accepted -- C10 glyph-link decisions; GLYPH_COUNT_EXPR travels with FindCountLink / CountLinkIssueFor
  , ConvRules.GlyphForm // C10: the glyph-expression dialog
  , ConvRules.ConvertRequest // C12: PrepareConvertRequest / TPreparedRequest
  , ConvRules.Inheritance    // C12: DiskTextReader, the .dfm reader the request's scope is built from
  , ConvRules.ConvertRun     // C17: ReindexRefusal / ReindexOutcomeText; dl:unit ConvRules.ConvertRun accepted -- LOWER_ABORTED_FMT is the one "lowering aborted" note: an open book's failed Save writes the same text as LowerBookFile

  , ConvRules.MigrateRules   // A4: dl:unit ConvRules.MigrateRules accepted -- CAPABILITY_MIGRATE_MEMBERS is the engine capability name the #migrate commands are gated on
  , ConvRules.Migrate        // A4: the member-migration decisions the Members list and the Work list run
  , ConvRules.MigrateForm    // A4: the Migrate dialog
  , ConvRules.ConvertRunner  // A4: TConvertRow, the MigrateChecksReady parameter
  , ConvRules.MigrateRun     // A4: MigrateChecksForBook
  , ConvRules.QualifyFix     // A2: ApplyQualifyPicks / QualifyStatusText behind the Convert host's QualifyBook
  , System.Diagnostics       // C17: TStopwatch, the reindex's elapsed time
  , ConvRules.ChainForm      // CHAIN-1: the Rule chains dialog
  , ConvRules.BlockFile      // CHAIN-1: SplitBlocksFor, an existing stage book's blocks
  , ConvRules.BlockOps       // CHAIN-1: DuplicateHeaders, the stage-book append warning
  , ConvRules.InputGate      // dl:unit ConvRules.InputGate accepted -- N7/N11: GateVerdict & co. behind AppMessage; LOST_COMMAND_CONVERT travels with LostCommandStatus (WMSetCursor names the Convert command by it)
  ; // ConvRules.Usage moved UP to the interface uses -- TUsedUnitRef types a field

const
  // A4: the Members list height and the Migrate texts.
  MEMBERS_PANEL_H     = 150;
  MIGRATE_INTO_FMT    = 'into %s (line %d of %s)';
  MIGRATE_PREFIX_SEP  = ' -- ';
  MIGRATE_DELETED_FMT = 'Deleted %s from %s -- not saved: File > Save, then Convert again';

const { VCL style names as they are recorded INSIDE the .vsf files linked by
    ConvRulesEditorStyles.rc -- not the file names. Verified with
    TStyleManager.IsValidStyle; if the .rc ever swaps a style, these must follow. }
  STYLE_LIGHT = 'Windows11 Modern Light';
  STYLE_DARK  = 'Windows11 Modern Dark';
  HARVEST_CAPTION     = '(used)'; // Kind column of a harvested (not-yet-ruled) row
  UNIT_STATUS_SUBITEM = 3;        // SubItems index of the Status column
  UNIT_STATUS_COL_W   = 170;
  { the two side panels at 96 dpi, as large as their controls are placed }
  TYPES_PANEL_W = 300;
  POOL_PANEL_W  = 400;
  SIDE_PANEL_H  = 648;
  DEPTH_HINT = 'Property-tree depth for this book. Deeper = slower; the loading window shows progress.';
  DEPTH_HINT_UNSUPPORTED = 'Engine does not support book depth (needs drag-lint 1.20.6 or later).';
  { Quiet time after the last wheel / arrow-key step on the depth combo before the
    change is committed (one reload); long enough to span a run of wheel notches. }
  DEPTH_COMMIT_DELAY_MS = 600;
  { N1: how often a lost-Convert-click notice asks whether the editor is idle again. }
  LOST_CLICK_POLL_MS = 200;
  { Validation marks in the grid's cast column (GridDrawCell). Prefixes are
    painted, never stored in the cell. Colours are the shared semantic error / warn
    colours (TDLTheme.Semantic), one hue per mode so the mark reads on either style. }
  GRID_CAST_COL     = 2;
  GRID_GLYPH_COL    = 3; // C10: the link's G[I/N] expression, verbatim
  GRID_COL_COUNT    = 4;
  MARK_ERROR_PREFIX = '[!] ';
  MARK_WARN_PREFIX  = '[w] ';

  { ---- helpers ---- }

  { The folder the Open-form dialog should start in, remembered from a previous
  session. '' when never set or unreadable -- TOpenDialog then uses its own
  default, which is the correct fallback rather than an error. }
function ReadLastFormDir: string;
var
  Reg: TRegistry;
begin
  Result:= '';
  Reg:= TRegistry.Create(KEY_READ);
  try
    try
      Reg.RootKey:= HKEY_CURRENT_USER;
      if Reg.OpenKeyReadOnly(EDITOR_REG_KEY    ) then
      if Reg.ValueExists    (EDITOR_REG_FORMDIR) then
          Result:= Reg.ReadString(EDITOR_REG_FORMDIR);
    except
      on E: ERegistryException do Result:= '';
    end;
  finally
    Reg.Free;
  end; // try
end; // function

type { Scoped hourglass. Sets Screen.Cursor on create; restores the previous cursor
    when its last reference is released. Hold it in a local IInterface for the
    duration of a slow handler: `var LGuard: IInterface := HourGlass;`. }
  TCursorGuard = class(TInterfacedObject)
    private
      FPrev: TCursor;
    public
      constructor Create(ACursor: TCursor);
      destructor Destroy; override;
  end;

constructor TCursorGuard.Create(ACursor: TCursor);
begin
  inherited Create;
  FPrev:= Screen.Cursor;
  Screen.Cursor:= ACursor;
end;

destructor TCursorGuard.Destroy;
begin
  Screen.Cursor:= FPrev;
  inherited;
end;

function HourGlass: IInterface;
begin
  Result:= TCursorGuard.Create(crHourGlass);
end;

{ Forward-declared so RefreshGrid (below, well before the grid-cell helpers it
  shares this section with) can call it; implemented alongside PathOfGridCell /
  TypeOfCell / LeafNameOf. }
function GridRowMatchesFilter(const AFromCell, AToCell, AFromFilter, AToFilter: string): Boolean; forward;

var
  GGateForm: TConvRulesForm = nil; // dlggap: the form GateGetMsgHook filters for; nil = none

{ dlggap: WH_GETMESSAGE hook of the main thread. Every loop that removes a message -- a native
  common dialog's included, which never calls Application.OnMessage -- passes it here first. }
function GateGetMsgHook(ACode: Integer; AWParam: WPARAM; ALParam: LPARAM): LRESULT; stdcall;
begin
  if (ACode = HC_ACTION) and (AWParam = PM_REMOVE) and (GGateForm <> nil) and NativeDialogUp then
    GGateForm.NativeLoopMessage(PMsg(ALParam)^);
  Result:= CallNextHookEx(0, ACode, AWParam, ALParam);
end;

{ TConvRulesForm }

constructor TConvRulesForm.Create(AOwner: TComponent);
begin
  // Route the standard constructor to CreateNew (no DFM); GlobalNameSpace-free.
  inherited CreateScaledNew(AOwner, 0);
  TDLTheme.ApplyToForm(Self);
  FBook:= TRuleBook.Create;
  FSnapshot:= FBook.Snapshot; // the start-up book is an empty, unnamed one
  FFromPlatform:= GEditorFromPlatform;
  FToPlatform  := GEditorToPlatform;
  FEngine:= TEngineAdapter.Create(GEditorExe, EngineDbSet);
  // proptree runs behind a cancellable window; FTreeLoads holds depth commits back
  // for every such call, including New Conversion's class checks.
  FEngine.LongCallRunner:= RunLongCallTracked;
  // The `info --json` probe that gates both 1.20.6 features runs in RefreshDepthControl
  // (ProbeStartupCapabilities), after BuildUI: a failed probe needs the status line.
  FActiveHdr:= -1;
  FSurfaceMinVis:= 'published'; // default target surface = DFM-streamable
  { ParseCastLib, not LoadCastLib: the latter returns only the casts and drops the
    enum blocks from the same file, which the conversion catalog needs. Both halves
    are [] when no .castlib is found, so the previous behaviour is unchanged. }
  var LLib: TCastLib := ParseCastLib(GEditorCastLib);
  FCastDefs:= LLib.Casts;
  FEnumDefs:= LLib.Enums;
  // C10: validate gets --castlib from the same file (CastLibArgs drops a missing one).
  FEngine.CastLibFile:= GEditorCastLib;
  BuildUI;
  // After BuildUI: ApplyTheme repaints FGrid, which BuildUI creates.
  ApplyTheme(ResolveThemeMode(GEditorThemePref, GEditorIdeTheme));
  // Start-up without a book never reaches LoadText: gate the combo on the probe
  // and show the empty book's default here (after ApplyTheme -- the note's colour
  // is resolved through the active style).
  RefreshDepthControl;
  OnClose:= FormCloseHandler;
  OnCloseQuery:= FormCloseQueryHandler;
  Application.OnHint:= AppHint;
  Application.OnMessage:= AppMessage; // N7/N11: the one queue filter while busy
  GGateForm:= Self;                   // dlggap: ... and the one under a native common dialog
  FGateHook:= SetWindowsHookEx(WH_GETMESSAGE, @GateGetMsgHook, 0, GetCurrentThreadId);
  Visible:= True; // ensure the CreateNew form is shown by Run

  // Where the Open-form dialog resumes. --form's own folder wins over the stored
  // one, so a debug run pointed at a different tree browses THERE, not wherever
  // the last interactive session happened to be.
  FLastFormDir:= ReadLastFormDir;
  if GEditorFormPath <> '' then
    FLastFormDir:= ExtractFileDir(GEditorFormPath);

  // Destination defaults to the .dproj that owns --project-db, when it exists.
  var LDefaultDest: string:= ProjectFileForDb(GEditorProjectDb);
  if (LDefaultDest <> '') and TFile.Exists(LDefaultDest) then
    FEdDest.Text:= LDefaultDest;

  if GEditorFormPath <> '' then
  begin
    if TFile.Exists(GEditorFormPath) then
      LoadFormFiles(ExpandUnitSiblings([GEditorFormPath]))
    else
    begin
      FStartupError:= Format('--form "%s" does not exist.', [GEditorFormPath]);
      SetError(FStartupError);
    end;
  end
  else
    SetStatus('Ready. Open a .rules file, or pick From/To classes and choose ' + '"Conversion > New Conversion".');

  // C12: the request runs from PostPendingRequest, which the .dpr calls after a .rules
  // file it opens, so nothing queued earlier overwrites the request's status.
end; // constructor

procedure TConvRulesForm.PostPendingRequest;
begin
  if (GEditorConvertRequest = '') or FRequestPosted then
    Exit;
  FRequestPosted:= True;
  PostMessage(Handle, WM_APPLY_REQUEST, 0, 0);
end;

procedure TConvRulesForm.WMApplyRequest(var Message: TMessage);
begin
  ApplyConvertRequest(GEditorConvertRequest);
end;

procedure TConvRulesForm.FormCloseHandler(Sender: TObject; var Action: TCloseAction);
begin
  Action:= caFree;
  Application.Terminate;
end;

destructor TConvRulesForm.Destroy;
begin
  // First, while the fields below still live: a run that is still going is waited for, and the wait runs procedures
  // that this form has queued.
  FreeAndNil(FConvertTab);
  // Application outlives this form: a hint after the free must not call AppHint.
  if TMethod(Application.OnHint).Data = Self then
    Application.OnHint:= nil;
  if TMethod(Application.OnMessage).Data = Self then
    Application.OnMessage:= nil;
  if FGateHook <> 0 then
    UnhookWindowsHookEx(FGateHook);
  if GGateForm = Self then
    GGateForm:= nil;
  FEngine.Free;
  FBook.Free;
  // Both are lazily created (FVisualSet only if the engine answered, FDeclUnits on
  // the first lookup), so both can legitimately still be nil here.
  FVisualSet.Free;
  FComponentSet.Free;
  FPersistentSet.Free;
  FDeclUnits.Free;
  FResolver.Free;
  inherited;
end; // destructor

procedure TConvRulesForm.BuildMenu;
const { Indexed by TThemePref -- keep in step with ConvRules.Theme's declaration order. }
  CAPTIONS: array[TThemePref] of string = ('Follow &IDE', '&Light', '&Dark');
  { Indexed by TTextLevel; '' = no item (tlUtf16, D-B). }
  ENCODING_CAPTIONS: array[TTextLevel] of string = ('ASCII-7', 'ASCII-8 (ANSI)', 'UTF-8', 'UTF-8 with BOM', '', 'UTF-16 with BOM');
var
  LEncoding: TMenuItem ;
  L        : TTextLevel;
  LMenu   : TMainMenu ;
  LMapping: TMenuItem ;
  LUnits  : TMenuItem ;
  LView   : TMenuItem ;
  LTheme  : TMenuItem ;
  P       : TThemePref;

  function Top(const ACaption: string): TMenuItem;
  begin
    Result:= TMenuItem.Create(Self);
    Result.Caption:= ACaption;
    LMenu.Items.Add(Result);
  end;

begin
  LMenu:= TMainMenu.Create(Self);

  FMnuFile:= Top('&File');
  AddMenuCmd(FMnuFile, '&New'       , 'Start an empty rule book', DoNew, ShortCut(Ord('N'), [ssCtrl]));
  AddMenuCmd(FMnuFile, '&Open...'   , 'Open a conversion .rules file', DoLoad, ShortCut(Ord('O'), [ssCtrl]));
  FMiFileSave  := AddMenuCmd(FMnuFile, '&Save'      , 'Write the canonical DSL back (.bak backup, then validate)', DoSaveClick, ShortCut(Ord('S'), [ssCtrl]));
  FMiFileSaveAs:= AddMenuCmd(FMnuFile, 'Save &As...', 'Save the rule book under a new name', DoSaveAsClick, ShortCut(Ord('S'), [ssCtrl, ssShift]));
  { The book's encoding (spec 4.1 / 4.2.5): the checked item is what Save and Save As
    write. No bare UTF-16 item -- a UTF-16 book is always saved with a BOM (D-B). }
  LEncoding:= TMenuItem.Create(Self);
  LEncoding.Caption:= 'E&ncoding';
  LEncoding.Hint   := 'The encoding Save and Save As write this rule book in (checked before every save)';
  FMnuFile.Add(LEncoding);
  for L:= Low(TTextLevel) to High(TTextLevel) do
  begin
    FMnuEncoding[L]:= nil;
    if ENCODING_CAPTIONS[L] <> '' then
    begin
      FMnuEncoding[L]:= TMenuItem.Create(Self);
      FMnuEncoding[L].Caption  := ENCODING_CAPTIONS[L];
      FMnuEncoding[L].RadioItem:= True;
      FMnuEncoding[L].Tag      := Ord(L);
      FMnuEncoding[L].Checked  := (L = FBookLevel);
      FMnuEncoding[L].OnClick  := EncodingMenuClick;
      LEncoding.Add(FMnuEncoding[L]);
    end;
  end;
  AddMenuCmd(FMnuFile, '-', '', nil);
  AddMenuCmd(FMnuFile, '&Validate'  , 'Run convert-validate over the current model', DoValidate);
  FMiFileCurate:= AddMenuCmd(FMnuFile, '&Curate...' , 'Split / copy / delete / merge blocks across several rule-books, or compose them into one file for the engine', DoCurate);
  AddMenuCmd(FMnuFile, '-', '', nil);
  AddMenuCmd(FMnuFile, 'E&xit'      , 'Close the editor (asks first if there are unsaved changes)', DoExitClick);

  FMnuConversion:= Top('&Conversion');
  AddMenuCmd(FMnuConversion, '&New Conversion'   , 'Create a #convert block from the From/To pickers above', DoNewConversion);
  AddMenuCmd(FMnuConversion, '&Fill From-classes', 'Add a From-only conversion per component class on the picked unit''s form (pick the unit in the "From Unit" box first)', DoLoadUnit);
  AddMenuCmd(FMnuConversion, '-', '', nil);
  FMiExamine     := AddMenuCmd(FMnuConversion, '&Examine...' , 'Pick .dfm/.pas files and mark the From properties they actually use (green)', DoExamine);
  FMiClearExamine:= AddMenuCmd(FMnuConversion, '&Clear marks', 'Drop the current examination and unmark all rows', DoClearExamine);
  AddMenuCmd(FMnuConversion, '-', '', nil);
  AddMenuCmd(FMnuConversion, 'Con&vert...', 'Open the Convert tab: apply checked rule books to a list of source units', DoShowConvertTab);
  AddMenuCmd(FMnuConversion, 'Rule c&hains...', 'List the rule chains, cycles, duplicate From types and unit chains of the open book; merge or split them', DoRuleChains);
  // C17: no shortcut (a main-menu shortcut fires inside every edit control).
  FMiReindex:= AddMenuCmd(FMnuConversion, '&Reindex project', ReindexMenuHint(GEditorProjectDb), DoReindexProject);

  LMapping:= Top('&Mapping');
  FMiAutoMatch:= AddMenuCmd(LMapping, 'Auto-&Match', 'Assign every unambiguous, castable property pair', DoAutoMatch);
  FMiAssign    := AddMenuCmd(LMapping, '&Assign'      , 'Assign the highlighted To leaf (pool, right) to the selected From row', DoAssign);
  FMiUnassign  := AddMenuCmd(LMapping, '&Unassign'    , 'Drop the selected From row''s assignment', DoUnassign);
  FMiGlyphExpr := AddMenuCmd(LMapping, '&Glyph expression...', 'Set, change or clear the selected link''s G[I/N] glyph expression (C10)', DoGlyphExpr);
  FMiFindInFrom:= AddMenuCmd(LMapping, '&Find in From', 'Select the From-grid row whose property has the SAME name as the highlighted To leaf', DoFindInFrom);
  FMiOnlyType  := AddMenuCmd(LMapping, '&Only this type', 'Show only pool leaves whose TYPE matches the highlighted leaf (toggle)', DoOnlyType);
  AddMenuCmd(LMapping, '-', '', nil);
  FMiMappings  := AddMenuCmd(LMapping, 'Ma&ppings...' , 'Author a conditional #mapping -- one enum VALUE sets several target properties -- and #apply it to this conversion', DoMappings);

  LUnits:= Top('&Uses Units');
  AddMenuCmd(LUnits, '&Swap...'         , 'Add #useswap Old -> New1[, New2 ...] (the selected row is the Old unit)', DoAddSwap);
  AddMenuCmd(LUnits, '&Add unit...'     , 'Add #use <unit> -- a unit to ADD to the uses clause', DoAddUse);
  AddMenuCmd(LUnits, '&Remove unit'     , 'Add #unuse <unit> -- a unit to REMOVE from the uses clause', DoAddUnuse);
  AddMenuCmd(LUnits, '&Delete unit rule', 'Delete the unit rule selected on the Unit Rules tab (or dismiss the candidate / harvested row selected there)', DoDeleteUnit);
  AddMenuCmd(LUnits, '-', '', nil);
  AddMenuCmd(LUnits, 'D&erive units'    , 'Add #use/#unuse from every #convert To/From type (deduped)', DoDeriveUnits);
  AddMenuCmd(LUnits, '&Check units'     , 'Report #use/#unuse conflicts (ADD wins)', DoCheckUnits);
  FMiScopeRenames:= AddMenuCmd(LUnits, 'Accept scope re&names', 'Add #useswap Name -> Scope.Name for every selected "via scope" row', DoAcceptScopeRenames);

  LView:= Top('&View');
  LTheme:= TMenuItem.Create(Self);
  LTheme.Caption:= '&Theme';
  LView.Add(LTheme);
  for P:= Low(TThemePref) to High(TThemePref) do
  begin
    FMnuTheme[P]:= TMenuItem.Create(Self);
    FMnuTheme[P].Caption:= CAPTIONS[P];
    FMnuTheme[P].RadioItem:= True;
    FMnuTheme[P].Tag:= Ord(P);
    FMnuTheme[P].Checked:= (P = GEditorThemePref);
    FMnuTheme[P].OnClick:= ThemeMenuClick;
    LTheme.Add(FMnuTheme[P]);
  end;
  // Task 3: no shortcut (a main-menu shortcut fires inside every edit control).
  AddMenuCmd(LView, '&Work list', 'Show what the last Convert run''s converted units still use from the old components (engine pas_uses)', DoShowWorkList);

  Menu:= LMenu;
end; // procedure

procedure TConvRulesForm.ThemeMenuClick(Sender: TObject);
begin
  SetThemePref(TThemePref((Sender as TMenuItem).Tag));
end;

procedure TConvRulesForm.EncodingMenuClick(Sender: TObject);
begin
  SetBookLevel(TTextLevel((Sender as TMenuItem).Tag));
  SetStatus(Format('Encoding set to %s (unsaved) -- the next Save writes it (and asks first if a character would be lost).', [LevelName(FBookLevel)]));
end;

procedure TConvRulesForm.SetBookLevel(ALevel: TTextLevel);
const
  SUFFIX_START = '  [';
var
  LCaption: string ;
  LPos    : Integer;
begin
  FBookLevel:= ALevel;
  for var L: TTextLevel:= Low(TTextLevel) to High(TTextLevel) do
    if FMnuEncoding[L] <> nil then
      FMnuEncoding[L].Checked:= (L = ALevel);
  if FLblFile = nil then
    Exit;
  LCaption:= FLblFile.Caption;
  LPos:= Pos(SUFFIX_START, LCaption);
  if LPos > 0 then
    LCaption:= Copy(LCaption, 1, LPos - 1);
  FLblFile.Caption:= LCaption + SUFFIX_START + LevelName(ALevel) + ']';
end;

function TConvRulesForm.AddMenuCmd(AParent: TMenuItem; const ACaption, AHint: string; AHandler: TNotifyEvent; AShortCut: TShortCut): TMenuItem;
begin
  Result:= TMenuItem.Create(Self);
  Result.Caption := ACaption;
  Result.Hint    := AHint;
  Result.OnClick := AHandler;
  Result.ShortCut:= AShortCut;
  AParent.Add(Result);
end;

const
  STATUS_MARGIN = 8;   // the status line's left / right gap inside the top panel
  STATUS_TOP    = 11;  // its top in the panel (row 0)
  STATUS_ROW_H  = 15;  // its one-row height before the first FitStatusLine

procedure TConvRulesForm.WMEnterMenuLoop(var Msg: TMessage);
begin
  inherited;  // dl:ok inherited-bare@246d -- REVIEWED 2026-09-29 a message method has no named ancestor method; bare inherited is how the message reaches the ancestor handler / DefaultHandler
  FStatusBefore:= FLblStatus.Caption;
  FMenuOpen    := True;
end;

procedure TConvRulesForm.WMExitMenuLoop(var Msg: TMessage);
begin
  inherited;  // dl:ok inherited-bare@246d -- REVIEWED 2026-09-29 a message method has no named ancestor method; bare inherited is how the message reaches the ancestor handler / DefaultHandler
  FMenuOpen:= False;
  ShowStatusText(FStatusBefore);
end;

procedure TConvRulesForm.AppHint(Sender: TObject);
begin
  if FMenuOpen then
    ShowStatusText(GetLongHint(Application.Hint));
end;

var
  GMainMenuQueryMsg: Cardinal = 0; // RegisterWindowMessage(MAIN_MENU_QUERY_MSG), on first use
  GBusyQueryMsg    : Cardinal = 0; // RegisterWindowMessage(EDITOR_BUSY_QUERY_MSG), on first use

procedure TConvRulesForm.WndProc(var Message: TMessage);
begin
  if GMainMenuQueryMsg = 0 then
    GMainMenuQueryMsg:= RegisterWindowMessage(MAIN_MENU_QUERY_MSG);
  if GBusyQueryMsg = 0 then
    GBusyQueryMsg:= RegisterWindowMessage(EDITOR_BUSY_QUERY_MSG);
  if (GBusyQueryMsg <> 0) and (Message.Msg = GBusyQueryMsg) then
  begin
    Message.Result:= if EditorBusy(FTreeLoads, Screen.Cursor = crHourGlass) then EDITOR_BUSY_ANSWER else EDITOR_IDLE_ANSWER;
    Exit;
  end;
  if (GMainMenuQueryMsg <> 0) and (Message.Msg = GMainMenuQueryMsg) then
  begin
    Message.Result:= 0;
    if Menu <> nil then
      Message.Result:= LRESULT(Menu.Handle);
    Exit;
  end;
  inherited WndProc(Message);
end;

procedure TConvRulesForm.SetThemePref(APref: TThemePref);
var
  Reg: TRegistry ;
  P  : TThemePref;
begin
  GEditorThemePref:= APref;
  for P:= Low(TThemePref) to High(TThemePref) do
    if FMnuTheme[P] <> nil then
      FMnuTheme[P].Checked:= (P = APref);

  // Persist. A locked/denied HKCU is not worth an error dialog mid-session: the
  // preference still applies now, it just will not survive a restart.
  Reg:= TRegistry.Create(KEY_READ or KEY_WRITE);
  try
    try
      Reg.RootKey:= HKEY_CURRENT_USER;
      if Reg.OpenKey(EDITOR_REG_KEY, True) then
        Reg.WriteString(EDITOR_REG_THEME, ThemePrefToStr(APref));
    except
      on E: ERegistryException do
        SetStatus('Theme applied for this session, but could not be saved: ' + E.Message);
    end;
  finally
    Reg.Free;
  end; // try

  ApplyTheme(ResolveThemeMode(APref, GEditorIdeTheme), True); // user-driven: report a fallback
end; // procedure

procedure TConvRulesForm.ApplyTheme(AMode: TThemeMode; AInteractive: Boolean = False);
var
  LStyle : string ;
  LFailed: Boolean;
begin
  FThemeMode:= AMode;
  if AMode = tmDark then
    LStyle:= STYLE_DARK
  else
    LStyle:= STYLE_LIGHT;
  // ShowErrorDialog=False: a missing style resource must not pop a modal at start-up.
  LFailed:= not TStyleManager.TrySetStyle(LStyle, False);
  if LFailed then
    TStyleManager.TrySetStyle(TStyleManager.SystemStyleName, False);
  RefreshStatusColor; // seFont is off there, so the style will not do it for us
  if FGrid <> nil then
    FGrid.Invalidate;
  // The user picked a mode and the window barely changed: say why, or the only clue
  // that STYLE_LIGHT/STYLE_DARK have drifted from ConvRulesEditorStyles.rc is that
  // nothing happens. Start-up keeps its silence.
  if LFailed and AInteractive then
    SetError('Theme style "' + LStyle + '" is not linked into this build -- ' + 'fell back to the system style.');
end; // procedure

{ Enables only what the current selection supports. Several actions were previously always
  enabled and reported an error only when pressed; that is a worse experience than a
  disabled button, and it hid which state each action actually requires. }
procedure TConvRulesForm.UpdateMenuEnabled;
begin
  FMiAssign.Enabled:= (FActiveHdr >= 0) and (FGrid.Row > 0) and (FPool.ItemIndex >= 0);
  FMiUnassign.Enabled:= (FActiveHdr >= 0) and (FGrid.Row > 0);
  FMiFindInFrom.Enabled:= (FActiveHdr >= 0) and (FPool.ItemIndex >= 0);
  FMiExamine.Enabled:= (FActiveHdr >= 0);
  FMiClearExamine.Enabled:= (Length(FUsedProps) > 0) or (Length(FUnitCandidates) > 0);
  FMiMappings.Enabled:= (FActiveHdr >= 0);
  FMiAutoMatch.Enabled:= (FActiveHdr >= 0); // job C6: enabled, it only answered "Select or create a rule first."
  FMiGlyphExpr.Enabled:= (FActiveHdr >= 0); // C10 ruling B2: same gate as Auto-Match
  if (FMiScopeRenames <> nil) and (FUnitList <> nil) then
  begin
    var LScope: Boolean:= False;
    for var LItem: TListItem in SelectedUnitRows do
      if (LItem.Caption = HARVEST_CAPTION) and (LItem.SubItems.Count > 1) and (LItem.SubItems[1] <> '') then
        LScope:= True;
    FMiScopeRenames.Enabled:= LScope;
  end;
end;

{ FGrid.OnSelectCell -- the grid row is half of the Assign/Unassign gate, so the
  menu has to be re-evaluated whenever it moves. CanSelect is left untouched:
  this hook only observes. }
procedure TConvRulesForm.GridSelectCell(Sender: TObject; ACol, ARow: Integer; var CanSelect: Boolean);
begin
  UpdateMenuEnabled;
  { ARow, not FGrid.Row: OnSelectCell fires BEFORE the grid commits the move, so
    FGrid.Row is still the OLD row here and the catalog would trail one selection
    behind -- visibly wrong, and wrong in the direction that looks like it works. }
  RefreshConvOptions(ARow);
end;

{ FPool.OnClick -- the pool highlight is the other half of the Assign gate (and
  all of the Find-in-From gate). }
procedure TConvRulesForm.PoolSelectionChanged(Sender: TObject);
begin
  UpdateMenuEnabled;
end;

procedure TConvRulesForm.BuildUI;
var
  Split1        : TSplitter;
  Split2        : TSplitter;
  LeftPanel     : TPanel   ;
  GridPanel     : TPanel   ;
  PoolPanel     : TPanel   ;
  FormTypesPanel: TPanel   ;
  LblFormHdr    : TLabel   ;
  LblFilter     : TLabel   ;
  BtnRescan     : TButton  ;
  BtnSkip       : TButton  ;
  BtnOpenForm   : TButton  ;
  TabClasses    : TTabSheet;
  TabRaw        : TTabSheet;
  TabUnits      : TTabSheet;
begin
  Caption:= 'ConvRulesEditor -- conversion rule-book editor';
  { never larger than the screen: on a small one the panels share what there is }
  Width := Min(ScaleToFont(Self, 1600), Screen.WorkAreaWidth);  // dl:ok large-magic-number@5917 -- the design width at 96 dpi
  Height:= Min(ScaleToFont(Self, 720), Screen.WorkAreaHeight);  // dl:ok large-magic-number@30a3 -- the design height at 96 dpi
  Position:= poScreenCenter;

  // Menu bar first: it takes its strip off the top of the client area before the
  // aligned panels below are laid out.
  BuildMenu;

  // --- bottom status bar (created first so it reserves the bottom edge; the top
  //     status label stays too, but this makes the current message visible even
  //     when the window is short and the top panel scrolls off) ---
  FStatusBar:= TStatusBar.Create(Self);
  FStatusBar.Parent     := Self;
  FStatusBar.SimplePanel:= True;
  FStatusBar.SimpleText := 'Ready.';

  // --- top panel: status line / class builder / project-unit helper / path.
  //     Its four file-action buttons moved to the menu, so row 0 is now the
  //     status line alone and gets the full width. ---
  FPanelTop:= TPanel.Create(Self);
  FPanelTop.Parent:= Self; FPanelTop.Align:= alTop; FPanelTop.Height:= ScaleToFont(Self, 122);  // dl:ok large-magic-number@70e8, multiple-statements-per-line@70e8 -- REVIEWED 2026-12-25 IDEDPI28: a fixed place or size at 96 dpi, in an older line of the window
  FPanelTop.BevelOuter:= bvNone;

  FLblStatus:= TLabel.Create(Self);
  FLblStatus.Parent:= FPanelTop;
  // Full width, word-wrapped, measured height (FitStatusLine): a long red error
  // used to auto-size past its row and spill over the From Unit row below.
  FLblStatus.AutoSize:= False;
  FLblStatus.WordWrap:= True;
  var StatusLeft: Integer:= ScaleToFont(Self, STATUS_MARGIN);
  FLblStatus.SetBounds(StatusLeft, ScaleToFont(Self, STATUS_TOP), Self.ClientWidth - 2 * StatusLeft, ScaleToFont(Self, STATUS_ROW_H));
  FLblStatus.Anchors:= [akLeft, akTop, akRight];
  FLblStatus.ShowHint:= True;
  // seFont off: with it on, the active style overrides Font.Color and SetError's
  // red would never show. SetStatus resolves its own colour via StyleServices.
  FLblStatus.StyleElements:= FLblStatus.StyleElements - [seFont];
  FPanelTop.OnResize:= PanelTopResize;

  // --- row 1: From Unit [v]  [Fill From-classes] -- pick a unit first, then its
  //     component classes drop into the rules library as From-only conversions ---
  var LblUnit: TLabel:= TLabel.Create(Self);
  LblUnit.Parent:= FPanelTop; PlaceAt(LblUnit, 8, 42, 58, 15); LblUnit.Caption:= 'From Unit:';  // dl:ok large-magic-number@de82, magic-literal@de82, multiple-statements-per-line@de82 -- REVIEWED 2026-12-25 IDEDPI28: a fixed place or size at 96 dpi, in an older line of the window
  FCbUnit:= TComboBox.Create(Self);
  FCbUnit.Parent:= FPanelTop; PlaceAt(FCbUnit, 68, 39, 276, 23);  // dl:ok large-magic-number@3e55, magic-literal@3e55, multiple-statements-per-line@3e55 -- REVIEWED 2026-12-25 IDEDPI28: a fixed place or size at 96 dpi, in an older line of the window
  FCbUnit.AutoComplete:= True; FCbUnit.DropDownCount:= 24;
  FCbUnit.Hint:= 'Pick a project unit to add a From-only conversion per component class on its form (optional)';
  FCbUnit.Hint:= 'Pick a project unit -- or Browse... for one outside the project -- '
    + 'to add a From-only conversion per component class on its form (optional)';
  FCbUnit.ShowHint:= True; FCbUnit.OnDropDown:= CbLoadUnits;
  // Picking a unit fills the Unit Rules tab (and the class list) right away; the
  // button is only needed for the engine's component scan. Measured 2026-09-17:
  // with only OnDropDown wired, Browse... + a pick left the tab empty and the
  // operator read that as "6cfaa158 does not work".
  FCbUnit.OnSelect:= CbUnitSelected;
  // Its "Fill From-classes" trigger is the Conversion menu item of that name.

  // A unit worth converting is often NOT a project member yet -- that is the
  // normal state of legacy code being migrated INTO a project. The combo lists
  // project units only, so without this button there is no way to aim
  // "Fill From-classes" at a loose .pas/.dfm pair.
  var BtnBrowseUnit: TButton:= TButton.Create(Self);
  BtnBrowseUnit.Parent:= FPanelTop; PlaceAt(BtnBrowseUnit, 350, 39, 90, 23);  // dl:ok large-magic-number@c7fb, magic-literal@c7fb, multiple-statements-per-line@c7fb -- REVIEWED 2026-12-25 IDEDPI28: a fixed place or size at 96 dpi, in an older line of the window
  BtnBrowseUnit.Caption:= 'Browse...';
  BtnBrowseUnit.Hint:= 'Pick a .pas/.dfm that is NOT in the project; its full path '
    + 'goes into the From Unit box, then use "Fill From-classes"';
  BtnBrowseUnit.ShowHint:= True;
  BtnBrowseUnit.OnClick := DoBrowseFromUnit;

  // The unit picker: the same list as the drop-down plus the FROM library, with
  // a partial / wildcard / regex filter the combo's prefix auto-complete lacks.
  var BtnPickUnit: TButton:= TButton.Create(Self);
  BtnPickUnit.Parent:= FPanelTop;
  PlaceAt(BtnPickUnit, 444, 39, 70, 23);  // dl:ok magic-literal@a22e, large-magic-number@a22e -- REVIEWED 2026-09-24 same unnamed SetBounds coordinate idiom used by every control in BuildUI; REVIEWED 2026-12-25 IDEDPI28: a fixed place or size at 96 dpi
  BtnPickUnit.Caption:= 'Pick...';
  BtnPickUnit.Hint:= 'Choose the From Unit with the unit picker (filter by part of the name, a mask or a regex)';
  BtnPickUnit.ShowHint:= True;
  BtnPickUnit.OnClick := DoPickFromUnit;

  // Target surface: DFM = published props only; PAS = public props + public fields.
  // Selects proptree --min-visibility for the From/To trees (engine schema v17).
  var LblSurf: TLabel:= TLabel.Create(Self);
  LblSurf.Parent:= FPanelTop; PlaceAt(LblSurf, 520, 42, 58, 15); LblSurf.Caption:= 'Surface:';  // dl:ok large-magic-number@633d, magic-literal@633d, multiple-statements-per-line@633d -- REVIEWED 2026-12-25 IDEDPI28: a fixed place or size at 96 dpi, in an older line of the window
  FCbSurface:= TComboBox.Create(Self);
  FCbSurface.Parent:= FPanelTop; PlaceAt(FCbSurface, 580, 39, 190, 23);  // dl:ok large-magic-number@61a8, magic-literal@61a8, multiple-statements-per-line@61a8 -- REVIEWED 2026-12-25 IDEDPI28: a fixed place or size at 96 dpi, in an older line of the window
  FCbSurface.Style:= csDropDownList;
  FCbSurface.Items.Add('DFM (published props)'      );
  FCbSurface.Items.Add('PAS (public props + fields)');
  FCbSurface.ItemIndex:= 0;
  FCbSurface.Hint:= 'Target surface: DFM = published (DFM-streamable) only; '
    + 'PAS = public props + public fields. Read-only leaves are always hidden.';
  FCbSurface.ShowHint:= True;
  FCbSurface.OnChange:= SurfaceChanged;

  // Book tree depth (#depth): read from the book, written back by DepthChanged.
  // A drop-down, not a spin edit -- one change = one (possibly slow) reload.
  var LblDepth: TLabel:= TLabel.Create(Self);
  LblDepth.Parent:= FPanelTop;
  PlaceAt(LblDepth, 780, 42, 40, 15);  // dl:ok magic-literal@a104, large-magic-number@a104 -- Task 5; same unnamed SetBounds coordinate idiom used by every control in BuildUI; REVIEWED 2026-12-25 IDEDPI28: a fixed place or size at 96 dpi
  LblDepth.Caption:= 'Depth:';
  FCbDepth:= TComboBox.Create(Self);
  FCbDepth.Parent:= FPanelTop;
  PlaceAt(FCbDepth, 822, 39, 56, 23);  // dl:ok magic-literal@4adf, large-magic-number@4adf -- Task 5; same unnamed SetBounds coordinate idiom used by every control in BuildUI; REVIEWED 2026-12-25 IDEDPI28: a fixed place or size at 96 dpi
  FCbDepth.Style:= csDropDownList;
  for var D: Integer:= BOOK_DEPTH_MIN to BOOK_DEPTH_MAX do
    FCbDepth.Items.Add(IntToStr(D));
  FCbDepth.ItemIndex:= BOOK_DEPTH_DEFAULT - BOOK_DEPTH_MIN;
  FCbDepth.ShowHint:= True;
  // Commit on close-up, or once the wheel / arrow-key steps settle: OnChange fires per
  // step, and every commit is a full (possibly slow) tree reload.
  FCbDepth.OnChange := DepthComboChange;
  FCbDepth.OnCloseUp:= DepthComboCloseUp;
  FDepthComboWndProc:= FCbDepth.WindowProc;
  FCbDepth.WindowProc:= DepthComboWndProc;
  FDepthTimer:= TTimer.Create(Self);
  FDepthTimer.Enabled := False;
  FDepthTimer.Interval:= DEPTH_COMMIT_DELAY_MS;
  FDepthTimer.OnTimer := DepthTimerFire;
  FLostClickTimer:= TTimer.Create(Self);
  FLostClickTimer.Enabled := False;
  FLostClickTimer.Interval:= LOST_CLICK_POLL_MS;
  FLostClickTimer.OnTimer := LostClickTimerFire;
  FLblDepthNote:= TLabel.Create(Self);
  FLblDepthNote.Parent:= FPanelTop;
  PlaceAt(FLblDepthNote, 884, 42, 200, 15);  // dl:ok magic-literal@d29b, large-magic-number@d29b -- Task 5; same unnamed SetBounds coordinate idiom used by every control in BuildUI; REVIEWED 2026-12-25 IDEDPI28: a fixed place or size at 96 dpi
  // Without seFont the VCL style repaints the caption in the style colour and red is lost.
  FLblDepthNote.StyleElements:= [seClient, seBorder];

  // --- row 2: From [v]  ->  To [v]  [New Conversion] ---
  // FROM holds all source components (TComponent desc, Win32+Win64 union); TO holds
  // target controls (TControl desc, target platform). See LoadAllClasses.
  var LblFrom: TLabel:= TLabel.Create(Self);
  LblFrom.Parent:= FPanelTop; PlaceAt(LblFrom, 8, 74, 34, 15); LblFrom.Caption:= 'From:';  // dl:ok large-magic-number@0e9b, magic-literal@0e9b, multiple-statements-per-line@0e9b -- REVIEWED 2026-12-25 IDEDPI28: a fixed place or size at 96 dpi, in an older line of the window
  FCbFrom:= TComboBox.Create(Self);
  FCbFrom.Parent:= FPanelTop; PlaceAt(FCbFrom, 44, 71, 300, 23);  // dl:ok large-magic-number@38c3, magic-literal@38c3, multiple-statements-per-line@38c3 -- REVIEWED 2026-12-25 IDEDPI28: a fixed place or size at 96 dpi, in an older line of the window
  FCbFrom.AutoComplete:= True; FCbFrom.DropDownCount:= 24;
  FCbFrom.Hint:= 'Source components (Win32+Win64) -- type to filter (TEdit, TOvcTable, TTable, ...)';
  FCbFrom.ShowHint:= True; FCbFrom.OnDropDown:= CbLoadClasses;

  var LblArrow: TLabel:= TLabel.Create(Self);
  LblArrow.Parent:= FPanelTop; PlaceAt(LblArrow, 350, 74, 20, 15); LblArrow.Caption:= '->';  // dl:ok large-magic-number@9c38, magic-literal@9c38, multiple-statements-per-line@9c38 -- REVIEWED 2026-12-25 IDEDPI28: a fixed place or size at 96 dpi, in an older line of the window
  var LblTo: TLabel:= TLabel.Create(Self);
  LblTo.Parent:= FPanelTop; PlaceAt(LblTo, 374, 74, 22, 15); LblTo.Caption:= 'To:';  // dl:ok large-magic-number@8f2a, magic-literal@8f2a, multiple-statements-per-line@8f2a -- REVIEWED 2026-12-25 IDEDPI28: a fixed place or size at 96 dpi, in an older line of the window
  FCbTo:= TComboBox.Create(Self);
  FCbTo.Parent:= FPanelTop; PlaceAt(FCbTo, 398, 71, 300, 23);  // dl:ok large-magic-number@fc7c, magic-literal@fc7c, multiple-statements-per-line@fc7c -- REVIEWED 2026-12-25 IDEDPI28: a fixed place or size at 96 dpi, in an older line of the window
  FCbTo.AutoComplete:= True; FCbTo.DropDownCount:= 24;
  FCbTo.Hint:= 'Target controls (Win64) -- type to filter (TcxTextEdit, TcxGrid, ...)';
  FCbTo.ShowHint:= True; FCbTo.OnDropDown:= CbLoadClasses;
  // The pair's trigger is the Conversion menu's "New Conversion" item.

  // --- platform selectors: FROM platform / TO platform (re-scope the pickers) ---
  // Combo item order (Win32,Win64,Both) matches TConvPlatform (cpWin32,cpWin64,
  // cpBoth) by ordinal, so ItemIndex <-> Ord(platform) round-trips.
  var LblFromPlat: TLabel:= TLabel.Create(Self);
  LblFromPlat.Parent:= FPanelTop; PlaceAt(LblFromPlat, 844, 74, 34, 15); LblFromPlat.Caption:= 'FROM';  // dl:ok large-magic-number@6b7b, magic-literal@6b7b, multiple-statements-per-line@6b7b -- REVIEWED 2026-12-25 IDEDPI28: a fixed place or size at 96 dpi, in an older line of the window
  FCbFromPlat:= TComboBox.Create(Self);
  FCbFromPlat.Parent:= FPanelTop; PlaceAt(FCbFromPlat, 882, 71, 80, 23);  // dl:ok large-magic-number@cd18, magic-literal@cd18, multiple-statements-per-line@cd18 -- REVIEWED 2026-12-25 IDEDPI28: a fixed place or size at 96 dpi, in an older line of the window
  FCbFromPlat.Style:= csDropDownList;
  FCbFromPlat.Items.Add('Win32'); FCbFromPlat.Items.Add('Win64'); FCbFromPlat.Items.Add('Both');
  FCbFromPlat.ItemIndex:= Ord(FFromPlatform);
  FCbFromPlat.Hint:= 'Library platform the FROM types come from'; FCbFromPlat.ShowHint:= True;
  FCbFromPlat.OnChange:= PlatformChanged;

  var LblToPlat: TLabel:= TLabel.Create(Self);
  LblToPlat.Parent:= FPanelTop; PlaceAt(LblToPlat, 968, 74, 22, 15); LblToPlat.Caption:= 'TO';  // dl:ok large-magic-number@567f, magic-literal@567f, multiple-statements-per-line@567f -- REVIEWED 2026-12-25 IDEDPI28: a fixed place or size at 96 dpi, in an older line of the window
  FCbToPlat:= TComboBox.Create(Self);
  FCbToPlat.Parent:= FPanelTop; PlaceAt(FCbToPlat, 994, 71, 80, 23);  // dl:ok large-magic-number@5368, magic-literal@5368, multiple-statements-per-line@5368 -- REVIEWED 2026-12-25 IDEDPI28: a fixed place or size at 96 dpi, in an older line of the window
  FCbToPlat.Style:= csDropDownList;
  FCbToPlat.Items.Add('Win32'); FCbToPlat.Items.Add('Win64'); FCbToPlat.Items.Add('Both');
  FCbToPlat.ItemIndex:= Ord(FToPlatform);
  FCbToPlat.Hint:= 'Library platform the TO types come from'; FCbToPlat.ShowHint:= True;
  FCbToPlat.OnChange:= PlatformChanged;

  FLblFile:= TLabel.Create(Self);
  FLblFile.Parent:= FPanelTop; PlaceAt(FLblFile, 8, 101, 1080, 15);  // dl:ok large-magic-number@4ade, magic-literal@4ade, multiple-statements-per-line@4ade -- REVIEWED 2026-12-25 IDEDPI28: a fixed place or size at 96 dpi, in an older line of the window
  FLblFile.Caption:= '(no file)';

  // --- the "types on examined form" panel now BUILDS inside TabClasses, the
  //     new first tab of FTabs below (OWNER AMENDMENT 2026-09-20) -- see that
  //     block for FormTypesPanel and everything parented to it.

  // --- left: rules library + tabs ---
  LeftPanel:= TPanel.Create(Self);
  LeftPanel.Parent:= Self;
  LeftPanel.Align:= alLeft;
  LeftPanel.Width:= ScaleToFont(Self, 380);  // dl:ok large-magic-number@49ef -- REVIEWED 2026-12-25 IDEDPI28: a fixed place or size at 96 dpi
  LeftPanel.BevelOuter:= bvNone;

  FTabs:= TPageControl.Create(Self);
  FTabs.Parent:= LeftPanel;
  FTabs.Align:= alClient;

  { OWNER AMENDMENT 2026-09-20: the retired "Rules Library" placeholder tab
    (TabRules) is gone. A full-window screenshot showed it occupying the WHOLE
    leftmost column, empty, while the real "Types on form" panel sat one
    column over -- so deleting the tab alone would have left the checklist
    behind a page control that still carried "Raw DSL" and "Unit Rules". This
    new tab is the panel's home instead: FormTypesPanel (and everything
    parented to it -- Open form / Rescan / Skip, the standard-controls
    checkbox, the named-filter editor, FFormTypeList, FRules) reparents onto
    TabClasses, alClient, rather than onto Self, alLeft. That is also why the
    old FormTypesPanel column and its SplitForms splitter are gone entirely:
    the form goes from four columns to three. Accepted cost, the owner's own
    words: the checklist is hidden while Raw DSL or Unit Rules is selected. }
  TabClasses:= TTabSheet.Create(FTabs);
  TabClasses.PageControl:= FTabs;
  TabClasses.Caption:= 'Classes';

  // --- the types ON the examined form, now living inside TabClasses ---
  FormTypesPanel:= TPanel.Create(Self);
  FormTypesPanel.Parent:= TabClasses;
  // The size its controls are placed for: their anchors keep the distances to THESE edges once it fills the tab.
  PlaceAt(FormTypesPanel, 0, 0, TYPES_PANEL_W, SIDE_PANEL_H);
  FormTypesPanel.BevelOuter:= bvNone;

  LblFormHdr:= TLabel.Create(Self);
  LblFormHdr.Parent:= FormTypesPanel; PlaceAt(LblFormHdr, 6, 8, 288, 15);  // dl:ok large-magic-number@9834, magic-literal@9834, multiple-statements-per-line@9834 -- REVIEWED 2026-12-25 IDEDPI28: a fixed place or size at 96 dpi, in an older line of the window
  LblFormHdr.Caption:= 'Types on form (Examine to fill)';

  BtnOpenForm:= TButton.Create(Self);
  BtnOpenForm.Parent:= FormTypesPanel; PlaceAt(BtnOpenForm, 6, 26, 90, 23);  // dl:ok large-magic-number@56ab, magic-literal@56ab, multiple-statements-per-line@56ab -- REVIEWED 2026-12-25 IDEDPI28: a fixed place or size at 96 dpi, in an older line of the window
  BtnOpenForm.Caption := 'Open form...';
  BtnOpenForm.Hint    := 'Browse for a .dfm/.pas; its sibling is loaded too';
  BtnOpenForm.ShowHint:= True;
  BtnOpenForm.OnClick := DoOpenForm;

  BtnRescan:= TButton.Create(Self);
  BtnRescan.Parent:= FormTypesPanel; PlaceAt(BtnRescan, 102, 26, 92, 23);  // dl:ok large-magic-number@3b3c, magic-literal@3b3c, multiple-statements-per-line@3b3c -- REVIEWED 2026-12-25 IDEDPI28: a fixed place or size at 96 dpi, in an older line of the window
  BtnRescan.Caption := 'Rescan rules';
  BtnRescan.Hint    := 'Re-read the rules folder and rebuild the coverage index';
  BtnRescan.ShowHint:= True;
  BtnRescan.OnClick := RescanRulesFolder;

  BtnSkip:= TButton.Create(Self);
  BtnSkip.Parent:= FormTypesPanel;
  PlaceAt(BtnSkip, 200, 26, 94, 23);  // dl:ok magic-literal@5927, large-magic-number@5927 -- Task 13; same unnamed SetBounds coordinate idiom used by every control in BuildUI; REVIEWED 2026-12-25 IDEDPI28: a fixed place or size at 96 dpi
  BtnSkip.Caption := 'Skip';
  BtnSkip.Hint    := 'Mark or unmark the selected type as "do not convert" (toggles)';
  BtnSkip.ShowHint:= True;
  BtnSkip.OnClick := ToggleFormTypeSkip;

  FChkStdCtrls:= TCheckBox.Create(Self);
  FChkStdCtrls.Parent:= FormTypesPanel; PlaceAt(FChkStdCtrls, 6, 54, 288, 17);  // dl:ok large-magic-number@db2e, magic-literal@db2e, multiple-statements-per-line@db2e -- REVIEWED 2026-12-25 IDEDPI28: a fixed place or size at 96 dpi, in an older line of the window
  FChkStdCtrls.Caption:= 'Exclude standard VCL / FMX controls';

  LblFilter:= TLabel.Create(Self);
  LblFilter.Parent:= FormTypesPanel; PlaceAt(LblFilter, 6, 76, 288, 15);  // dl:ok large-magic-number@e6b2, magic-literal@e6b2, multiple-statements-per-line@e6b2 -- REVIEWED 2026-12-25 IDEDPI28: a fixed place or size at 96 dpi, in an older line of the window
  LblFilter.Caption:= 'Named filter -- mark every matching class as "do not convert":';

  FFilterMemo:= TMemo.Create(Self);
  FFilterMemo.Parent:= FormTypesPanel; PlaceAt(FFilterMemo, 6, 94, 288, 60);  // dl:ok large-magic-number@397e, magic-literal@397e, multiple-statements-per-line@397e -- REVIEWED 2026-12-25 IDEDPI28: a fixed place or size at 96 dpi, in an older line of the window
  FFilterMemo.ScrollBars:= ssVertical;

  { Named filter: a regex pattern set (FFilterMemo) plus a name (FFilterName) and
    an Apply button. Task 9 -- see ApplyNamedFilterClick. Sits flush under the
    memo, same idiom as the rest of this panel's stacked controls; every
    control from FRulesFilter down is shifted +23px to make room. }
  FFilterName:= TEdit.Create(Self);
  FFilterName.Parent:= FormTypesPanel;
  PlaceAt(FFilterName, 6, 154, 150, 21);  // dl:ok magic-literal@8803, large-magic-number@8803 -- Task 9; same unnamed SetBounds coordinate idiom used by every control in BuildUI; REVIEWED 2026-12-25 IDEDPI28: a fixed place or size at 96 dpi
  FFilterName.TextHint:= 'filter name, e.g. DevExpress';

  FBtnApplyFilter:= TButton.Create(Self);
  FBtnApplyFilter.Parent:= FormTypesPanel;
  PlaceAt(FBtnApplyFilter, 162, 154, 132, 21);  // dl:ok magic-literal@b488, large-magic-number@b488 -- Task 9; same unnamed SetBounds coordinate idiom used by every control in BuildUI; REVIEWED 2026-12-25 IDEDPI28: a fixed place or size at 96 dpi
  FBtnApplyFilter.Caption:= 'Mark matching';
  FBtnApplyFilter.OnClick:= ApplyNamedFilterClick;

  { Was the retired rules-library "filter by To type" box. It is now the class
    SEARCH: a partial, case-insensitive match that changes only which rows are
    visible. It must never change a check state -- a search that silently
    unmarked work would make the progress line a lie. }
  FRulesFilter:= TEdit.Create(Self);
  FRulesFilter.Parent:= FormTypesPanel;
  PlaceAt(FRulesFilter, 6, 177, 288, 21);  // dl:ok magic-literal@c6c6, large-magic-number@c6c6 -- Task 8, shifted +23 by Task 9 for the named-filter row above; same unnamed SetBounds coordinate idiom used by every control in BuildUI; REVIEWED 2026-12-25 IDEDPI28: a fixed place or size at 96 dpi
  FRulesFilter.TextHint:= 'find a class...';
  FRulesFilter.OnChange:= ClassSearchChange;

  FLblFormTypes:= TLabel.Create(Self);
  FLblFormTypes.Parent:= FormTypesPanel;
  PlaceAt(FLblFormTypes, 6, 202, 288, 15);  // dl:ok magic-literal@9db1, large-magic-number@9db1 -- Task 8, shifted +23 by Task 9; same unnamed-coordinate idiom as its siblings; REVIEWED 2026-12-25 IDEDPI28: a fixed place or size at 96 dpi
  FLblFormTypes.Caption:= '';

  { Form types list: reduced height to make room for the rules list below it.
    A checklist, not a plain listbox -- the box IS the skip control; ToggleFormTypeSkip's
    button remains as the keyboard/no-mouse path to the same decision. }
  FFormTypeList:= TCheckListBox.Create(Self);
  FFormTypeList.Parent:= FormTypesPanel;
  PlaceAt(FFormTypeList, 6, 220, 288, 170);  // dl:ok magic-literal@c770, large-magic-number@c770 -- Task 8, shifted +23 by Task 9; same unnamed-coordinate idiom as its siblings; REVIEWED 2026-12-25 IDEDPI28: a fixed place or size at 96 dpi
  FFormTypeList.Anchors:= [akLeft, akTop, akRight];
  FFormTypeList.Style     := lbOwnerDrawFixed;
  FFormTypeList.ItemHeight:= ScaleToFont(Self, 18);  // dl:ok large-magic-number@da19, magic-literal@da19 -- REVIEWED 2026-12-25 IDEDPI28: a fixed place or size at 96 dpi
  FFormTypeList.OnDrawItem  := FormTypeDrawItem;
  FFormTypeList.OnClick     := FormTypeClick;
  FFormTypeList.OnDblClick  := FormTypeDblClick;
  FFormTypeList.OnClickCheck:= FormTypeCheckClick;

  { "+ Add rule for this class" -- see FBtnAddRule's field comment. Sits in the
    19px gained by shifting the two controls below it down by the same amount,
    same idiom Task 8 and Task 9 used for every row inserted into this panel. }
  FBtnAddRule:= TButton.Create(Self);
  FBtnAddRule.Parent:= FormTypesPanel;
  PlaceAt(FBtnAddRule, 6, 392, 288, 23);  // dl:ok magic-literal@0fbd, large-magic-number@0fbd -- Task 10; same unnamed-coordinate idiom as its siblings in this panel; REVIEWED 2026-12-25 IDEDPI28: a fixed place or size at 96 dpi
  FBtnAddRule.Caption:= '+ Add rule for this class';
  FBtnAddRule.Enabled:= False;
  FBtnAddRule.OnClick:= DoAddRuleForSelectedClass;

  { Rules list: relocated from TabRules into FormTypesPanel below the form types list.
    This consolidates the two redundant left lists into one form-types-driven view. }
  var LblRulesForType: TLabel:= TLabel.Create(Self);
  LblRulesForType.Parent:= FormTypesPanel;
  PlaceAt(LblRulesForType, 6, 417, 288, 15);  // dl:ok magic-literal@0554, large-magic-number@0554 -- Task 8, shifted +23 by Task 9, +19 by Task 10 for FBtnAddRule above; since the search box that used to sit here moved above the form-types list; REVIEWED 2026-12-25 IDEDPI28: a fixed place or size at 96 dpi
  LblRulesForType.Caption:= 'Rules for selected type:';

  FRules:= TListView.Create(Self);
  FRules.Parent:= FormTypesPanel;
  PlaceAt(FRules, 6, 440, 288, 202);  // dl:ok magic-literal@469b, large-magic-number@469b -- Task 9, shifted +19/-19 by Task 10 for FBtnAddRule above; top shifted, height reduced by the same amount so the panel's bottom edge is unchanged; REVIEWED 2026-12-25 IDEDPI28: a fixed place or size at 96 dpi
  FRules.Anchors  := [akLeft, akTop, akRight, akBottom];
  FRules.ViewStyle:= vsReport; FRules.ReadOnly     := True;
  FRules.RowSelect:= True    ; FRules.HideSelection:= False;
  { '%' retired 2026-09-20: RefreshRulesList can list a rule from a book that is
    not the one currently open (a cross-book entry, HeaderIndexFor -> -1), and a
    percentage computed against the WRONG book, or a bare 0 for one that was
    never computed at all, both read as "unfinished" when the rule may be
    complete. The file name is unambiguous regardless of which book is open. }
  FRules.Columns.Add.Caption:= 'To'  ; FRules.Columns[0].Width:= ScaleToFont(Self, 140);  // dl:ok large-magic-number@9940, multiple-statements-per-line@9940 -- REVIEWED 2026-12-25 IDEDPI28: a fixed place or size at 96 dpi, in an older line of the window
  // Widened from the retired '%' column's 40px so a file name is not clipped.
  var RulesFileColWidth: Integer:= 130;  // dl:ok magic-literal@075a, large-magic-number@075a -- Task 12; the literal IS the named constant's own initializer, but the rule does not special-case that
  FRules.Columns.Add.Caption:= 'File';
  FRules.Columns[1].Width  := ScaleToFont(Self, RulesFileColWidth);
  // Validation marks on the row's block ("2 err", "4 warn"); the messages are its
  // info tip. Session state, refreshed in place by RefreshRuleMarks.
  var RulesCheckColWidth: Integer:= 70;  // dl:ok magic-literal@1a00, large-magic-number@1a00 -- the literal IS the named width's own initializer, as RulesFileColWidth above
  FRules.Columns.Add.Caption:= 'Check';
  FRules.Columns[2].Width  := ScaleToFont(Self, RulesCheckColWidth);
  FRules.ShowHint  := True;
  FRules.OnInfoTip := RulesInfoTip;
  FRules.OnSelectItem:= RulesSelectItem;
  FRules.OnDblClick  := RulesDblClick;

  FormTypesPanel.Align:= alClient; // after its controls, see above

  TabRaw:= TTabSheet.Create(FTabs); TabRaw.PageControl:= FTabs;
  TabRaw.Caption:= 'Raw DSL (all directives)';
  FRaw:= TMemo.Create(Self);
  FRaw.Parent    := TabRaw; FRaw.Align   := alClient;
  FRaw.ScrollBars:= ssBoth; FRaw.WordWrap:= False;
  TDLTheme.ApplyCodeFont(FRaw.Font, FRaw.CurrentPPI);

  // --- Unit Rules tab: #use / #unuse / #useswap authoring + derive/check ---
  TabUnits:= TTabSheet.Create(FTabs); TabUnits.PageControl:= FTabs;
  TabUnits.Caption:= 'Unit Rules';
  FTabUnits:= TabUnits;
  FTabUnits.OnShow:= UnitsTabShow; // STARTUP: a deferred harvest is classified here
  BuildHarvestStrip(TabUnits);
  // The six authoring buttons that used to sit on a 64px panel here are now the
  // Uses Units menu; the tab keeps the list they act on.
  FUnitList:= TListView.Create(Self);
  FUnitList.Parent   := TabUnits; FUnitList.Align        := alClient;
  FUnitList.ViewStyle:= vsReport; FUnitList.ReadOnly     := True;
  FUnitList.RowSelect:= True    ; FUnitList.HideSelection:= False;
  FUnitList.Columns.Add.Caption:= 'Kind'  ; FUnitList.Columns[0].Width:= ScaleToFont(Self, 70);  // dl:ok large-magic-number@9cf6, multiple-statements-per-line@9cf6 -- REVIEWED 2026-12-25 IDEDPI28: a fixed place or size at 96 dpi, in an older line of the window
  FUnitList.Columns.Add.Caption:= 'Old'   ; FUnitList.Columns[1].Width:= ScaleToFont(Self, 110);  // dl:ok large-magic-number@6eaa, multiple-statements-per-line@6eaa -- REVIEWED 2026-12-25 IDEDPI28: a fixed place or size at 96 dpi, in an older line of the window
  FUnitList.Columns.Add.Caption:= 'New(s)'; FUnitList.Columns[2].Width:= ScaleToFont(Self, 150);  // dl:ok large-magic-number@0621, multiple-statements-per-line@0621 -- REVIEWED 2026-12-25 IDEDPI28: a fixed place or size at 96 dpi, in an older line of the window
  FUnitList.Columns.Add.Caption:= 'Flag'  ; FUnitList.Columns[3].Width:= ScaleToFont(Self, 90);  // dl:ok multiple-statements-per-line@b860 -- REVIEWED 2026-12-25 IDEDPI28: a fixed place or size at 96 dpi, in an older line of the window
  var LStatusCol: TListColumn:= FUnitList.Columns.Add;
  LStatusCol.Caption:= 'Status';
  LStatusCol.Width  := ScaleToFont(Self, UNIT_STATUS_COL_W);
  FUnitList.OnCustomDrawItem:= UnitListCustomDrawItem;
  FUnitList.OnKeyDown       := UnitListKeyDown;
  FUnitList.OnSelectItem    := UnitListSelectItem;
  FUnitList.MultiSelect     := True;

  // Right-click on a row: the row IS the Old unit, so Swap never asks for it.
  FUnitPopup:= TPopupMenu.Create(Self);
  FUnitPopup.OnPopup:= UnitPopupPopup;
  FMiSwap  := AddPopupItem(FUnitPopup, 'Swap with...'        , PopSwapClick        );
  FMiScope := AddPopupItem(FUnitPopup, 'Accept scope rename' , DoAcceptScopeRenames);
  FMiUnuse := AddPopupItem(FUnitPopup, 'Remove unit (#unuse)', DoAddUnuse          );
  AddPopupItem(FUnitPopup, 'Add unit (#use)...', DoAddUse);
  AddPopupItem(FUnitPopup, '-', nil);
  FMiDelete:= AddPopupItem(FUnitPopup, 'Delete'              , DoDeleteUnit        );
  FUnitList.PopupMenu:= FUnitPopup;

  // --- Convert tab: checked rule books x listed source units, in place ---
  FTabConvert:= TTabSheet.Create(FTabs);
  FTabConvert.PageControl:= FTabs;
  FTabConvert.Caption:= 'Convert';
  var LHost: TConvertHost;
  LHost.ExePath:= GEditorExe;
  // The engine's FIRST --db is its primary: the project DB leads, and the
  // copy of it inside EngineDbSet is dropped.
  LHost.GetDbs:= function: TArray<string>
    begin
      Result:= [GEditorProjectDb];
      for var LDb: string in EngineDbSet do
        if not SameText(LDb, GEditorProjectDb) then
          Result:= Result + [LDb];
    end;
  LHost.GetProjectDb:= function: string
    begin
      Result:= GEditorProjectDb;
    end;
  // The DB's OWN project file, never the Unit Rules Destination: the runner
  // runs `index --project` on it, and another project's file would re-scope
  // the editor's project DB. Destination only classifies harvested units.
  LHost.GetProjectFile:= function: string
    begin
      Result:= ProjectFileForDb(GEditorProjectDb);
    end;
  LHost.GetRulesFolder:= function: string
    begin
      Result:= RulesFolderNow;
    end;
  LHost.GetOpenBook:= function: string
    begin
      Result:= FFilePath;
    end;
  LHost.ConfirmOpenBookSaved:= function: Boolean
    begin
      Result:= ConfirmDiscard;
    end;
  LHost.FeedHarvest:= procedure(APaths: TArray<string>)
    var
      LErrs: TArray<string>;
    begin
      AddHarvest(HarvestFiles(APaths, LErrs), LErrs, 'Convert sources', False);
    end;
  LHost.GetCastLib:= function: string
    begin
      Result:= GEditorCastLib;
    end;
  LHost.SetStatus:= procedure(AText: string; AIsError: Boolean)
    begin
      if AIsError then
        SetError(AText)
      else
        SetStatus(AText);
    end;
  // A book saved mid-run changes the rules the run's LATER units get; Open and
  // New stay enabled -- the run captured its books, units and folders.
  LHost.RunStateChanged:= procedure(ARunning: Boolean)
    begin
      FMiFileSave.Enabled  := not ARunning;
      FMiFileSaveAs.Enabled:= not ARunning;
      FMiFileCurate.Enabled:= not ARunning;
      FMiReindex.Enabled   := not ARunning; // C17: the run reindexes through its own adapter
      // The run reindexed the project through its OWN adapter: a class this one
      // resolved before may now be declared elsewhere, or not at all.
      if not ARunning then
        FEngine.ClearResolveCache;
    end;
  // C8: the tab's inherited-instance check reindexed the project through ITS adapter
  // (the stale retry) -- the same staleness as after a run.
  LHost.ProjectReindexed:= procedure
    begin
      FEngine.ClearResolveCache;
    end;
  // C8: the inherited-instance check behind the same cancellable window as proptree;
  // FTreeLoads holds depth commits back while it runs (see FEngine.LongCallRunner).
  LHost.RunLongCall:= RunLongCallTracked;
  LHost.RunProbeCall:= RunProbeCallTracked; // R2: the capability probe asks instead of giving up at 15 s
  // Task 6: the lower-the-book offer before a run (ruling I5: never through LoadFile).
  LHost.LowerBook:= LowerBookForConvert;
  // Task 3: each finished run REPLACES the Work list (rows keyed by run id).
  LHost.WorkListReady:= procedure(ARun: TWorkRun)
    begin
      FWorkListTab.ShowRun(ARun);
    end;
  // A4 (D8 B): the engine's rule-level migrate-check verdicts as marks on the open book's lines.
  LHost.MigrateChecksReady:= procedure(ARows: TArray<TConvertRow>)
    begin
      if AddMigrateCheckMarks(FBook, MigrateChecksForBook(ARows, FFilePath)) > 0 then
      begin
        RefreshRuleMarks;
        FMembersPanel.ShowBlock(FBook, FActiveHdr);
      end;
    end;
  LHost.WorkListRefused:= procedure
    begin
      FWorkListTab.MarkLastRefused;
    end;
  // A2: the Qualify #convert dialog's picks edit the model of the row's book and leave it unsaved.
  LHost.QualifyBook:= function(ABook: string; APicks: TArray<TQualifyPick>): string
    var
      LOutcomes: TArray<TQualifyOutcome>;
      LSelected: Boolean;
      LActive  : TRuleNode;
    begin
      if not SameText(ABook, FFilePath) then
      begin
        if not ConfirmDiscard then
          Exit(QualifyNotSavedText);
        LoadFile(ABook);
        if not QualifyBookIsOpen(FFilePath, ABook) then
          Exit(QualifyBookMissingText(ABook));
      end;
      // D4: a `#use` pick inserts a unit node ahead of every #convert header and shifts their indexes,
      // so the active header is held by NODE across the call and re-found after it (InsertUnitNode's rule).
      LActive:= nil;
      if (FActiveHdr >= 0) and (FActiveHdr < FBook.Nodes.Count) then
        LActive:= FBook.Nodes[FActiveHdr];
      LOutcomes:= ApplyQualifyPicks(FBook, APicks);
      if LActive <> nil then
        FActiveHdr:= FBook.Nodes.IndexOf(LActive);
      RefreshRulesList;
      RefreshUnitList;
      SyncRawFromModel;
      LSelected:= False;
      for var LOut: TQualifyOutcome in LOutcomes do
        if LOut.Applied and (LOut.UseUnit = '') and not LSelected then
          for var k: Integer:= 0 to FRules.Items.Count - 1 do
            if Integer(FRules.Items[k].Data) = LOut.NodeIndex then
            begin
              FRules.ItemIndex:= k;
              FRules.Items[k].Selected:= True;
              LSelected:= True;
              Break;
            end;
      Result:= QualifyStatusText(ABook, LOutcomes);
    end;
  FConvertTab:= TConvertTab.Create(Self, LHost);
  FConvertTab.Parent:= FTabConvert;
  FConvertTab.Align := alClient;
  FTabConvert.OnShow:= ConvertTabShow;

  // --- Work list tab (Task 3): what the last run's converted code still uses ---
  FTabWorkList:= TTabSheet.Create(FTabs);
  FTabWorkList.PageControl:= FTabs;
  FTabWorkList.Caption:= 'Work list';
  FWorkListTab:= TWorkListTab.Create(Self,
    procedure(AText: string; AIsError: Boolean)
    begin
      if AIsError then
        SetError(AText)
      else
        SetStatus(AText);
    end);
  FWorkListTab.Parent:= FTabWorkList;
  FWorkListTab.Align := alClient;
  FTabWorkList.OnShow:= WorkListTabShow;

  // Classes is the default tab (OWNER AMENDMENT 2026-09-20) -- explicit rather
  // than relying on "index 0 happens to be first created", which TabRules.
  // Visible:= False used to make untrue for a sighted user even though it was
  // still technically page 0.
  FTabs.ActivePageIndex:= 0;

  Split1:= TSplitter.Create(Self);
  Split1.Parent:= Self; Split1.Align:= alLeft; Split1.Left:= LeftPanel.Width + 1;
  Split1.Width:= ScaleToFont(Self, 4);

  // --- right: 3-column grid (From | To-assigned | cast) + pool ---
  PoolPanel:= TPanel.Create(Self);
  PoolPanel.Parent:= Self;
  PlaceAt(PoolPanel, 0, 0, POOL_PANEL_W, SIDE_PANEL_H); // aligned after its controls, as FormTypesPanel
  PoolPanel.BevelOuter:= bvNone;

  // Auto-Match / Find in From / Only this type / Assign / Unassign all moved to
  // the Mapping menu; the pool keeps only its search box and list,
  // which is what the freed 140px of height goes to.
  var LblPool: TLabel:= TLabel.Create(Self);
  LblPool.Parent:= PoolPanel; PlaceAt(LblPool, 6, 8, 388, 15);  // dl:ok large-magic-number@c7ae, magic-literal@c7ae, multiple-statements-per-line@c7ae -- REVIEWED 2026-12-25 IDEDPI28: a fixed place or size at 96 dpi, in an older line of the window
  LblPool.Caption:= 'To (unassigned pool) -- search:';

  FPoolFind:= TEdit.Create(Self);
  FPoolFind.Parent:= PoolPanel; PlaceAt(FPoolFind, 6, 26, 388, 23);  // dl:ok large-magic-number@57d5, magic-literal@57d5, multiple-statements-per-line@57d5 -- REVIEWED 2026-12-25 IDEDPI28: a fixed place or size at 96 dpi, in an older line of the window
  FPoolFind.Anchors:= [akLeft, akTop, akRight];
  FPoolFind.OnChange:= PoolFilter;

  { The pool loses 148px at the bottom to the conversion catalog below it. Both
    are anchored to akBottom, so the GAP between them is what resizing preserves:
    the pool grows, the catalog keeps its height and stays pinned to the bottom.
    (An alBottom panel would NOT work here -- the pool is positioned by bounds +
    anchors, not Align, so it would slide underneath rather than make room.) }
  FPool:= TListBox.Create(Self);
  FPool.Parent:= PoolPanel; PlaceAt(FPool, 6, 56, 388, 438);  // dl:ok large-magic-number@9b31, magic-literal@9b31, multiple-statements-per-line@9b31 -- REVIEWED 2026-12-25 IDEDPI28: a fixed place or size at 96 dpi, in an older line of the window
  FPool.Anchors:= [akLeft, akTop, akRight, akBottom];
  FPool.OnClick:= PoolSelectionChanged;
  // Double-click a To leaf = Mapping > Assign. The three-part gesture (grid row +
  // pool leaf + menu item) is not discoverable: clicking the obvious thing did
  // nothing at all, because the grid carries no OnDblClick and the pool carried only
  // OnClick. DoAssign is a TNotifyEvent and already reports every precondition it
  // needs via SetStatus, so wiring it directly adds a shortcut without a second copy
  // of the rules -- and without changing what the menu item does.
  FPool.OnDblClick:= DoAssign;

  { --- conversion catalog: "what can the selected From property become?" ---
    Read-only and deliberately SMALL. Every other cast API answers the pair
    question (is From->To allowed) because its caller already knew both ends; a
    user picking a From row knows only one. Without this the answer is only
    discoverable by trying targets until one is not refused. }
  FLblConv:= TLabel.Create(Self);
  FLblConv.Parent:= PoolPanel; PlaceAt(FLblConv, 6, 502, 388, 15);  // dl:ok large-magic-number@1fa0, magic-literal@1fa0, multiple-statements-per-line@1fa0 -- REVIEWED 2026-12-25 IDEDPI28: a fixed place or size at 96 dpi, in an older line of the window
  FLblConv.Anchors:= [akLeft, akRight, akBottom];
  FLblConv.Caption:= 'Can convert to: (select a From row)';

  FConvList:= TListBox.Create(Self);
  FConvList.Parent:= PoolPanel; PlaceAt(FConvList, 6, 520, 388, 122);  // dl:ok large-magic-number@0f98, magic-literal@0f98, multiple-statements-per-line@0f98 -- REVIEWED 2026-12-25 IDEDPI28: a fixed place or size at 96 dpi, in an older line of the window
  FConvList.Anchors:= [akLeft, akRight, akBottom];
  FConvList.Hint:= 'Conversions available FROM the selected row''s type. '
    + 'Identity, scalar casts, and .castlib class/enum casts. Read-only -- '
    + 'pick the actual target in the pool above.';
  FConvList.ShowHint:= True;
  FConvHintBase:= FConvList.Hint;
  FConvList.OnClick:= ConvListClick;

  PoolPanel.Align:= alRight;

  Split2:= TSplitter.Create(Self);
  Split2.Parent:= Self; Split2.Align:= alRight; Split2.Width:= ScaleToFont(Self, 4);  // dl:ok multiple-statements-per-line@ff4a -- REVIEWED 2026-12-25 IDEDPI28: a fixed place or size at 96 dpi, in an older line of the window

  GridPanel:= TPanel.Create(Self);
  GridPanel.Parent:= Self; GridPanel.Align:= alClient; GridPanel.BevelOuter:= bvNone;

  // --- grid filter bar: narrow the mapping grid to rows matching a From and/or a
  //     To substring (AND when both are set). Sits above the grid, which stays
  //     alClient beneath it. See RefreshGrid / GridRowMatchesFilter. ---
  { 2.8: a flow panel, so that the groups go to a further row where the grid is narrow }
  var GridFilterPanel: TFlowPanel:= TFlowPanel.Create(Self);
  GridFilterPanel.Parent:= GridPanel; GridFilterPanel.Align:= alTop; GridFilterPanel.BevelOuter:= bvNone;  // dl:ok multiple-statements-per-line@801a -- the panel's one set-up line
  GridFilterPanel.AutoSize:= True;
  var FromGroup : TPanel:= NewFilterGroup(GridFilterPanel, 318);  // dl:ok large-magic-number@b76d, magic-literal@b76d -- width of the group at 96 dpi
  var ToGroup   : TPanel:= NewFilterGroup(GridFilterPanel, 300);  // dl:ok large-magic-number@7990, magic-literal@7990 -- width of the group at 96 dpi
  var CountGroup: TPanel:= NewFilterGroup(GridFilterPanel, 152);  // dl:ok large-magic-number@b31f, magic-literal@b31f -- width of the group at 96 dpi

  var LblGridFrom: TLabel:= TLabel.Create(Self);
  LblGridFrom.Parent:= FromGroup; PlaceAt(LblGridFrom, 6, 9, 66, 15);  // dl:ok large-magic-number@cef9, magic-literal@cef9, multiple-statements-per-line@cef9 -- REVIEWED 2026-12-25 IDEDPI28: a fixed place or size at 96 dpi, in an older line of the window
  LblGridFrom.Caption:= 'Find in From:';

  FGridFindFrom:= TEdit.Create(Self);
  FGridFindFrom.Parent:= FromGroup; PlaceAt(FGridFindFrom, 82, 6, 174, 23);  // dl:ok large-magic-number@30ba, magic-literal@30ba, multiple-statements-per-line@30ba -- REVIEWED 2026-12-25 IDEDPI28: a fixed place or size at 96 dpi, in an older line of the window
  FGridFindFrom.TextHint:= 'filter From column...';
  FGridFindFrom.Hint    := 'Show only grid rows whose From property contains this text (case-insensitive)';
  FGridFindFrom.ShowHint:= True;
  FGridFindFrom.OnChange:= GridFilterChange;

  var BtnClearGridFrom: TButton:= TButton.Create(Self);
  BtnClearGridFrom.Parent:= FromGroup; PlaceAt(BtnClearGridFrom, 260, 5, 50, 25);  // dl:ok large-magic-number@5718, magic-literal@5718, multiple-statements-per-line@5718 -- REVIEWED 2026-12-25 IDEDPI28: a fixed place or size at 96 dpi, in an older line of the window
  BtnClearGridFrom.Caption:= 'Clear'; BtnClearGridFrom.OnClick:= DoClearGridFindFrom;

  var LblGridTo: TLabel:= TLabel.Create(Self);
  LblGridTo.Parent:= ToGroup; PlaceAt(LblGridTo, 6, 9, 54, 15);  // dl:ok large-magic-number@5630, magic-literal@5630, multiple-statements-per-line@5630 -- REVIEWED 2026-12-25 IDEDPI28: a fixed place or size at 96 dpi, in an older line of the window
  LblGridTo.Caption:= 'Find in To:';

  FGridFindTo:= TEdit.Create(Self);
  FGridFindTo.Parent:= ToGroup; PlaceAt(FGridFindTo, 72, 6, 172, 23);  // dl:ok large-magic-number@8f06, magic-literal@8f06, multiple-statements-per-line@8f06 -- REVIEWED 2026-12-25 IDEDPI28: a fixed place or size at 96 dpi, in an older line of the window
  FGridFindTo.TextHint:= 'filter To column...';
  FGridFindTo.Hint    := 'Show only grid rows whose assigned To property contains this text (case-insensitive)';
  FGridFindTo.ShowHint:= True;
  FGridFindTo.OnChange:= GridFilterChange;

  var BtnClearGridTo: TButton:= TButton.Create(Self);
  BtnClearGridTo.Parent:= ToGroup; PlaceAt(BtnClearGridTo, 248, 5, 50, 25);  // dl:ok large-magic-number@c861, magic-literal@c861, multiple-statements-per-line@c861 -- REVIEWED 2026-12-25 IDEDPI28: a fixed place or size at 96 dpi, in an older line of the window
  BtnClearGridTo.Caption:= 'Clear'; BtnClearGridTo.OnClick:= DoClearGridFindTo;

  FLblGridMatch:= TLabel.Create(Self);
  FLblGridMatch.Parent:= CountGroup; PlaceAt(FLblGridMatch, 6, 9, 140, 15);  // dl:ok large-magic-number@d055, magic-literal@d055, multiple-statements-per-line@d055 -- REVIEWED 2026-12-25 IDEDPI28: a fixed place or size at 96 dpi, in an older line of the window
  FLblGridMatch.Caption:= '';

  // Examine / Clear marks moved to the Conversion menu; the second row
  // of this filter bar went with them.

  // A4: the Members list (#migrate lines of the block) under the grid.
  FMembersPanel:= TMembersPanel.Create(Self, MembersAdd, MembersEdit, MembersDelete);
  FMembersPanel.Parent:= GridPanel;
  FMembersPanel.Align := alBottom;
  FMembersPanel.Height:= ScaleToFont(Self, MEMBERS_PANEL_H);
  FMembersPanel.SetEngineOk(FMigrateOk);

  FGrid:= TStringGrid.Create(Self);
  FGrid.Parent:= GridPanel; FGrid.Align:= alClient;
  // RowCount must stay > FixedRows: start at 2 (header + one blank data row).
  FGrid.ColCount:= GRID_COL_COUNT;
  FGrid.RowCount:= 2;
  FGrid.FixedRows:= 1;
  FGrid.FixedCols:= 0;
  // goColSizing: the user can drag column borders to widen From/To to taste.
  FGrid.Options:= FGrid.Options + [goRowSelect, goVertLine, goHorzLine, goColSizing];
  FGrid.DefaultRowHeight:= ScaleToFont(Self, 20);  // dl:ok magic-literal@db7e -- REVIEWED 2026-12-25 IDEDPI28: a fixed place or size at 96 dpi
  FGrid.Cells[0, 0]:= 'From property (: type)';
  FGrid.Cells[1, 0]:= 'To (assigned)';
  FGrid.Cells[2, 0]:= 'cast';
  FGrid.ColWidths[0]:= ScaleToFont(Self, 330); FGrid.ColWidths[1]:= ScaleToFont(Self, 330); FGrid.ColWidths[2]:= ScaleToFont(Self, 110);  // dl:ok large-magic-number@cc5c, magic-literal@cc5c, multiple-statements-per-line@cc5c -- REVIEWED 2026-12-25 IDEDPI28: a fixed place or size at 96 dpi, in an older line of the window
  FGrid.Cells[GRID_GLYPH_COL, 0]:= 'Glyph';
  FGrid.ColWidths[GRID_GLYPH_COL]:= FGrid.ColWidths[GRID_CAST_COL] * 2;
  // Hand painting entirely to GridDrawCell (header, selection and Examine's green
  // marking all go through it) -- required for OnDrawCell to own the cell colour.
  FGrid.DefaultDrawing:= False;
  FGrid.OnDrawCell    := GridDrawCell;
  FGrid.OnMouseMove   := GridMouseMove; // hint = validation messages on the row's #link
  FGrid.ShowHint      := True;
  FGrid.OnSelectCell  := GridSelectCell; // re-gates the menu as the row moves

  // Needs both FGrid and FPool, so it goes after the grid, not next to the pool.
  BuildTypePopup;

  // TLabel is a TGraphicControl, so no style hook reaches it: with Transparent
  // False it fills its own rectangle with Color, which ParentColor resolves to the
  // panel's *property* (clBtnFace, light) no matter how darkly the style PAINTS
  // that panel -- while the caption itself is styled light. Result under the dark
  // style: white text on a white box. Transparent drops the fill, leaving styled
  // text over the styled parent. Applied in one sweep so later labels inherit it.
  for var i:= 0 to ComponentCount - 1 do
    if Components[i] is TLabel then
      TLabel(Components[i]).Transparent:= True;

  // Nothing is selected yet: start the selection-dependent actions disabled
  // rather than enabled-and-complaining.
  UpdateMenuEnabled;
end; // procedure

{ Re-assert FLblStatus's font for the current message kind. FLblStatus opts out of
  seFont (so SetError's red survives a style), which also means the style will never
  refresh it -- hence this is called on every message AND from ApplyTheme, or a
  status set under dark would keep its pale text after a switch to light. }
procedure TConvRulesForm.RefreshStatusColor;
begin
  if FLblStatus = nil then
    Exit;
  if FStatusIsError then
  begin
    FLblStatus.Font.Color:= TDLTheme.Semantic(dscError);
    FLblStatus.Font.Style:= [fsBold];
  end
  else
  begin
    FLblStatus.Font.Color:= StyleServices.GetSystemColor(clWindowText);
    FLblStatus.Font.Style:= [];
  end;
end; // procedure

procedure TConvRulesForm.SetStatus(const S: string);
begin
  FStatusIsError:= False;
  RefreshStatusColor;
  ShowStatusText(S);
  if FStatusBar <> nil then
    FStatusBar.SimpleText:= S;
end;

procedure TConvRulesForm.ShowStatusText(const S: string);
begin
  FLblStatus.Caption:= S;
  FLblStatus.Hint   := S;
  FitStatusLine;
end; // procedure

function TConvRulesForm.NewFilterGroup(pBar: TFlowPanel; pWidth: Integer): TPanel;
const
  ROW_HEIGHT = 36;
begin
  Result:= TPanel.Create(Self);
  Result.Parent:= pBar;
  Result.BevelOuter:= bvNone;
  Result.SetBounds(0, 0, ScaleToFont(Self, pWidth), ScaleToFont(Self, ROW_HEIGHT));
end;

procedure TConvRulesForm.FitStatusLine;
var
  LRect : TRect  ;
  LRowH : Integer;
  LDelta: Integer;
  LCtl  : TControl;
begin
  if (FLblStatus = nil) or (FPanelTop = nil) then
    Exit;
  FLblStatus.Width:= FPanelTop.ClientWidth - 2 * FLblStatus.Left;
  Canvas.Font.Assign(FLblStatus.Font);
  LRowH:= Canvas.TextHeight('Wg');
  LRect:= Rect(0, 0, FLblStatus.Width, 0);
  if FLblStatus.Caption <> '' then
    DrawText(Canvas.Handle, PChar(FLblStatus.Caption), -1, LRect, DT_CALCRECT or DT_WORDBREAK);
  LDelta:= StatusRows(LRect.Height, LRowH, STATUS_MAX_ROWS) * LRowH - FLblStatus.Height;
  if LDelta = 0 then
    Exit;
  FPanelTop.DisableAlign;
  try
    for var I: Integer:= 0 to FPanelTop.ControlCount - 1 do
    begin
      LCtl:= FPanelTop.Controls[I];
      if (LCtl <> FLblStatus) and (LCtl.Top > FLblStatus.Top) then
        LCtl.Top:= LCtl.Top + LDelta;
    end;
    FLblStatus.Height:= FLblStatus.Height + LDelta;
    FPanelTop.Height := FPanelTop.Height + LDelta;
  finally
    FPanelTop.EnableAlign;
  end; // try
end; // procedure

procedure TConvRulesForm.PanelTopResize(Sender: TObject);
begin
  FitStatusLine;
end; // procedure

{ Show a message in RED bold -- for blocked assignments and errors. }
procedure TConvRulesForm.SetError(const S: string);
begin
  FStatusIsError:= True;
  RefreshStatusColor;
  ShowStatusText(S);
  // The status bar has no per-message colour in SimplePanel mode; prefix so an
  // error still reads as one at the bottom of the form.
  if FStatusBar <> nil then
    FStatusBar.SimpleText:= '[!] ' + S;
end;

procedure TConvRulesForm.SetStatusAfterCancel(const S: string);
begin
  if FLastLoadCancelled and (FCancelStatus <> '') and string(FLblStatus.Caption).StartsWith(FCancelStatus) then
    SetStatus(FCancelStatus + '  ' + S)
  else
    SetStatus(S);
end;

{ Resolve a leaf's declared type from a proptree ('' if not found). }
function TConvRulesForm.LeafType(const ATree: TProptree; const APath: string): string;
var
  L: TPropLeaf;
begin
  Result:= '';
  for L in ATree.Leaves do
    if SameText(L.Path, APath) then
      Exit(L.TypeName);
end;

{ Whether a leaf is a writable assignment target. Defaults True when the leaf is not
  found or the engine is proptree/1 (IsWritable defaults True) -- never block on
  missing data. }
function TConvRulesForm.LeafWritable(const ATree: TProptree; const APath: string): Boolean;
var
  L: TPropLeaf;
begin
  Result:= True;
  for L in ATree.Leaves do
    if SameText(L.Path, APath) then
      Exit(L.IsWritable);
end;

{ The library class-cast name bridging AFromType -> AToType, or '' if none. }
function TConvRulesForm.ClassCastName(const AFromType, AToType: string): string;
begin
  Result:= ClassCastFor(FCastDefs, AFromType, AToType);
end;

{ Castable when the scalar classifier allows it OR a library class cast bridges it. }
function TConvRulesForm.CanCast(const AFromType, AToType: string): Boolean;
begin
  Result:= IsCastable(AFromType, AToType) or (ClassCastName(AFromType, AToType) <> '');
end;

{ Load the FROM and TO class pickers, once. They are deliberately DIFFERENT sets:

    FROM = all TComponent descendants of the FROM platform's library (default
           Win64) -- the source app has visual controls AND non-visual components
           (BDE TTable, datasets) plus legacy Orpheus TOvc* controls. A
           TControl-only filter (the v1 behaviour) hid all three; TComponent is
           the right superset, since every convertible source component descends
           from it. The default was Win32+Win64 as a "safety net" for components
           indexed under only one platform. Measured 2026-07-29, that net is
           empty: Win64 alone yields the same 6180 names as the union (Win32
           alone yields 3, all of them already in Win64), and TOvcTable is in
           Win64. Pick 'Both' in the FROM combo if a future library split
           reintroduces platform-only components.

    TO   = TControl descendants of the TARGET platform's library only (Win64) --
           conversions target visual controls on the platform being migrated to.

  Falls back to a tiny built-in set if either query yields nothing so the New
  Conversion flow always works. }
{ Each side's DB set = its platform's library index + the shared project DB
  (additive, so project-declared component types still resolve). }
function TConvRulesForm.FromDbSet: TArray<string>;
begin
  Result:= LibDbsFor(FFromPlatform, GEditorLibDir) + [GEditorProjectDb];
end;

function TConvRulesForm.ToDbSet: TArray<string>;
begin
  Result:= LibDbsFor(FToPlatform, GEditorLibDir) + [GEditorProjectDb];
end;

{ The engine's default DB set (proptree/scaffold/validate/qname-resolve) must
  resolve BOTH sides' types + project units -- the deduped union of both sides. }
function TConvRulesForm.EngineDbSet: TArray<string>;
var
  seen: TDictionary<string, Boolean>;
  src : string                      ;
  db  : string                      ;
  arr : TArray<string>              ;
begin
  Result:= [];
  seen:= TDictionary<string, Boolean>.Create;
  try
    for src in ['from', 'to'] do
    begin
      if src = 'from' then
        arr:= FromDbSet
      else
        arr:= ToDbSet;
      for db in arr do
        if not seen.ContainsKey(LowerCase(db)) then
        begin
          seen.Add(LowerCase(db), True);
          Result:= Result + [db];
        end;
    end; // for
  finally
    seen.Free;
  end; // try
end; // function

{ A platform dropdown changed: recompute both sides' platforms from the combos,
  update the engine's default DB set, clear the class caches, and reload the
  pickers so they now list the newly-selected platforms' types. }
procedure TConvRulesForm.PlatformChanged(Sender: TObject);
begin
  FFromPlatform:= TConvPlatform(FCbFromPlat.ItemIndex);
  FToPlatform  := TConvPlatform(FCbToPlat  .ItemIndex);
  // The dropdowns are the session's one source of truth for the platforms: the
  // globals the .dpr seeded at start-up follow them, so anything that reads
  // GEditorToPlatform sees the platform on screen, not the command line's.
  GEditorFromPlatform:= FFromPlatform;
  GEditorToPlatform  := FToPlatform;
  if FLblDestPlat <> nil then
    FLblDestPlat.Caption:= DestPlatformLabel(FToPlatform);
  FEngine.SetDbs(EngineDbSet);
  // Force LoadAllClasses to re-query (its guard exits when both caches are set).
  FFromClasses:= [];
  FToClasses  := [];
  FCbFrom.Items.Clear;
  FCbTo  .Items.Clear;
  Screen.Cursor:= crHourGlass;
  try
    var LClassesOk: Boolean:= LoadAllClasses;
    var LNote: string:= '';
    var LWarn: Boolean:= not LClassesOk;
    if not LClassesOk then
      LNote:= ' Class lists NOT loaded (cancelled); pick a class to load them again.';
    if Length(FHarvest) > 0 then
    begin
      ReclassifyHarvest; // rebuilds the resolver for the new TO platform
      // How a destination or classification failure reaches the user on this path.
      LNote:= FDestNote;
      LWarn:= FDestWarn;
    end;
    var LMsg: string:= Format(
        'Platforms: FROM=%s TO=%s -- %d source + %d target classes.%s', [PlatformToStr(FFromPlatform), PlatformToStr(FToPlatform), Length(FFromClasses), Length(FToClasses), LNote]);
    // A degraded classification must not look like a clean answer (spec 7, ruling R8).
    if LWarn then
      SetError(LMsg)
    else
      SetStatus(LMsg);
  finally
    Screen.Cursor:= crDefault;
  end;
end; // procedure

function TConvRulesForm.LoadAllClasses: Boolean;
var
  FromNames: TArray<string>;
  ToNames  : TArray<string>;
  Err      : string        ;
  ToErr    : string        ;
  FromOk   : Boolean       ;
  ToOk     : Boolean       ;
begin
  Result:= True;
  if (Length(FFromClasses) > 0) and (Length(FToClasses) > 0) then Exit; // already loaded
  // A load reached from inside the progress window's own message pump: the load in
  // progress answers it (the caller sees the lists as they are now).
  if FClassesLoading then
    Exit(False);

  // LIBDESC: the two library-wide ListDescendantsOf calls run behind the progress
  // window (the editor keeps answering, Cancel works). The worker touches no VCL and
  // writes only these locals; DB sets are read here, on the main thread.
  var LFromDbs: TArray<string>:= FromDbSet;
  var LToDbs  : TArray<string>:= ToDbSet;
  FClassesLoading:= True;
  try
    var LGuard: IInterface:= HourGlass; // dl:ok write-only-local@8f1f -- REVIEWED 2026-10-27 RAII cursor guard: held for its Release side effect at scope exit (HourGlass), never read
    var LDone: Boolean:= FEngine.RunInLongCall('Loading the From / To class lists',
      procedure
      begin
        // FROM: TComponent descendants of the FROM platform's library (+ project).
        FromOk:= FEngine.ListDescendantsOf('TComponent', LFromDbs, FromNames, Err) and (Length(FromNames) > 0);
        // TO: TControl descendants of the TO platform's library (+ project).
        ToOk  := FEngine.ListDescendantsOf('TControl', LToDbs, ToNames, ToErr) and (Length(ToNames) > 0);
      end);
    if not LDone then
    begin
      // Cancelled: keep the previous (empty) state, never a partial set; the next need asks again.
      SetError(ClassListsCancelledText);
      Exit(False);
    end;
  finally
    FClassesLoading:= False;
  end;
  if not FromOk then
    FromNames:= ['TEdit', 'TMemo', 'TButton', 'TLabel', 'TCheckBox', 'TcxTextEdit', 'TOvcTable', 'TTable'];
  FFromClasses:= FromNames;
  if not ToOk then
    ToNames:= ['TEdit', 'TMemo', 'TButton', 'TLabel', 'TCheckBox', 'TcxTextEdit', 'TcxGrid'];
  FToClasses:= ToNames;

  FCbFrom.Items.BeginUpdate; FCbTo.Items.BeginUpdate;
  try
    FCbFrom.Items.Clear; FCbTo.Items.Clear;
    for var N in FFromClasses do
      FCbFrom.Items.Add(N);
    for var N in FToClasses do
      FCbTo.Items.Add(N);
  finally
    FCbFrom.Items.EndUpdate; FCbTo.Items.EndUpdate;
  end;
end; // procedure

{ Lazy-load the class list the first time a picker is dropped down (enumerating
  every indexed class is slow, so we defer it until actually needed). }
procedure TConvRulesForm.CbLoadClasses(Sender: TObject);
begin
  if (Length(FFromClasses) > 0) and (Length(FToClasses) > 0) then
    Exit;
  Screen.Cursor:= crHourGlass;
  SetStatus('Loading classes from the Library scan (first time only)...');
  try
    Application.ProcessMessages;
    if LoadAllClasses then
      SetStatus(Format('%d source (From) + %d target (To) classes available. Type to filter.', [Length(FFromClasses), Length(FToClasses)]));
  finally
    Screen.Cursor:= crDefault;
  end;
end; // procedure

{ Lazy-load the project unit list the first time the From-Unit picker drops. }
procedure TConvRulesForm.CbLoadUnits(Sender: TObject);
var
  Units: TArray<string>;
  Err  : string        ;
begin
  if FUnitsLoaded then
    Exit;
  Screen.Cursor:= crHourGlass;
  SetStatus('Loading project units (first time only)...');
  try
    Application.ProcessMessages;
    if FEngine.ListProjectUnits(Units, Err) then
    begin
      // Browsed (non-project) paths must SURVIVE this load. The user can press
      // Browse... before ever opening the drop-down, and this runs on the first
      // drop-down -- so a plain Clear would silently discard the browsed unit and
      // leave the box showing a name "Fill From-classes" can no longer resolve.
      // A project unit is a bare unit name; a browsed one is a full path, which
      // is what tells them apart.
      var Browsed: TStringList:= TStringList.Create;
      try
        for var i:= 0 to FCbUnit.Items.Count - 1 do
          if TPath.IsPathRooted(FCbUnit.Items[i]) then
            Browsed.Add(FCbUnit.Items[i]);
        var KeepText: string:= FCbUnit.Text;
        FCbUnit.Items.BeginUpdate;
        try
          FCbUnit.Items.Clear;
          for var U in Units do
            FCbUnit.Items.Add(U);
          for var B in Browsed do
            FCbUnit.Items.Add(B);
        finally
          FCbUnit.Items.EndUpdate;
        end;
        FCbUnit.Text:= KeepText;
      finally
        Browsed.Free;
      end; // try
      FUnitsLoaded:= True;
      SetStatus(Format('%d project units available.', [Length(Units)]));
    end // if
    else
      SetError('Could not list project units: ' + Err);
  finally
    Screen.Cursor:= crDefault;
  end; // try
end; // procedure

{ Fill the class list for the picked unit: the .dfm component classes already in
  FFormTypeRows, UNIONED with the classes the unit declares.

  The declared half comes from the engine's `outline`, not from a text scan: a
  text scan cannot read comments or conditionals, and the scan this replaces
  (ScanClassesDeclared) is kept only as the fallback below. When the engine
  cannot answer we say so -- a silently short class list is exactly the failure
  this feature exists to remove.

  MERGES, never overwrites. Before 2026-09-20 this routine rebuilt FFormTypeRows
  from the text scan alone, so choosing a unit replaced its form's component
  classes with the two or three classes the .pas happens to declare.

  The status-line branching (indexed-now / already-answered / failed) is
  ConvRules.FormTypes.DescribeOutlineOutcome, a PURE function with its own
  tests -- moved there because this unit is outside the tests project's
  compile closure and the branching would otherwise have zero coverage. }
function TConvRulesForm.HarvestUnitClasses(const AUnitText, APasPath: string): string;
var
  Classes  : TArray<string>;
  Indexed  : Boolean       ;
  Err      : string        ;
  Guard    : IInterface    ;  // dl:ok write-only-local@b3f5 -- RAII cursor guard: held for its Release side effect at scope exit (HourGlass), never read, same idiom as LGuard elsewhere in this unit
  OutlineOK: Boolean       ;
  DfmPath  : string        ;
begin
  Result:= '';
  Guard := HourGlass;
  SetStatus(Format('Reading the classes of %s ...', [ExtractFileName(APasPath)]));
  Application.ProcessMessages;

  // A pick of a DIFFERENT unit starts a fresh list rather than merging into
  // whatever a previous pick (or Open form/Examine) left behind -- otherwise
  // the row count and the rows themselves silently mix two forms into one
  // (finding 3, 2026-09-20 review). Re-picking the SAME unit still merges, as
  // before -- the sibling .dfm is only (re-)scanned on the reset branch, since
  // a re-pick's scan would just reproduce what is already in FFormTypeRows.
  if not SameText(ExtractFileName(APasPath), ExtractFileName(FHarvestedUnitPath)) then
  begin
    FFormTypeRows:= nil;
    DfmPath:= ChangeFileExt(APasPath, '.dfm');
    if TFile.Exists(DfmPath) then
      try
        FFormTypeRows:= ScanDfmTypes(TSourceFile.ReadAllText(DfmPath));
      except
        on E: Exception do
          Result:= Format(' (.dfm unreadable: %s)', [E.Message]);
      end;
  end;
  FHarvestedUnitPath:= APasPath;

  OutlineOK:= FEngine.OutlineClasses(APasPath, Classes, Indexed, Err);
  if not OutlineOK then
    Classes:= ScanClassesDeclared(AUnitText);
  Result:= Result + DescribeOutlineOutcome(OutlineOK, Indexed, ExtractFileName(APasPath), Err);

  // R1.1's union ("origin, dfm first") is now delivered by the pick itself --
  // .dfm rows (if any, from the reset branch above) lead, MergeClassRows folds
  // the .pas outline in on top, same as the pre-existing merge-into-current
  // behaviour for a same-unit re-pick.
  FFormTypeRows:= MergeClassRows(FFormTypeRows, Classes);
  ApplySkipMarks;
  RefreshFormTypes;
end; // function

procedure TConvRulesForm.LoadSkipList;
var
  P      : string  ;
  Pending: TSkipList;
begin
  // Marks may already exist in memory -- ticked (via SetSkipped / SaveSkipList)
  // before any rules folder was known, e.g. "Open form"/Browse with no book
  // open yet. A bare reset here would discard them the moment the folder
  // became known; MergePendingMarks keeps both sides instead (finding 2,
  // 2026-09-20 whole-branch review).
  Pending:= FSkipList;
  FSkipList:= Default(TSkipList);
  P        := SkipFilePath(FRulesFolder);
  // A failed read must not let RescanRulesFolder flush memory over the file
  // (fix wave, Minor 3): the read failing tells us nothing about the file's
  // actual content, so writing our (possibly stale) in-memory copy over it
  // could destroy whatever is really there.
  FLastSkipLoadFailed:= False;
  if (P = '') or not TFile.Exists(P) then
  begin
    FSkipList:= Pending; // no file yet: the pending marks ARE the current list
    Exit;
  end;
  try
    FSkipList:= MergePendingMarks(ParseSkipList(TSourceFile.ReadAllText(P)), Pending);
  except
    on E: Exception do
    begin
      SetError(Format('Could not read %s (%s) -- marks are not loaded this session.', [ExtractFileName(P), E.Message]));
      FSkipList:= Pending; // read failed: keep whatever was already in memory
      FLastSkipLoadFailed:= True;
    end;
  end;
end; // procedure

procedure TConvRulesForm.ApplySkipMarks;
begin
  FFormTypeRows:= StampSkipMarks(FFormTypeRows, FSkipList);
end; // procedure

procedure TConvRulesForm.SaveSkipList;
var
  P  : string;
  Tmp: string;
begin
  FSkipList:= SkipListFromRows(FSkipList, FFormTypeRows);
  // Memory now holds a mark/filter change not yet confirmed on disk -- the
  // dirty flag RescanRulesFolder's flush gate reads (fix wave, Minor 3). Set
  // even when P = '' below and this call returns without writing: that is
  // exactly "ticked before any rules folder was known", the case the flush
  // gate exists to catch once the folder becomes known.
  FSkipMarksDirty:= True;
  P:= SkipFilePath(FRulesFolder);
  if P = '' then
    Exit;
  // Write-then-replace (A6, 2026-09-20 whole-branch review, Minor 15): a plain
  // WriteAllText truncates P immediately, so a crash mid-write left a corrupt or
  // empty skip file with no way back -- rule books get a .bak, this file got
  // nothing. Tmp is written whole and MoveFileEx only then swaps it in with one
  // atomic rename; P is never observed half-written. Encoding (ASCII, CRLF via
  // EmitSkipList) is unchanged.
  Tmp:= P + '.tmp';
  try
    TFile.WriteAllText(Tmp, EmitSkipList(FSkipList), TEncoding.ASCII);
    if not MoveFileEx(PChar(Tmp), PChar(P), MOVEFILE_REPLACE_EXISTING) then
      RaiseLastOSError;
    FSkipMarksDirty:= False; // written to disk successfully
  except
    on E: Exception do
    begin
      // Minor 5: MoveFileEx failing (or WriteAllText itself) can leave Tmp
      // behind beside the real skip file -- DeleteFile is a no-op, not an
      // exception, when Tmp was never created.
      DeleteFile(PChar(Tmp));
      SetError(Format('Could not save %s (%s) -- your marks are only in this session.', [ExtractFileName(P), E.Message]));
    end;
  end;
end; // procedure

procedure TConvRulesForm.ApplyNamedFilterClick(Sender: TObject);
var
  Pats  : TArray<string>;
  DeclU : TArray<string>;
  Hits  : Integer       ;
  F     : TNamedFilter  ;
  i     : Integer       ;
  Misses: Integer       ;
  Guard : IInterface    ;  // dl:ok write-only-local@b3f5 -- Task 9; RAII cursor guard held for its Release side effect at scope exit (HourGlass), never read, same idiom as HarvestUnitClasses' own Guard local
begin
  Pats:= FFilterMemo.Lines.ToStringArray;
  if (Length(Pats) = 0) and not FChkStdCtrls.Checked then
  begin
    SetStatus('Nothing to match: type a pattern, or tick the standard-controls box.');
    Exit;
  end;

  Guard:= HourGlass;
  SetLength(DeclU, Length(FFormTypeRows));
  if FChkStdCtrls.Checked then
  begin
    // The estimate is against the COLD-CACHE count, not every row (A11,
    // 2026-09-20 whole-branch review): a row DeclaringUnitCached already
    // resolved this session costs nothing on a repeat Apply, so quoting the
    // total row count over-estimates every time but the first.
    Misses:= 0;
    for i:= 0 to High(FFormTypeRows) do
      if (FDeclUnits = nil) or not FDeclUnits.ContainsKey(UpperCase(FFormTypeRows[i].TypeName)) then
        Inc(Misses);
    SetStatus(Format('Resolving declaring units for %d type(s) (~%d s) ...', [Misses, Round(Misses * DECLARING_UNIT_RESOLVE_SECS)]));
    Application.ProcessMessages;
    for i:= 0 to High(FFormTypeRows) do
      DeclU[i]:= DeclaringUnitCached(FFormTypeRows[i].TypeName);
  end;

  FFormTypeRows:= ApplyNamedFilterToRows(FFormTypeRows, Pats, DeclU, FChkStdCtrls.Checked, Hits, FFilterError);

  // Remember the filter by name so a future session could re-apply it.
  // SetNamedFilter REPLACES an existing filter of the same name (Apply pressed
  // twice on one name leaves one record, not two) and drops blank memo lines
  // from Patterns (A3, 2026-09-20 whole-branch review, Minor 10).
  F                := Default(TNamedFilter);
  F.Name           := Trim(FFilterName.Text);
  F.Patterns       := Pats;
  F.IncludeStandard:= FChkStdCtrls.Checked;
  if F.Name <> '' then
    FSkipList:= SetNamedFilter(FSkipList, F);

  SaveSkipList;
  RefreshFormTypes;
  if FFilterError <> '' then
    SetError('Pattern error -- ' + FFilterError)
  else
    SetStatus(Format('Marked %d more class(es) as "do not convert".', [Hits]));
end; // procedure

{ Read from the FILE, never from the index. A browsed unit is in no index by
  definition, and so is any form its .dproj does not list -- which on this corpus
  includes VARINSP, the form this work targets. The engine's `uses-report` answers
  such a unit with zero rows and exit 0: an empty list that reads as "uses nothing"
  rather than as "not indexed". Measured 2026-09-16.

  A failure is NOTED in the result, not swallowed and not fatal: the unit list is a
  convenience and must not stop the caller, but a silently empty tab is the thing
  this whole feature exists to avoid. }
function TConvRulesForm.HarvestUnitFile(const AUnitName: string): string;
var
  PasPath: string;
  Txt    : string;
begin
  Result := '';
  PasPath:= AUnitName;
  if not TPath.IsPathRooted(PasPath) then
    PasPath:= FEngine.ResolveUnitFile(AUnitName);
  if SameText(ExtractFileExt(PasPath), '.dfm') then
    PasPath:= ChangeFileExt(PasPath, '.pas');
  if (PasPath = '') or not TFile.Exists(PasPath) then
    Exit(Format(' Unit list unavailable: no .pas resolved for %s.', [AUnitName]));

  Txt:= '';
  try
    Txt:= TSourceFile.ReadAllText(PasPath);
  except
    on E: Exception do
      Result:= Format(' Unit list unavailable: %s could not be read (%s).', [ExtractFileName(PasPath), E.Message]);
  end;
  if Txt <> '' then
  begin
    HarvestUsedUnits([Txt]);
    Result:= Result + HarvestUnitClasses(Txt, PasPath);
  end;
end; // function

procedure TConvRulesForm.CbUnitSelected(Sender: TObject);
var
  UnitName: string;
  UsesNote: string;
begin
  UnitName:= Trim(FCbUnit.Text);
  if UnitName = '' then
    Exit;
  UsesNote:= HarvestUnitFile(UnitName);
  SetStatus(Format('From Unit: %s -- %d used unit(s) on the Unit Rules tab; ' + '"Fill From-classes" adds its form components.%s',
    [ExtractFileName(UnitName), Length(FUnitCandidates), UsesNote]));
end; // procedure

{ "Fill From-classes": read the chosen unit's .dfm components and add one FROM-ONLY
  conversion row per distinct component CLASS to the rules library (To unassigned).
  These are CLASSES, not properties, so they go in the rules list -- NOT the grid's
  property column. Selecting a From-only row shows that class's flattened property
  list; assigning a To class then auto-matches. A row with no To (and no links) is
  scratch: SaveComplete drops it, so nothing is written until the user picks a To.
  Existing From classes are skipped (no duplicates). Best-effort: a non-form unit
  (no .dfm) adds nothing.
  (A11, 2026-09-20 whole-branch review: moved here from above HarvestUnitFile,
  the routine it actually described -- this is DoLoadUnit's own behaviour.) }
procedure TConvRulesForm.DoLoadUnit(Sender: TObject);
var
  UnitName: string        ;
  Types   : TArray<string>;
  Err     : string        ;
  existing: TStringList   ;
  H       : Integer       ;
  added   : Integer       ;
  firstNew: Integer       ;
  UsesNote: string        ;
begin
  UnitName:= Trim(FCbUnit.Text);
  if UnitName = '' then
  begin
    SetError('Pick a unit first -- a project unit from the drop-down, or Browse... ' + 'for one outside the project.');
    Exit;
  end;

  // The unit's own text (uses clauses -> Unit Rules tab, declared classes -> left
  // list) is harvested by HarvestUnitFile, which every unit-picking path shares.
  // Re-run here rather than trusted from the pick: the box is a free-text combo, so
  // what it holds now may not be what was last picked.
  UsesNote:= HarvestUnitFile(UnitName);

  Screen.Cursor:= crHourGlass;
  try
    Application.ProcessMessages;
    // Reads the unit's .dfm and lists the components the designer placed on the
    // form. Not filtered by the picker class set -- legacy components (Orpheus/
    // Raize/DevExpress) are listed even when their ancestry is unresolved.
    if not FEngine.ListControlTypesInUnit(UnitName, nil, Types, Err) then
    begin
      SetError('Could not read unit ' + UnitName + ': ' + Err);
      Exit;
    end;
    if Length(Types) = 0 then
    begin
      { Not a dead end any more: a non-form unit still has uses clauses, and they are
        already on the Unit Rules tab by the time this fires. }
      SetError(Format('No form components found in %s. It may be a non-form unit ' + '(no .dfm), or not indexed. Use the From/To pickers instead. ' + 'Its used units are listed on the Unit Rules tab.%s', [UnitName, UsesNote]));
      Exit;
    end;

    // Skip classes already present as a From in the rules library.
    existing:= TStringList.Create;
    try
      existing.CaseSensitive:= False;
      for H in FBook.ConvertHeaders do
        existing.Add(FBook.Nodes[H].FromType);

      added:= 0; firstNew:= -1;
      for var C in Types do
      begin
        if existing.IndexOf(C) >= 0 then
          Continue;
        if FBook.Nodes.Count > 0 then
        begin
          var Blank: TRuleNode:= TRuleNode.Create;
          Blank.Kind:= rnkBlank; Blank.Raw:= '';
          FBook.Add(Blank);
        end;
        var Hdr: TRuleNode:= TRuleNode.Create;
        Hdr.Kind    := rnkConvert;
        Hdr.FromType:= C;
        Hdr.ToType  := ''; // From-only -- user assigns a To next
        Hdr.Dirty   := True;
        FBook.Add(Hdr);
        if firstNew < 0 then
          firstNew:= FBook.Nodes.Count - 1;
        Inc(added);
        existing.Add(C);
      end; // for
    finally
      existing.Free;
    end; // try

    RefreshRulesList;
    SyncRawFromModel;
    // Select the first newly-added From-only rule so its property list loads.
    if firstNew >= 0 then
      for var k:= 0 to FRules.Items.Count - 1 do
        if Integer(FRules.Items[k].Data) = firstNew then
        begin
          FRules.ItemIndex:= k;
          FRules.Items[k].Selected:= True;
          Break;
        end;

    if added = 0 then
      SetStatus(Format('All %d component class(es) from %s are already in the rules ' + 'library. %d used unit(s) on the Unit Rules tab.%s', [Length(Types), UnitName, Length(FUnitCandidates), UsesNote]))
    else
      SetStatus(Format('Added %d From-only conversion(s) from %s. Pick a To class for ' + 'each you want to convert -- its properties auto-match. ' + '%d used unit(s) on the Unit Rules tab.%s', [added, UnitName, Length(FUnitCandidates), UsesNote]));
  finally
    Screen.Cursor:= crDefault;
  end; // try
end; // procedure

procedure TConvRulesForm.DoLoad(Sender: TObject);
var
  Dlg: TOpenDialog;
begin
  if NativeDialogUp then
    Exit; // gateleak: a File > Open posted under a native dialog (no discard prompt under it either)
  if not ConfirmDiscard then
    Exit;
  Dlg:= TOpenDialog.Create(Self);
  try
    Dlg.Filter:= 'Conversion rules (*.rules;*.txt)|*.rules;*.txt|All files (*.*)|*.*';
    if RunNativeDialog(function: Boolean begin Result:= Dlg.Execute; end) then
      LoadFile(Dlg.FileName);
  finally
    Dlg.Free;
  end;
end;

procedure TConvRulesForm.LoadFile(const APath: string);
begin
  if not TFile.Exists(APath) then
  begin
    SetStatus('File not found: ' + APath);
    Exit;
  end;
  // Spec 4.1: the book's encoding is detected from its bytes, kept for Save and shown.
  var LDetected: TDetectedText;
  var LText: string:= ReadTextDetect(APath, LDetected);
  LoadText(LText, APath);
  FUtf16BomNoted:= False;
  SetBookLevel(LDetected.Level);
  FSavedLevel:= FBookLevel; // the freshly opened book is clean
  var LNote: string:= '';
  if not LDetected.Sure then
    LNote:= LDetected.Note;
  var LLoaded: string:= OpenedStatusText(APath, LDetected.Level, LNote, FBook.Nodes.Count, Length(FBook.ConvertHeaders));
  // LoadText's auto-select may have reported a failure (red): keep it beside ours.
  if FStatusIsError then
    SetError(LLoaded + ' -- ' + FLblStatus.Caption)
  else
    SetStatus(LLoaded);
end; // procedure

procedure TConvRulesForm.LoadText(const AText, APath: string);
begin
  FFilePath:= APath;
  // FSelectedFormType is deliberately NOT cleared here (A4, 2026-09-20
  // whole-branch review, finding 13). OpenOwningRuleEntry calls LoadFile to
  // switch books when the class's rule lives in a DIFFERENT book than the one
  // open; clearing this blanked "Rules for selected class" the moment the new
  // book loaded, even though the class stayed highlighted in the checklist.
  // RefreshRulesList below recomputes against the NEW book's catalog regardless,
  // so a plain manual Load of an unrelated book just shows whatever (if
  // anything) that class name has there -- never stale data from the old book.
  FBook.LoadFromString(AText);
  RefreshDepthControl;
  if APath <> '' then
    FLblFile.Caption:= APath
  else
    FLblFile.Caption:= '(new rule book)';
  RefreshRulesList;
  RefreshUnitList;
  SyncRawFromModel;
  FActiveHdr:= -1;
  FGrid.RowCount:= 2; // FixedRows(1) < RowCount; 2 = header + 1 blank
  FGrid.Cells[0, 1]:= ''; FGrid.Cells[1, 1]:= ''; FGrid.Cells[2, 1]:= '';
  FPool.Clear;
  SetStatus(Format('Loaded %d line(s), %d rule(s). Select a rule to edit its mapping.', [FBook.Nodes.Count, Length(FBook.ConvertHeaders)]));
  // Re-gate BEFORE the auto-select below, not after: a file with no #convert rules
  // skips that branch entirely, so LoadGridForBlock's re-gate never runs and the
  // menu would still be showing the PREVIOUS file's enabled state over an empty
  // grid. When there IS a rule the auto-select re-gates again a moment later.
  UpdateMenuEnabled;
  // Auto-select the first rule so the grid shows content immediately (also makes
  // the tool usable if a click ever fails to register). Selecting fires
  // OnSelectItem -> LoadGridForBlock. When OpenOwningRuleEntry is mid-way through
  // a cross-book open (FHasPendingSelectEntry), select ITS target row instead of
  // row 0 -- picking row 0 here would load a block nobody asked for, then
  // OpenOwningRuleEntry loads the real target right after: two proptree fetches
  // for one open (fix wave, Important 2). Falls back to row 0 if the target
  // entry does not resolve to a row in the just-loaded book (should not happen
  // on the path that sets FHasPendingSelectEntry, but a fresh HeaderIndexFor
  // miss is a stale-index symptom, not a reason to select nothing).
  var AutoSelectRow: Integer:= 0;
  if FHasPendingSelectEntry then
  begin
    var TargetHdr: Integer:= HeaderIndexFor(FBook, FPendingSelectEntry);
    if TargetHdr >= 0 then
      for var k:= 0 to FRules.Items.Count - 1 do
        if Integer(FRules.Items[k].Data) = TargetHdr then
        begin
          AutoSelectRow:= k;
          Break;
        end;
  end;
  if FRules.Items.Count > 0 then
  begin
    FRules.ItemIndex:= AutoSelectRow;
    FRules.Items[AutoSelectRow].Selected:= True;
    FRules.Items[AutoSelectRow].Focused := True;
  end;

  { A form supplied with --form is harvested in the CONSTRUCTOR, before any book is
    open. At that moment FRulesFolder is empty and FFilePath is empty, so the catalog
    scan RefreshFormTypes asks for silently exits ("no rules folder yet") and every
    harvested type is left looking UN-RULED.

    Observed 2026-09-09, the first time this editor was ever run: launching with a
    book AND --form listed "33 type(s), 33 active" with nothing greyed, though the
    catalog covers three of them. Pressing Rescan rules by hand fixed it -- which is
    what proved the marking itself works and only its TIMING was wrong.

    That is not cosmetic. An un-ruled type is an invitation to author a rule for it,
    so the failure mode is the user writing a SECOND rule for a type that already has
    one -- precisely the duplicate state FindDuplicates exists to report.

    Opening a book is the moment the folder becomes known, so re-mark here. Guarded on
    both conditions: nothing to do when no form was examined, and an already-built
    catalog is not rebuilt just because another book was opened. }
  if (Length(FFormTypeRows) > 0) and (Length(FCatalog) = 0) then
  begin
    RescanRulesFolder(nil); // sets its own status; the catalog count is the useful
    // message at this point, not the line/rule count above. FRulesFolder has just
    // become known, which is also the first moment LoadSkipList (called inside
    // RescanRulesFolder) had anything to load -- the constructor's own harvest ran
    // before that, so ApplySkipMarks there stamped against an empty FSkipList and
    // left every mark un-applied. Re-stamp now that the file is loaded.
    ApplySkipMarks;
    RefreshFormTypes;
  end;
  FSnapshot:= FBook.Snapshot;
  FValidatePending:= nil; // a different book: its blocks owe nothing
  FChainsAsked    := nil; // CHAIN-1 O5: a replaced book is offered its chains afresh
  FLastSaveChains := nil;
end; // procedure

{ The rules that convert the selected class. Retired on 2026-09-16 when the tab
  was hidden and never rebuilt, which left the list permanently empty while it was
  still the grid's selection model. It is now driven by the class list above it:
  Items[k].Data carries the catalogue index, as it always did. FRulesEntries is
  filled in lockstep so RulesSelectItem can recover the full entry for a row
  whose header index is -1 (a cross-book rule). }
procedure TConvRulesForm.RefreshRulesList;
var
  Entries: TArray<TRuleCatalogEntry>;
  Item   : TListItem                ;
  k      : Integer                  ;
begin
  if FRules = nil then
    Exit;
  FRules.Items.BeginUpdate;
  try
    FRules.Items.Clear;
    FRulesEntries:= nil;
    if FSelectedFormType = '' then
      Exit;
    Entries:= RulesForType(FCatalog, FSelectedFormType);
    FRulesEntries:= Entries;
    for k:= 0 to High(Entries) do
    begin
      Item         := FRules.Items.Add;
      Item.Caption := Entries[k].ToType;
      Item.SubItems.Add(ExtractFileName(Entries[k].FilePath));
      Item.Data    := Pointer(NativeInt(HeaderIndexFor(FBook, Entries[k])));
    end;
  finally
    FRules.Items.EndUpdate;
  end; // try
  RefreshRuleMarks;
end; // procedure

procedure TConvRulesForm.RulesSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
var
  Hdr: Integer;
begin
  if not Selected then
    Exit;
  if Item = nil then
    Exit;
  Hdr:= Integer(Item.Data);
  if Hdr < 0 then
  begin
    { HeaderIndexFor returned -1 when this row was built: the rule lives in a
      book that is not the one currently open (a cross-book entry -- several
      rules per class are legal across books, Task 11's SameBookDups). A single
      selection change (arrow keys included) must stay non-destructive browsing
      -- no modal prompt, no book switch, the grid left exactly as it was (A5,
      2026-09-20 whole-branch review, Minor 16). The status line names the
      owning file instead; RulesDblClick is the one place that still opens it,
      via the shared cross-book prompt in OpenOwningRuleEntry. }
    // Item.Caption is the TO type (RefreshRulesList sets it from Entries[k].ToType);
    // the class that is RULED is the FROM type (fix wave, Minor 6) -- Item.Caption
    // here read "TcxLabel is ruled in B.rules" for a TLabel entry.
    if (Item.Index >= 0) and (Item.Index <= High(FRulesEntries)) then
      SetStatus(Format('%s is ruled in %s -- double-click to open it.', [BareTypeName(FRulesEntries[Item.Index].FromType), ExtractFileName(FRulesEntries[Item.Index].FilePath)]));
    Exit;
  end;
  LoadGridForBlock(Hdr);
end;

{ Cross-book routing lives here, not in RulesSelectItem: a single selection
  change fires on every arrow key, and popping the modal save/discard prompt
  from OpenOwningRuleEntry while browsing with the keyboard was destructive
  browsing (A5, 2026-09-20 whole-branch review, Minor 16). Double-click is the
  one gesture that means "act", so it stays the ONE place OpenOwningRuleEntry's
  cross-book prompt can fire from FRules. A same-book row (Hdr >= 0) needs no
  handling here -- RulesSelectItem already loaded it on the single click that
  necessarily preceded this double-click. }
procedure TConvRulesForm.RulesDblClick(Sender: TObject);
var
  Item: TListItem;
  Hdr : Integer  ;
begin
  if FRules = nil then
    Exit;
  Item:= FRules.Selected;
  if Item = nil then
    Exit;
  Hdr:= Integer(Item.Data);
  if Hdr >= 0 then
    Exit;
  if (Item.Index >= 0) and (Item.Index <= High(FRulesEntries)) then
    OpenOwningRuleEntry(FRulesEntries[Item.Index]);
end;

function TConvRulesForm.ActiveLinks: TArray<TRuleNode>;
begin
  if FActiveHdr < 0 then
    Exit(nil);
  Result:= FBook.LinksForBlock(FActiveHdr);
end;

function TConvRulesForm.FindLinkForFrom(const AFromPath: string): TRuleNode;
var
  N: TRuleNode;
begin
  Result:= nil;
  for N in ActiveLinks do
    if SameText(N.LinkFrom, AFromPath) then
      Exit(N);
end;

procedure TConvRulesForm.LoadGridForBlock(AHdrIdx: Integer);
var
  Node    : TRuleNode;
  Err     : string   ;
  FromNote: string   ;
  ToNote  : string   ;
  Notes   : string   ;
begin
  var LGuard: IInterface:= HourGlass;
  // FTreeLoads > 0 holds back a depth commit (DepthTimerFire) for the whole load:
  // the ProcessMessages below and the progress window both pump messages.
  Inc(FTreeLoads);
  try
  FActiveHdr:= AHdrIdx;
  FMembersPanel.ShowBlock(FBook, AHdrIdx);
  // A fresh block: drop any pool type-narrowing carried over from the last selection.
  FPoolTypeFilter:= '';
  if FMiOnlyType <> nil then
    FMiOnlyType.Checked:= False;
  Node:= FBook.Nodes[AHdrIdx];
  // Mirror the rule's From/To into the top pickers, so a From-only rule can have a
  // To assigned there (there is otherwise no way to set the To for a picked rule).
  FCbFrom.Text:= Node.FromType;
  FCbTo  .Text:= Node.ToType;
  SetStatus(Format('Loading property trees for %s -> %s ...', [Node.FromType, Node.ToType]));
  Application.ProcessMessages;

  // fetch F + T trees from the engine. The From tree always loads (a From-only
  // rule still shows its flattened property list); the To tree loads only once a
  // To class has been assigned.
  FromNote:= ''; ToNote:= '';
  PrepareEngineForTrees;
  if not FEngine.GetProptree(Node.FromType, FFromTree, Err, FromNote, FSurfaceMinVis) then
  begin
    SetStatus('From tree: ' + Err);
    FFromTree:= Default(TProptree);
  end;
  if FEngine.LastCancelled then
    FToTree:= Default(TProptree) // one Cancel stops the whole load, not just the From half
  else if Trim(Node.ToType) = '' then
    FToTree:= Default(TProptree) // From-only rule: no To tree yet
  else if not FEngine.GetProptree(Node.ToType, FToTree, Err, ToNote, FSurfaceMinVis) then
  begin
    SetStatus('To tree: ' + Err);
    FToTree:= Default(TProptree);
  end;
  var LCancelled: Boolean:= FEngine.LastCancelled;
  FLastLoadCancelled:= LCancelled;
  // A cancel at either half leaves the grid EMPTY (spec success criterion 3), not
  // a From-only grid that looks like a rule with no targets.
  if LCancelled then
    FFromTree:= Default(TProptree);
  // A bare class name that several units declare resolved by row order alone, so the
  // tree on screen may belong to the wrong framework. Say which one was used -- this
  // rides on the SUCCESS path, so it has to be carried down to the final SetStatus
  // rather than announced here, where the leaf-count message would erase it.
  Notes:= '';
  if FromNote <> '' then
    Notes:= Notes + '  ' + FromNote;
  if ToNote <> '' then
    Notes:= Notes + '  ' + ToNote;

  // Loading a different rule: a filter left over from the last selection would
  // silently narrow (or empty) the new grid and look like missing data, so clear
  // both grid filters the same way FPoolTypeFilter is auto-cleared above.
  FGridFindFrom.Text:= '';
  FGridFindTo  .Text:= '';
  RefreshGrid;

  RefreshPool;
  // The examined file set is session state, not rule state (Task 4 brief): a block
  // switch must NOT clear FUsedProps, and GridDrawCell re-applies the marking to
  // the freshly-loaded rows on its own (it reads FUsedProps live at paint time).
  // Only the status line needs an explicit hand here, since the plain leaf-count
  // message below would otherwise silently replace the examination summary.
  if FExamineInfo <> '' then
    SetStatus(FExamineInfo + Notes)
  else
    SetStatus(Format('%s -> %s : %d From leaves, %d To leaves.', [Node.FromType, Node.ToType, Length(FFromTree.Leaves), Length(FToTree.Leaves)]) + Notes);
  if LCancelled then
  begin
    // FActiveHdr is cleared below, so a depth change does NOT reload this block: the
    // advice is to change the depth FIRST, then select the rule again.
    var LRetry: string:= if FBookDepthOk then
      'Lower the book depth if needed, then select the rule (or double-click its class) again to retry.'
    else
      'Select the rule (or double-click its class) again to retry.';
    FCancelStatus:= Format('Property-tree load cancelled for %s -> %s. %s', [Node.FromType, Node.ToType, LRetry]);
    SetStatus(FCancelStatus);
    // Leave the block NOT loaded, or the retry is a no-op: OpenOwningRuleEntry
    // skips a block that FActiveHdr says is already on screen.
    FActiveHdr:= -1;
    // VCL does not refire OnSelectItem for an unchanged selection, so a click on
    // the same rule row would load nothing. Queued: this may be running inside
    // that row's own selection notification. FRules is single-select, so
    // ItemIndex -1 deselects its row.
    TThread.ForceQueue(nil,
      procedure
      begin
        if FActiveHdr < 0 then
          FRules.ItemIndex:= -1;
      end);
  end;
  // A rule is now active: the actions that needed one become reachable. Every
  // "a rule was selected" path (RulesSelectItem, LoadFile's auto-select,
  // DoNewConversion, SurfaceChanged) lands here, so this is the single hook.
  UpdateMenuEnabled;
  finally
    Dec(FTreeLoads);
  end; // try
end; // procedure

{ Refill the grid from FFromTree.Leaves, keeping only rows that pass the active
  From/To filter boxes (GridRowMatchesFilter; AND, case-insensitive substring,
  '' = no constraint on that side). Column 1 = the To assigned to that From leaf
  (from #link), column 2 = its cast, exactly as LoadGridForBlock used to fill
  them directly. Hiding rows only changes what is DISPLAYED -- DoAssign /
  DoUnassign / DoFindInFrom all read the SELECTED ROW'S CELL TEXT rather than
  indexing into FFromTree.Leaves by row number, so a filtered grid does not break
  them. Called once from LoadGridForBlock after the trees are (re)loaded, and
  again on every keystroke in either filter box via GridFilterChange.

  A From leaf with no #link may still be spoken for: an applied #mapping can decide it
  conditionally, and such a row shows '<conditional: N cases>' in the To column rather
  than reading as unassigned. The conditional list is built ONCE per refresh (the two
  passes below both consult it), because the alternative is rescanning every node for
  every leaf. }
procedure TConvRulesForm.RefreshGrid;
var
  i         : Integer                 ;
  r         : Integer                 ;
  matched   : Integer                 ;
  Leaf      : TPropLeaf               ;
  Link      : TRuleNode               ;
  fromCell  : string                  ;
  toCell    : string                  ;
  fromFilter: string                  ;
  toFilter  : string                  ;
  conds     : TArray<TConditionalFrom>;

  { The To cell for a From leaf: its #link target, else the conditional marker, else ''. }
  function ToCellFor(const APath: string; ALink: TRuleNode): string;
  var
    N: Integer;
  begin
    if ALink <> nil then
      Exit(PropCellText(ALink.LinkTo, LeafType(FToTree, ALink.LinkTo)));
    N:= ConditionalCasesOf(conds, APath);
    if N > 0 then
      Result:= Format('<conditional: %d cases>', [N])
    else
      Result:= '';
  end;

begin
  fromFilter:= Trim(FGridFindFrom.Text);
  toFilter  := Trim(FGridFindTo  .Text);
  conds:= ActiveConditionals;

  matched:= 0;
  for i:= 0 to High(FFromTree.Leaves) do
  begin
    Leaf:= FFromTree.Leaves[i];
    fromCell:= PropCellText(Leaf.Path, Leaf.TypeName);
    Link:= FindLinkForFrom(Leaf.Path);
    toCell:= ToCellFor(Leaf.Path, Link);
    if GridRowMatchesFilter(fromCell, toCell, fromFilter, toFilter) then
      Inc(matched);
  end;

  // RowCount must stay > FixedRows (1); a filter matching nothing still needs at
  // least one blank data row.
  FGrid.RowCount:= Max(2, matched + 1);
  for r:= 1 to FGrid.RowCount - 1 do
  begin
    FGrid.Cells[0, r]:= '';
    FGrid.Cells[1, r]:= '';
    FGrid.Cells[GRID_CAST_COL, r]:= '';
    FGrid.Cells[GRID_GLYPH_COL, r]:= '';
  end;

  r:= 1;
  for i:= 0 to High(FFromTree.Leaves) do
  begin
    Leaf:= FFromTree.Leaves[i];
    fromCell:= PropCellText(Leaf.Path, Leaf.TypeName);
    Link:= FindLinkForFrom(Leaf.Path);
    toCell:= ToCellFor(Leaf.Path, Link);
    if not GridRowMatchesFilter(fromCell, toCell, fromFilter, toFilter) then
      Continue;
    FGrid.Cells[0, r]:= fromCell;
    // 'Path : Type' for a #link, '<conditional: N cases>' for a mapped leaf, '' for
    // an unassigned one. A conditional row has no cast: the mapping sets values, it
    // does not convert one.
    FGrid.Cells[1, r]:= toCell;
    if Link <> nil then
      FGrid.Cells[2, r]:= Link.Cast
    else
      FGrid.Cells[2, r]:= '';
    // C10: the expression verbatim. Only the FIRST link per From is a row, so a
    // G[count] link behind an image link is not shown here (its image link's glyph
    // dialog carries it as the 'Keep' box).
    if Link <> nil then
      FGrid.Cells[GRID_GLYPH_COL, r]:= Link.GlyphExpr
    else
      FGrid.Cells[GRID_GLYPH_COL, r]:= '';
    Inc(r);
  end; // for

  if FLblGridMatch <> nil then
    if (fromFilter <> '') or (toFilter <> '') then
      FLblGridMatch.Caption:= Format('Showing %d of %d', [matched, Length(FFromTree.Leaves)])
    else
      FLblGridMatch.Caption:= Format('%d row(s)', [Length(FFromTree.Leaves)]);
end; // begin

{ Shared OnChange for both grid filter boxes -- narrows the grid to the current
  From/To substrings on every keystroke. Guarded like PoolFilter: no active block
  means no trees to filter yet. }
procedure TConvRulesForm.GridFilterChange(Sender: TObject);
begin
  if FActiveHdr >= 0 then
    RefreshGrid;
end;

{ Clear button for the From grid filter: empties only its own box and refreshes. }
procedure TConvRulesForm.DoClearGridFindFrom(Sender: TObject);
begin
  FGridFindFrom.Text:= '';
  if FActiveHdr >= 0 then
    RefreshGrid;
end;

{ Clear button for the To grid filter: empties only its own box and refreshes. }
procedure TConvRulesForm.DoClearGridFindTo(Sender: TObject);
begin
  FGridFindTo.Text:= '';
  if FActiveHdr >= 0 then
    RefreshGrid;
end;

procedure TConvRulesForm.RefreshPool;
var
  Assigned: TDictionary<string, Boolean>;
  Link    : TRuleNode                   ;
  Leaf    : TPropLeaf                   ;
  Filter  : string                      ;
  Target  : string                      ;
begin
  // pool = T leaves not currently assigned to any From (via #link ToPath)
  Assigned:= TDictionary<string, Boolean>.Create;
  try
    for Link in ActiveLinks do
      if Link.LinkTo <> '' then
        Assigned.AddOrSetValue(LowerCase(Link.LinkTo), True);
    // A target an applied #mapping sets IS assigned -- by the mapping rather than by a
    // #link -- so a pool that still offered it would be lying about the block.
    for Target in MappedTargetPaths(FBook.Nodes.ToArray, ActiveAppliedNames) do
      Assigned.AddOrSetValue(LowerCase(Target), True);

    Filter:= LowerCase(Trim(FPoolFind.Text));
    FPool.Items.BeginUpdate;
    try
      FPool.Items.Clear;
      for Leaf in FToTree.Leaves do
        if Leaf.IsWritable then // hide read-only (invalid) targets
          if not Assigned.ContainsKey(LowerCase(Leaf.Path)) then
            if (Filter = '') or (Pos(Filter, LowerCase(Leaf.Path)) > 0) then
              if (FPoolTypeFilter = '') or SameText(Leaf.TypeName, FPoolTypeFilter) then
              begin
                var disp: string:= PropCellText(Leaf.Path, Leaf.TypeName);
                // public members are code-only -- tag so a DFM rule sees they won't
                // stream to a .dfm (published targets carry no tag).
                if SameText(Leaf.Visibility, 'public') then
                  disp:= disp + '   (PAS-only)';
                FPool.Items.Add(disp);
              end;
    finally
      FPool.Items.EndUpdate;
    end; // try
  finally
    Assigned.Free;
  end; // try
end; // procedure

procedure TConvRulesForm.PoolFilter(Sender: TObject);
begin
  if FActiveHdr >= 0 then
    RefreshPool;
end;

function PathOfGridCell(const S: string): string;
var
  P: Integer;
begin
  P:= Pos(' : ', S);
  if P > 0 then
    Result:= Copy(S, 1, P - 1)
  else
    Result:= S;
end;

{ The type token of a 'Path : Type [tag]' grid/pool cell ('' when there is no ' : ').
  Takes only the first token after ' : ' so a trailing display tag (e.g. the
  '(PAS-only)' pool marker) does not corrupt a type comparison. }
function TypeOfCell(const S: string): string;
var
  P : Integer;
  sp: Integer;
begin
  Result:= '';
  P:= Pos(' : ', S);
  if P <= 0 then
    Exit;
  Result:= Trim(Copy(S, P + 3, MaxInt));
  sp:= Pos(' ', Result);
  if sp > 0 then
    Result:= Copy(Result, 1, sp - 1);
end;

{ The last dotted segment of a property path ('Font.Color' -> 'Color'). }
function LeafNameOf(const APath: string): string;
var
  d: Integer;
begin
  Result:= APath;
  d:= LastDelimiter('.', Result);
  if d > 0 then
    Result:= Copy(Result, d + 1, MaxInt);
end;

{ Whether one grid row passes the grid's two filter boxes. AND semantics: with
  both filters set, BOTH must match; an empty filter imposes no constraint on
  its side. Case-insensitive substring, consistent with the pool search
  (PoolFilter). The one place this comparison is defined -- RefreshGrid just
  calls it per row. }
function GridRowMatchesFilter(const AFromCell, AToCell, AFromFilter, AToFilter: string): Boolean;
begin
  Result:= ((AFromFilter = '') or (Pos(LowerCase(AFromFilter), LowerCase(AFromCell)) > 0))
        and ((AToFilter = '') or (Pos(LowerCase(AToFilter), LowerCase(AToCell)) > 0));
end;

{ ---- Go to definition -------------------------------------------------------

  A cell in the grid or the pool reads 'Path : Type'. That Type is the one piece of
  the editor a user regularly needs to look AT rather than assign: what are the
  legal values of TabcButtonStyle, what is TdxAlignment really. Right-click resolves
  it through the engine and asks the RUNNING IDE to open the declaration, so the
  answer arrives in the editor already open rather than in a second bds.exe. }

procedure TConvRulesForm.BuildTypePopup;
begin
  FTypePopup:= TPopupMenu.Create(Self);

  FMnuGotoDef:= TMenuItem.Create(Self);
  // A placeholder: GridPoolContextPopup rewrites this with the actual type before
  // the menu is ever shown, and suppresses the menu when there is no type.
  FMnuGotoDef.Caption:= 'Go to definition';
  FMnuGotoDef.OnClick:= DoGoToDefinition;
  FTypePopup.Items.Add(FMnuGotoDef);

  // ONE popup on both controls: the cells share the 'Path : Type' shape, and
  // OnContextPopup's Sender tells the handler which one was clicked.
  FGrid.PopupMenu     := FTypePopup;
  FPool.PopupMenu     := FTypePopup;
  FGrid.OnContextPopup:= GridPoolContextPopup;
  FPool.OnContextPopup:= GridPoolContextPopup;
end; // procedure

function TConvRulesForm.TypeAtPos(ASender: TObject; const APos: TPoint): string;
var
  C  : Integer;
  r  : Integer;
  Idx: Integer;
begin
  Result:= '';
  if ASender = FPool then
  begin
    // Existing=True: past the last item this returns -1 rather than the nearest row.
    Idx:= FPool.ItemAtPos(APos, True);
    if (Idx >= 0) and (Idx < FPool.Items.Count) then
      Result:= TypeOfCell(FPool.Items[Idx]);
  end
  else if ASender = FGrid then
  begin
    FGrid.MouseToCell(APos.X, APos.Y, C, r);
    // R = 0 is the header and R < 0 is off-grid; the cast column holds no ' : Type'
    // so TypeOfCell returns '' for it without a column test.
    if (C >= 0) and (r >= 1) then
      Result:= TypeOfCell(FGrid.Cells[C, r]);
  end;
end; // function

procedure TConvRulesForm.GridPoolContextPopup(Sender: TObject; MousePos: TPoint; var Handled: Boolean);
begin
  FCtxType:= TypeAtPos(Sender, MousePos);
  if FCtxType = '' then
  begin
    Handled:= True; // nothing to offer here -> show no menu at all
    Exit;
  end;
  FMnuGotoDef.Caption:= 'Go to definition of ' + FCtxType;
end;

procedure TConvRulesForm.DoGoToDefinition(Sender: TObject);
var
  LFile   : string        ;
  LErr    : string        ;
  LWhere  : string        ;
  LMsg    : string        ;
  LLine   : Integer       ;
  LAmbig  : Integer       ;
  LMembers: TArray<string>;
begin
  if FCtxType = '' then
    Exit;
  // Both engine calls run on this thread (RunCapture drains here), so the window
  // is unresponsive for their duration -- say so with the cursor.
  var LGuard: IInterface:= HourGlass;

  if not FEngine.ResolveTypeLocation(FCtxType, LFile, LLine, LErr, LAmbig) then
  begin
    SetError(LErr);
    Exit;
  end;
  LWhere:= Format('%s:%d', [LFile, LLine]);
  LMsg:= FCtxType + ' -- ' + LWhere;

  // Several equally-ranked declarations carried this name and the engine's row order
  // picked one. That happens on types the grid shows constantly -- TAlignment has
  // three, TColor two -- so it is said out loud rather than presented as the answer.
  // The unit is the file's base name, which is what makes "opened System.Classes"
  // readable at a glance next to the full path.
  if LAmbig > 1 then
    LMsg:= Format('%d declarations named %s; opened %s.  ', [LAmbig, FCtxType, ChangeFileExt(ExtractFileName(LFile), '')]) + LMsg;

  // For an enum the member list is usually the actual question ("what can Style
  // be?"), so it rides along. A failure here is NOT reported: the location is
  // still good, and most types are simply not enums.
  if FEngine.EnumMembersOf(FCtxType, LMembers, LErr) and (Length(LMembers) > 0) then
    LMsg:= LMsg + '  (' + string.Join(', ', LMembers) + ')';

  if SendOpenSource(LFile, LLine) then
    SetStatus('Opened in the IDE: ' + LMsg)
  else
    // No plugin answered the pipe (no IDE running, or its BPL is not loaded).
    // Failing silently is the one unacceptable outcome, so hand over something
    // pasteable and say why.
  try
    Clipboard.AsText:= LWhere;
    SetStatus('No IDE is listening -- copied to the clipboard: ' + LMsg);
  except
    on E: Exception do
      SetStatus('No IDE is listening, and the clipboard refused (' + E.Message + '): ' + LMsg);
  end;
end; // procedure

{ Examine: pick .dfm/.pas files and ask ConvRules.Usage.ComputeUsage which of the active
  rule's From properties they actually assign or reference, so the grid can be triaged
  down from thousands of leaves to the handful a real form touches. Read-only -- only
  TFile.ReadAllText is called on the chosen files, nothing is ever written. Requires a
  selected #convert rule (FActiveHdr >= 0); the From class comes from FBook, not the
  picker text, so it is always in sync with the grid currently on screen.

  The same .pas texts are also run through ScanUsesClauses, and the units they name
  become CANDIDATE rows on the Unit Rules tab -- a work list, not an edit. The rule
  book is not touched by any of this. }
function TConvRulesForm.DuplicateSitesFor(const ATypeName: string): Integer;
var
  Dup : TCatalogDuplicate;
  Want: string           ;
begin
  Result:= 0;
  Want:= BareTypeName(ATypeName);
  if Want = '' then
    Exit;
  for Dup in FCatalogDups do
    if SameText(BareTypeName(Dup.FromType), Want) then
      Exit(Length(Dup.Entries));
end;

function TConvRulesForm.DeclaringUnitCached(const ATypeName: string): string;
begin
  if FDeclUnits = nil then
    FDeclUnits:= TDictionary<string, string>.Create;
  if FDeclUnits.TryGetValue(UpperCase(ATypeName), Result) then
    Exit;
  Result:= FEngine.DeclaringUnitOf(ATypeName);
  FDeclUnits.AddOrSetValue(UpperCase(ATypeName), Result);
end;

procedure TConvRulesForm.HarvestFormTypes(const ADfmTexts: TArray<string>);
var
  Parts: TArray<TFormTypeRows>;
  Old  : TFormTypeRows        ;
  Txt  : string               ;
  i    : Integer              ;
  j    : Integer              ;
begin
  Old:= FFormTypeRows;
  Parts:= nil;
  for Txt in ADfmTexts do
    Parts:= Parts + [ScanDfmTypes(Txt)];
  FFormTypeRows:= MergeFormTypes(Parts);
  // These rows no longer belong to any single unit pick -- the next
  // HarvestUnitClasses call must treat itself as "a different unit" (reset,
  // not merge) even if it happens to re-pick the unit examined here.
  FHarvestedUnitPath:= '';

  // A "do not convert" mark is the user's decision about a TYPE, not about a scan,
  // so it survives re-Examining the same form. Without this, re-running Examine
  // would silently undo every Skipped tick (A11, 2026-09-20 whole-branch review --
  // this comment predated Skipped and still spoke of a session-only "re-enable").
  for i:= 0 to High(FFormTypeRows) do
  for j:= 0 to High(Old          ) do
      if SameText(Old[j].TypeName, FFormTypeRows[i].TypeName) then
      begin
        FFormTypeRows[i].Skipped:= Old[j].Skipped;
        Break;
      end;

  // Three descendant sets, once per session. Non-fatal: if the engine cannot
  // answer, rows stay '?' rather than being labelled non-visual on no evidence.
  // STARTUP2: behind the progress window (~6.5 s on library-Win64, --form start-up
  // included), so the editor keeps answering and Cancel works. Cancelled = no sets
  // (rows '?', said on the status line); the next Examine asks again.
  if FVisualSet = nil then
  begin
    var LGuard: IInterface:= HourGlass;
    var LSets: TArray<TStringList>:= [nil, nil, nil];
    var LErrs: TArray<string>:= ['', '', ''];
    var LNames: TArray<string>:= ['TControl', 'TComponent', 'TPersistent'];
    try
      if FEngine.RunInLongCall('Loading the TControl / TComponent / TPersistent class sets',
        procedure
        begin
          for var k:= 0 to 2 do
            LSets[k]:= LoadDescendantSet(LNames[k], LErrs[k]);
        end) then
      begin
        // LIBDESC: all three or none. A failed set is NOT cached (the next Examine
        // asks again) and its reason is said once on the status line.
        var LFailNames: TArray<string>:= nil;
        var LFailWhy  : TArray<string>:= nil;
        for var k:= 0 to 2 do
          if LSets[k] = nil then
          begin
            LFailNames:= LFailNames + [LNames[k]];
            LFailWhy  := LFailWhy   + [LErrs[k]];
          end;
        if LFailNames = nil then
        begin
          FVisualSet    := LSets[0];
          FComponentSet := LSets[1];
          FPersistentSet:= LSets[2];
          LSets:= nil; // owned by the form now
        end
        else
          SetError(DescendantSetsFailedText(LFailNames, LFailWhy));
      end
      else
        SetError(DescendantSetsCancelledText);
    finally
      for var LSet: TStringList in LSets do
        LSet.Free;
    end; // try
  end;

  if Length(FCatalog) = 0 then
    RescanRulesFolder(nil); // FRulesFolder becomes known here on a book opened
    // WITHOUT --form -- RescanRulesFolder calls LoadSkipList, so FSkipList has
    // nothing to stamp until THIS line has run at least once.

  // FIX (fix round 1/5, CRITICAL #1): the Old-carry-forward loop above only
  // carries forward what was already in THIS SESSION'S memory -- on the first
  // Examine/Open form of a session Old is empty, so a class the SKIP FILE
  // already marks came back unmarked here, and the next SaveSkipList (any
  // toggle) then overwrote the file and ERASED it. HarvestUnitClasses and
  // LoadFile both stamp from FSkipList after rebuilding FFormTypeRows; this
  // entry point -- the "Open form..."/Examine BUTTON path -- did not.
  // MUST run AFTER the RescanRulesFolder call immediately above, not before:
  // on a book opened without --form, FSkipList is still Default(empty) until
  // RescanRulesFolder's own LoadSkipList call runs, exactly the ordering trap
  // LoadFile's own comment already warns about for its --form path. FSkipList
  // is kept in sync with every toggle (ToggleFormTypeSkip/FormTypeCheckClick/
  // ApplyNamedFilterClick all call SaveSkipList immediately), so re-stamping
  // from it here is a strict superset of the Old-carry-forward above, not a
  // conflict with it.
  ApplySkipMarks;
  RefreshFormTypes;
end; // procedure

function TConvRulesForm.LoadDescendantSet(const AAncestor: string; out AErr: string): TStringList;
var
  Names: TArray<string>;
  N    : string        ;
begin
  Result:= nil; // a FAILED load is nil + AErr, never an empty set the caller would cache
  if not FEngine.ListDescendantsOf(AAncestor, Names, AErr) then
    Exit;
  Result:= TStringList.Create;
  Result.Sorted       := True;
  Result.Duplicates   := dupIgnore;
  Result.CaseSensitive:= False;
  for N in Names do
    if Trim(N) <> '' then
      Result.Add(Trim(N));
end; // function

function TConvRulesForm.SelectedRowIndex: Integer;
begin
  Result:= -1;
  if FFormTypeList = nil then
    Exit;
  Result:= ResolveSelectedRow(FVisibleRows, FFormTypeList.ItemIndex, Length(FFormTypeRows));
end;

function TConvRulesForm.ClassSearchText: string;
begin
  if FRulesFilter = nil then
    Exit('');
  Result:= Trim(FRulesFilter.Text);
end;

procedure TConvRulesForm.RefreshFormTypes;
var
  Entries: TArray<TRuleCatalogEntry>;
  i      : Integer                  ;
  VisIdx : Integer                  ; // for-in var over FVisibleRows -- kept distinct from i so nothing can read a for-in loop var's undefined post-loop value
  k      : Integer                  ; // indexed (not for-in) restore loop below -- Checked[] needs the list SLOT, not just the row
  Cnt    : TRowCounts               ;
begin
  if (FFormTypeList = nil) or (FFilterMemo = nil) then
    Exit;

  // FFilterError is NOT reset here: it is caller-owned state, set once per
  // ApplyNamedFilterClick and left sticky until the next Apply, so this refresh
  // (called from many places -- a rescan, a search-box keystroke, a skip toggle)
  // must not silently erase a filter error the user has not yet acted on.
  // Resolving declaring units (the standard-controls box) also does NOT happen
  // here -- it costs ~1.7 s PER TYPE against a multi-GB index and must run only
  // on demand, from ApplyNamedFilterClick, never as a side effect of a plain
  // refresh. Before Task 9 restored TypeIsExcluded's caller, this refresh paid
  // that cost on every call whenever the box was ticked and threw the result
  // away -- a dead-weight resolve fixed by this removal, not by finding a new
  // use for it.
  for i:= 0 to High(FFormTypeRows) do
  begin
    // '?' is NOT a synonym for non-visual. A type is only tvkNonVisual when the
    // index PLACES it (it descends from TComponent or TPersistent) and it is not a
    // TControl. TField and its kin come through TPersistent, not TComponent, which
    // is why both sets are consulted.
    if (FVisualSet <> nil) and (FVisualSet.IndexOf(FFormTypeRows[i].TypeName) >= 0) then
      FFormTypeRows[i].Visual:= tvkVisual
    else if ((FComponentSet <> nil) and (FComponentSet.IndexOf(FFormTypeRows[i].TypeName) >= 0))
         or ((FPersistentSet <> nil) and (FPersistentSet.IndexOf(FFormTypeRows[i].TypeName) >= 0)) then
      FFormTypeRows[i].Visual:= tvkNonVisual
    else
      FFormTypeRows[i].Visual:= tvkUnknown;

    // Several rules for one From type is normal ACROSS books (owner ruling
    // 2026-09-20) -- RuleCount just says how many, and DescribeFormTypeRow
    // renders the '+N more' suffix from it. This replaced a FindRuleForType +
    // DuplicateSitesFor pairing that flagged every such class as a DUPLICATE,
    // even when its two rules lived in two different, equally valid books.
    Entries:= RulesForType(FCatalog, FFormTypeRows[i].TypeName);
    FFormTypeRows[i].RuleCount:= Length(Entries);
    FFormTypeRows[i].Ruled    := Length(Entries) > 0;
    if Length(Entries) > 0 then
      FFormTypeRows[i].RuledBy:= ExtractFileName(Entries[0].FilePath)
    else
      FFormTypeRows[i].RuledBy:= '';
  end; // for

  FVisibleRows:= VisibleRowIndexes(FFormTypeRows, ClassSearchText);
  FFormTypeList.Items.BeginUpdate;
  try
    FFormTypeList.Items.Clear;
    for VisIdx in FVisibleRows do
      FFormTypeList.Items.Add(FFormTypeRows[VisIdx].TypeName);
    // Restore the ticked state: FFormTypeList.Items was just rebuilt from
    // scratch, so every checkbox starts unticked until this puts Skipped back.
    for k:= 0 to High(FVisibleRows) do
      FFormTypeList.Checked[k]:= FFormTypeRows[FVisibleRows[k]].Skipped;
  finally
    FFormTypeList.Items.EndUpdate;
  end;

  Cnt:= CountRows(FFormTypeRows);
  FLblFormTypes.Caption:= FormTypesProgressCaption(Cnt, Length(FVisibleRows), FFilterError);
end; // procedure

procedure TConvRulesForm.RescanRulesFolder(Sender: TObject);
var
  Errs  : TArray<string>;
  Folder: string        ;
begin
  Folder:= RulesFolderNow;
  if Folder = '' then
  begin
    SetStatus('No rules folder yet -- open a rule book first, then Rescan rules.');
    Exit;
  end;

  FCatalog:= ScanRulesFolder(Folder, Errs);
  FCatalogDups:= FindDuplicates(FCatalog);
  FRulesFolder:= Folder;

  // FRulesFolder just became known (or was re-confirmed) -- this is the one place
  // that is true regardless of which caller got us here, so the skip file is
  // (re)loaded HERE rather than at each of RescanRulesFolder's own callers.
  LoadSkipList;

  // Stamp FFormTypeRows from the just-merged FSkipList BEFORE the guarded save
  // below, unconditionally (not only when Sender <> nil as before): SaveSkipList
  // folds FFormTypeRows' CURRENT .Skipped values back into FSkipList
  // (SkipListFromRows), so a class the skip FILE marks but that is only now
  // becoming a row-in-memory -- not yet re-stamped -- would read as unmarked and
  // get written back out that way, silently erasing it. Idempotent: a caller
  // that re-stamps again afterward (LoadFile, HarvestFormTypes) sees no change.
  ApplySkipMarks;

  // Flush now: without this, a mark ticked before the folder was known survives
  // in memory and in the checklist UI (MergePendingMarks), but reaches the skip
  // FILE only on the next manual tick -- a restart with no further ticking loses
  // it. SaveSkipList's own P = '' guard still applies.
  // FSkipMarksDirty (fix wave, Minor 3) is a real dirty flag -- set by
  // SaveSkipList whenever it folds a mark/filter change into FSkipList, cleared
  // once that change is actually written -- not "FSkipList happens to be
  // non-empty", which was true on every ordinary rescan once anything had ever
  // been marked and made the old comment's "nothing pending" claim false.
  // FLastSkipLoadFailed additionally blocks the flush when LoadSkipList's read
  // just failed: a failed read says nothing about the file's real content, so
  // writing our in-memory copy over it could destroy whatever is actually there.
  if FSkipMarksDirty and not FLastSkipLoadFailed then
    SaveSkipList;

  // The index is a CACHE of what the folder says; failing to write it must not
  // invalidate the catalog we just built in memory.
  try
    TFile.WriteAllText(TPath.Combine(Folder, CATALOG_INDEX_FILE), CatalogToIndexText(FCatalog));
  except
    on E: Exception do
      SetStatus('Catalog built, but its index could not be written: ' + E.Message);
  end;

  if Sender <> nil then
  begin
    // LoadSkipList/ApplySkipMarks above already (re)loaded FSkipList from the
    // folder's file and re-stamped FFormTypeRows -- a hand edit made while the
    // editor is open would otherwise sit unapplied until the next harvest, and
    // then get overwritten by the next toggle's SaveSkipList (Minor 7,
    // 2026-09-20 whole-branch review).
    RefreshFormTypes;

    // A same-book collision is louder than an unreadable file: an unreadable file
    // is obviously missing, whereas two rules for one class in one book look like a
    // working corpus right up until they drift apart, and convert-apply has no
    // defined way to pick between them. Several rules for one class ACROSS books
    // is normal (owner ruling 2026-09-20) and only merits a status line pointing at
    // the chooser.
    var SameBook: TCatalogDuplicates:= SameBookDups(FCatalogDups);
    if Length(SameBook) > 0 then
      SetError(Format(
          '%d conversion(s) from %s -- BUT %d type(s) are claimed TWICE IN THE SAME '
            + 'BOOK, starting with %s in %s. One book cannot convert one class two '
            + 'ways; move or delete one.',
          [Length(FCatalog), Folder, Length(SameBook), SameBook[0].FromType, ExtractFileName(SameBook[0].Entries[0].FilePath)]))
    else if Length(FCatalogDups) > 0 then
      SetStatus(Format(
          '%d conversion(s) catalogued from %s; %d type(s) have more than one rule '
            + 'across books -- double-click a class to choose which.',
          [Length(FCatalog), Folder, Length(FCatalogDups)]))
    else if Length(Errs) > 0 then
      SetStatus(Format('%d conversion(s) catalogued from %s; %d file(s) unreadable: %s', [Length(FCatalog), Folder, Length(Errs), string.Join('; ', Errs)]))
    else
      SetStatus(Format('%d conversion(s) catalogued from %s.', [Length(FCatalog), Folder]));
  end; // if
end; // procedure

{ Single click SELECTS. It sets nothing and creates nothing: the class list is
  navigated with the keyboard as much as the mouse, and an arrow key that
  rewrote the From box and reloaded the grid would make browsing destructive. }
procedure TConvRulesForm.FormTypeClick(Sender: TObject);
var
  i: Integer;
begin
  i:= SelectedRowIndex;
  FBtnAddRule.Enabled:= i >= 0;
  if i < 0 then
    Exit;
  FSelectedFormType:= FFormTypeRows[i].TypeName;
  RefreshRulesList;
  case RowState(FFormTypeRows[i]) of
    rsSkipped: SetStatus(Format('%s -- marked "do not convert". Untick the box to work on it.', [FFormTypeRows[i].TypeName]));
    rsRuled  : SetStatus(Format('%s -- %d rule(s): %s. Double-click to open or add one.', [FFormTypeRows[i].TypeName, FFormTypeRows[i].RuleCount, FFormTypeRows[i].RuledBy]));
  else
    SetStatus(Format('%s -- no rule yet. Double-click to start one.', [FFormTypeRows[i].TypeName]));
  end; // case
end; // procedure

{ Double-click ACTS: From is filled and the grid is loaded. With exactly one
  rule the To side is loaded too; with several the user chooses, and may always
  choose to add another -- one From class may convert to several To classes. }
procedure TConvRulesForm.FormTypeDblClick(Sender: TObject);
var
  i      : Integer                  ;
  Entries: TArray<TRuleCatalogEntry>;
  Entry  : TRuleCatalogEntry        ;
begin
  i:= SelectedRowIndex;
  if i < 0 then
    Exit;

  FCbFrom.Text     := FFormTypeRows[i].TypeName;
  FSelectedFormType:= FFormTypeRows[i].TypeName;
  RefreshRulesList;

  Entries:= RulesForType(FCatalog, FFormTypeRows[i].TypeName);

  if Length(Entries) = 0 then
  begin
    FCbTo.Text:= '';
    SetStatus(Format('From set to %s. Pick a To class, then "Conversion > New Conversion".', [FFormTypeRows[i].TypeName]));
    Exit;
  end;

  if Length(Entries) = 1 then
    Entry:= Entries[0]
  else
    // No else on this case is DELIBERATE: crOpen falls through to the open path
    // below, which IS the crOpen behaviour -- see the type's own remarks.
    case TRuleChooserForm.Execute(Self, FFormTypeRows[i].TypeName, Entries, Entry) of
      crCancel: Exit;
      crNew   :
      begin
        FCbTo.Text:= '';
        SetStatus(Format('From set to %s. Pick a different To class, then "Conversion > New Conversion".', [FFormTypeRows[i].TypeName]));
        Exit;
      end;
    end; // case

  // OpenOwningRuleEntry has ALREADY loaded the grid exactly once on every path
  // that reaches here (Result = True): either FRules.Items[Sel].Selected:= True
  // fired RulesSelectItem -> LoadGridForBlock, or (Sel < 0, e.g. the row is
  // filtered out of FRules) it called LoadGridForBlock directly. A second call
  // here doubled the engine's GetProptree cost (measured ~161s) on every
  // double-click for nothing -- fix round 1.
  if not OpenOwningRuleEntry(Entry) then
    Exit;
  FCbTo.Text:= Entry.ToType;
  if not FLastLoadCancelled then // keep LoadGridForBlock's "load cancelled" on screen (reset by OpenOwningRuleEntry)
    SetStatus(Format('Loaded %s -> %s from %s.', [Entry.FromType, Entry.ToType, ExtractFileName(Entry.FilePath)]));
end; // procedure

function TConvRulesForm.OpenOwningRule(const ATypeName: string): Boolean;
var
  Entry: TRuleCatalogEntry;
begin
  Result:= False;

  // Ask the catalog again rather than trusting the painted row: the row carries a
  // display name, and the catalog may have been rescanned since it was drawn.
  if not FindRuleForType(FCatalog, ATypeName, Entry) then
  begin
    SetError(Format('%s is marked as ruled but the catalog no longer has it. ' + 'Press "Rescan rules".', [ATypeName]));
    Exit;
  end;

  Result:= OpenOwningRuleEntry(Entry);
end; // function

function TConvRulesForm.OpenOwningRuleEntry(const AEntry: TRuleCatalogEntry): Boolean;
var
  Hdr     : Integer          ;
  Sites   : Integer          ;
  Sel     : Integer          ;
  k       : Integer          ;
  TypeName: string           ;
  Extra   : string           ;
begin
  Result  := False;
  TypeName:= BareTypeName(AEntry.FromType);
  // Only a load THIS call runs may hold back the status below: a cancel left over
  // from an earlier call (e.g. New Conversion's From check) must not, when the
  // block is already on screen and no load runs here at all.
  FLastLoadCancelled:= False;

  if not SameText(AEntry.FilePath, FFilePath) then
  begin
    // Opening another book is an Open: the same unsaved-changes guard as File >
    // Open. A failed save returns False too, so the edits are never thrown away;
    // SaveBook has already put the reason on the status bar.
    if not ConfirmDiscard then
      Exit;
    // Tell LoadFile's auto-select which row to pick (fix wave, Important 2) --
    // so it loads the TARGET block instead of row 0, avoiding a wasted proptree
    // fetch when the target is not first in the new book's FRules list.
    FPendingSelectEntry   := AEntry;
    FHasPendingSelectEntry:= True;
    try
      LoadFile(AEntry.FilePath);
    finally
      FHasPendingSelectEntry:= False;
    end;
  end; // if

  Hdr:= HeaderIndexFor(FBook, AEntry);
  if Hdr < 0 then
  begin
    SetError(Format('%s is catalogued in %s but no #convert for it was found there. ' + 'The index is stale -- press "Rescan rules".',
      [TypeName, ExtractFileName(if AEntry.FilePath <> '' then AEntry.FilePath else FFilePath)]));
    Exit;
  end;

  Sel:= -1;
  for k:= 0 to FRules.Items.Count - 1 do
    if Integer(FRules.Items[k].Data) = Hdr then begin Sel:= k; Break; end;
  if Sel >= 0 then
  begin
    { "Already loaded" is FActiveHdr = Hdr -- the fact LoadGridForBlock itself
      stamps -- not Items[Sel].Selected. Selected stopped answering that question
      once it could be set by THREE paths (a plain click, this routine's own
      ItemIndex:= below, and LoadFile's auto-select-first-rule, revived by A4,
      2026-09-20): a cross-book double-click whose target book has exactly one
      rule for the class now runs LoadFile -> RefreshRulesList -> auto-select ->
      RulesSelectItem -> LoadGridForBlock (load #1, which sets FActiveHdr) before
      this routine gets to look -- so the old Items[Sel].Selected test read True
      from that auto-select and loaded a second time (fix round 1,
      review-task-1.md Important 1). FActiveHdr is immune to who did the
      selecting.
      Selected is still the right test INSIDE this guard, for the other branch:
      TCustomListView.SetItemIndex sets Items[Value].Selected:= True itself,
      firing LVN_ITEMCHANGED -> RulesSelectItem -> LoadGridForBlock, so when the
      grid does not yet hold Hdr and the row is not already selected, assigning
      ItemIndex is enough on its own. Only when the row IS already selected does
      ItemIndex:= become a no-op (VCL does not refire the event for an unchanged
      selection), so that case still needs the direct call. }
    if FActiveHdr <> Hdr then
    begin
      if FRules.Items[Sel].Selected then
        LoadGridForBlock(Hdr)
      else
        FRules.ItemIndex:= Sel; // fires RulesSelectItem -> LoadGridForBlock, once
    end;
    FRules.Items[Sel].Focused := True;
    FRules.SetFocus;
  end
  else
    // The rule exists in the model but the list is filtered, so no row shows it.
    // Load the grid directly rather than leaving the user staring at the old block.
    LoadGridForBlock(Hdr);

  Sites:= DuplicateSitesFor(TypeName);
  if Sites > 1 then
    Extra:= Format(' -- %d rules convert %s; this is the first. Double-click the class to choose.', [Sites, TypeName])
  else
    Extra:= '';
  if not FLastLoadCancelled then // keep LoadGridForBlock's "load cancelled" on screen
    SetStatus(Format('Opened the rule for %s -- %s, line %d.', [TypeName, ExtractFileName(AEntry.FilePath), AEntry.LineNo]) + Extra);
  Result:= True;
end; // function

{ Reachable even when the class has exactly one rule already -- see FBtnAddRule's
  field comment for why that button has to exist. Same "set From, clear To,
  wait for New Conversion" ending as the "no rule yet" branch of
  FormTypeDblClick and the crNew branch of its chooser case. }
procedure TConvRulesForm.DoAddRuleForSelectedClass(Sender: TObject);
var
  i: Integer;
begin
  i:= SelectedRowIndex;
  if i < 0 then
    Exit;
  FCbFrom.Text     := FFormTypeRows[i].TypeName;
  FSelectedFormType:= FFormTypeRows[i].TypeName;
  RefreshRulesList;
  FCbTo.Text:= '';
  SetStatus(Format('From set to %s. Pick a To class, then "Conversion > New Conversion".', [FFormTypeRows[i].TypeName]));
end; // procedure

procedure TConvRulesForm.ToggleFormTypeSkip(Sender: TObject);
var
  i: Integer;
  k: Integer;
begin
  i:= SelectedRowIndex;
  if i < 0 then
    Exit;
  FFormTypeRows[i].Skipped:= not FFormTypeRows[i].Skipped;
  SaveSkipList;
  RefreshFormTypes;
  // Re-selecting by ROW, not by the old list slot: the refresh may have moved the
  // row (a re-sort, or the search box hiding/revealing others), so k must come
  // from ListIndexForRow rather than reusing the pre-refresh list index.
  k:= ListIndexForRow(FVisibleRows, i);
  if k >= 0 then
    FFormTypeList.ItemIndex:= k;
end;

{ The user ticked or cleared a row's box. Checked means "we are not converting
  this class" -- the decision is the user's, so it is saved immediately rather
  than at some later Save the user may never reach. }
procedure TConvRulesForm.FormTypeCheckClick(Sender: TObject);
var
  i: Integer;
begin
  i:= SelectedRowIndex;
  if i < 0 then
    Exit;
  FFormTypeRows[i].Skipped:= FFormTypeList.Checked[FFormTypeList.ItemIndex];
  SaveSkipList;
  RefreshFormTypes;
end; // procedure

procedure TConvRulesForm.FormTypeDrawItem(AControl: TWinControl; AIndex: Integer; ARect: TRect; AState: TOwnerDrawState);
const
  // The text inset, shared by TextOut and the skipped strikethrough's MoveTo/
  // LineTo -- was the same 4px literal written three separate times, each with
  // its own now-removed magic-literal suppression note (A11, 2026-09-20
  // whole-branch review, Minor 13).
  TEXT_INSET_X = 4;
  TEXT_INSET_Y = 1;
var
  LB    : TCheckListBox;
  Row   : TFormTypeRow ;
  S     : string       ;
  RowIdx: Integer       ;
  State : TRowState     ;
begin
  LB:= TCheckListBox(AControl);
  LB.Canvas.FillRect(ARect);
  RowIdx:= ResolveSelectedRow(FVisibleRows, AIndex, Length(FFormTypeRows));
  if RowIdx < 0 then
    Exit;
  Row:= FFormTypeRows[RowIdx];

  // The text itself (origin/mark/name/count/ruled-by) is DescribeFormTypeRow
  // (ConvRules.FormTypes.pas) -- a pure function with its own tests, since this
  // unit is outside the tests project's compile closure. Colour and the
  // skipped strikethrough are VCL painting and stay here.
  S    := DescribeFormTypeRow(Row);
  State:= RowState(Row); // computed once (A11) -- was called again below

  // Three states, three renderings. Before 2026-09-20 "already ruled" and
  // "filtered out" were the same grey, so the list could not answer the one
  // question it is for: what is still to do.
  if not (odSelected in AState) then
  case State of
    rsSkipped: LB.Canvas.Font.Color:= StyleServices.GetSystemColor(clGrayText);
    rsRuled  : LB.Canvas.Font.Color:= TDLTheme.Semantic(dscOk);
  else
    LB.Canvas.Font.Color:= StyleServices.GetSystemColor(clWindowText); // LB.Font.Color is the plain black of Windows, unreadable in a dark style
  end;

  var Inset: Integer:= LB.ScaleValue(TEXT_INSET_X);
  LB.Canvas.TextOut(ARect.Left + Inset, ARect.Top + LB.ScaleValue(TEXT_INSET_Y), S);
  if State = rsSkipped then
  begin
    // Struck out, so "we decided against this" reads differently from "dimmed
    // because it is selected elsewhere".
    var Y: Integer:= ARect.Top + (ARect.Height div 2);
    LB.Canvas.Pen.Color:= clGrayText;
    LB.Canvas.MoveTo(ARect.Left + Inset, Y);
    LB.Canvas.LineTo(ARect.Left + Inset + LB.Canvas.TextWidth(S), Y);
  end;
end; // procedure

function TConvRulesForm.ExpandUnitSiblings(const APaths: TArray<string>): TArray<string>;
var
  seen: TStringList;
  P   : string     ;
  Sib : string     ;
  Ext : string     ;

  procedure Take(const APath: string);
  begin
    if (Trim(APath) = '') or (not TFile.Exists(APath)) then
      Exit;
    if seen.IndexOf(APath) >= 0 then
      Exit;
    seen.Add(APath);
    Result:= Result + [APath];
  end;

begin
  Result:= nil;
  seen:= TStringList.Create;
  try
    seen.CaseSensitive:= False;
    for P in APaths do
    begin
      Take(P);
      Ext:= LowerCase(ExtractFileExt(P));
      if Ext = '.pas' then
        Sib:= ChangeFileExt(P, '.dfm')
      else if Ext = '.dfm' then
        Sib:= ChangeFileExt(P, '.pas')
      else
        Sib:= '';
      Take(Sib);
    end; // for
  finally
    seen.Free;
  end; // try
end; // begin

procedure TConvRulesForm.SetLastFormDir(const ADir: string);
var
  Reg: TRegistry;
begin
  if Trim(ADir) = '' then
    Exit;
  FLastFormDir:= ADir;
  // Same policy as the theme: a locked HKCU costs the NEXT session's convenience,
  // never this session's work, so it is not worth an error dialog.
  Reg:= TRegistry.Create(KEY_READ or KEY_WRITE);
  try
    try
      Reg.RootKey:= HKEY_CURRENT_USER;
      if Reg.OpenKey(EDITOR_REG_KEY, True) then
        Reg.WriteString(EDITOR_REG_FORMDIR, ADir);
    except
      // Same precedent as SetThemePref: say it once, do not raise. Callers set the
      // dir BEFORE loading a form, so the load's own status supersedes this line --
      // which is why it is safe to report here at all.
      on E: ERegistryException do
        SetStatus('Folder remembered for this session only, not saved: ' + E.Message);
    end; // try
  finally
    Reg.Free;
  end; // try
end; // procedure

function TConvRulesForm.PickFormFiles(out AFiles: TArray<string>): Boolean;
var
  Dlg: TOpenDialog;
begin
  Result:= False;
  AFiles:= nil;
  Dlg:= TOpenDialog.Create(Self);
  try
    Dlg.Filter:= 'Delphi form and source (*.dfm;*.pas)|*.dfm;*.pas|'
      + 'Form files (*.dfm)|*.dfm|Source (*.pas)|*.pas|All files (*.*)|*.*';
    Dlg.Options:= Dlg.Options + [ofAllowMultiSelect, ofFileMustExist];
    // Resume where the user was: --form's folder on the first browse of a debug
    // run, otherwise wherever they browsed last. A folder that no longer exists is
    // ignored by TOpenDialog rather than being an error.
    if (FLastFormDir <> '') and TDirectory.Exists(FLastFormDir) then
      Dlg.InitialDir:= FLastFormDir;
    if not RunNativeDialog(function: Boolean begin Result:= Dlg.Execute; end) then
      Exit;
    AFiles:= ExpandUnitSiblings(Dlg.Files.ToStringArray);
    if Length(AFiles) > 0 then
      SetLastFormDir(ExtractFileDir(AFiles[0]));
    Result:= Length(AFiles) > 0;
  finally
    Dlg.Free;
  end; // try
end; // function

{ Put a NON-PROJECT unit into the From Unit box.

  PickFormFiles already runs the dialog, expands the .pas/.dfm sibling pair and
  remembers the folder, so this only has to choose which half to show and select
  it. It picks the .pas: the engine derives the .dfm from whatever it is given,
  and the .pas is the name a user recognises as "the unit".

  The path is ADDED to the combo's item list rather than just assigned to its
  Text, because CbLoadUnits rebuilds that list on the first drop-down and a
  free-typed Text would be discarded there -- leaving the box looking populated
  while "Fill From-classes" no longer had a path to resolve. }
procedure TConvRulesForm.DoBrowseFromUnit(Sender: TObject);
var
  Files: TArray<string>;
  Pick : string        ;
  Idx  : Integer       ;
begin
  if not PickFormFiles(Files) then
    Exit;
  if Length(Files) = 0 then
    Exit;

  Pick:= '';
  for var F in Files do
    if SameText(ExtractFileExt(F), '.pas') then
    begin
      Pick:= F;
      Break;
    end;
  if Pick = '' then Pick:= Files[0]; // a .dfm with no .pas sibling is still usable

  Idx:= FCbUnit.Items.IndexOf(Pick);
  if Idx < 0 then
    Idx:= FCbUnit.Items.Add(Pick);
  FCbUnit.ItemIndex:= Idx;
  // Setting ItemIndex in code does not fire OnSelect (VCL only raises it for a user
  // pick), so the harvest is called by hand: browsing IS picking a unit.
  var UsesNote: string:= HarvestUnitFile(Pick);
  SetStatus(Format('From Unit: %s (outside the project) -- %d used unit(s) on the Unit Rules tab; ' + '"Fill From-classes" adds its form components.%s',
    [ExtractFileName(Pick), Length(FUnitCandidates), UsesNote]));
end; // procedure

procedure TConvRulesForm.DoOpenForm(Sender: TObject);
var
  Files: TArray<string>;
begin
  if FTabs.ActivePage = FTabUnits then
  begin
    DoAddSource(Sender); // Unit Rules tab: Open... harvests used units instead
    Exit;
  end;
  if PickFormFiles(Files) then
    LoadFormFiles(Files);
end;

procedure TConvRulesForm.DoExamine(Sender: TObject);
var
  Files: TArray<string>;
begin
  if PickFormFiles(Files) then
    LoadFormFiles(Files);
end;

procedure TConvRulesForm.LoadFormFiles(const AFiles: TArray<string>);
var
  Dfms     : TArray<string>        ;
  Pass     : TArray<string>        ;
  Bad      : TArray<string>        ;
  Paths    : TArray<string>        ;
  U        : TUsageSet             ;
  L        : TPropLeaf             ;
  F        : string                ;
  FromBare : string                ;
  DotPos   : Integer               ;
begin
  // NO "select a conversion first" gate. The form-types panel exists to CHOOSE a
  // From class, so loading a form has to work before any rule is selected. Only
  // the property-usage half below needs an active rule; the type harvest does not.
  if Length(AFiles) = 0 then
    Exit;
  FUsedFiles:= AFiles;

  // LGuard is scoped to this nested block only, so the wait cursor comes back down
  // before ShowUsageReport's modal report below -- that dialog waits on the user,
  // which is not what an hourglass should be shown over.
  begin
    var LGuard: IInterface:= HourGlass;
    Dfms:= nil; Pass:= nil; Bad:= nil;
    for F in FUsedFiles do
    try
      if SameText(ExtractFileExt(F), '.dfm') then
        Dfms:= Dfms + [TSourceFile.ReadAllText(F)]
      else
        Pass:= Pass + [TSourceFile.ReadAllText(F)];
    except
      on E: Exception do Bad:= Bad + [ExtractFileName(F)];
    end;

    HarvestFormTypes(Dfms);
  end; // if

  { The same .pas texts answer "which units does this form pull in" -- harvest them
    into the Unit Rules tab as CANDIDATES, each marked with the clause it was written
    in.

    Harvested HERE, ABOVE the no-active-rule exit below, because the Unit Rules tab is
    about the UNIT and not about the selected conversion. It used to sit after that
    exit, so examining a form without a rule selected left the tab empty and gave no
    reason why.

    Scanned PER FILE and merged, never over the concatenated text: the section latch
    is per-unit, so one file's `implementation` would otherwise mislabel the next
    file's interface clause. First occurrence wins across files, as it does within
    one. Deliberately additive -- nothing here touches FBook, so Examine stays the
    read-only action it says it is, and RefreshUnitList does the "already ruled"
    filtering. }
  HarvestUsedUnits(Pass);

  if FActiveHdr < 0 then
  begin
    FExamineInfo:= Format(
      'Examined %d file(s): %d type(s) listed on the left. ' + 'Select a conversion to also mark its used From properties.', [Length(FUsedFiles), Length(FFormTypeRows)]);
    if Length(Bad) > 0 then
      FExamineInfo:= FExamineInfo + ' Unreadable: ' + string.Join(', ', Bad);
    SetStatus(FExamineInfo);
    Exit;
  end;

  Paths:= nil;
  for L in FFromTree.Leaves do
    Paths:= Paths + [L.Path];

  // A DFM always writes the BARE class name ('object X: TabcToggleBtn'), never a
  // unit-qualified one, but FBook's FromType may be qualified -- strip any prefix
  // up to and including the last '.' before handing it to ComputeUsage.
  FromBare:= FBook.Nodes[FActiveHdr].FromType;
  DotPos:= LastDelimiter('.', FromBare);
  if DotPos > 0 then
    FromBare:= Copy(FromBare, DotPos + 1, MaxInt);

  begin
    var LUsageGuard: IInterface:= HourGlass;
    U:= ComputeUsage(Dfms, Pass, FromBare, Paths);
  end;

  FUsedProps:= U.Names;

  // (the unit harvest now runs ABOVE the no-active-rule exit -- see the note there)

  FExamineInfo:= Format(
    'Examined %d file(s): %d of %d From properties used; ' + '%d unit(s) offered on the Unit Rules tab.',
    [U.DfmCount + U.PasCount, Length(U.Names), Length(Paths), Length(FUnitCandidates)]);
  // Held back by the receiver filter -- say so in the status bar, not only in the modal
  // report, so the count is visible after the dialog has been dismissed.
  if Length(U.Loose) > 0 then
    FExamineInfo:= FExamineInfo + Format(' %d name(s) held back (unknown receiver).', [Length(U.Loose)]);
  if Length(Bad) > 0 then
    FExamineInfo:= FExamineInfo + ' Unreadable: ' + string.Join(', ', Bad);
  SetStatus(FExamineInfo);
  FGrid.Invalidate;
  RefreshUnitList; // draws the harvested units as candidate rows
  UpdateMenuEnabled; // "Clear marks" is gated on there BEING an examination

  if (Length(U.Missing) > 0) or (Length(U.Loose) > 0) then
    ShowUsageReport(U.Missing, U.Loose);
end; // procedure

{ Drop the current examination -- the session-state fields only (green marks AND the
  harvested unit candidates); the rule model itself is untouched. }
procedure TConvRulesForm.DoClearExamine(Sender: TObject);
begin
  FUsedProps     := nil;
  FUsedFiles     := nil;
  FUnitCandidates:= nil;
  FUsedUnitRefs  := nil; // cleared WITH the candidates: a section for a unit that is
                         // no longer listed is state nothing can reach or refresh.
  FExamineInfo:= '';
  FSelectedFormType:= ''; // clear the type filter on the rules list
  FGrid.Invalidate;
  RefreshUnitList; // takes the candidate rows back off the Unit Rules tab
  RefreshRulesList; // refresh to show all rules again (no type filter)
  UpdateMenuEnabled; // nothing left to clear -> "Clear marks" goes back down
  SetStatus('Examination cleared.');
end;

{ Small read-only report window, two sections, either of which may be empty.

  MISSING: used names the examined files reference that match no leaf of the active From
  tree -- expected to be rare, and worth surfacing since it usually means the indexer's
  proptree is missing something real.

  LOOSE: names seen in a .pas as '.Name' on a receiver that is NOT one of this form's
  instances of the From class. They are NOT marked used, and this report is the only place
  they appear -- which is the point. The receiver filter exists to stop another class's
  '.Popup' painting a row green, but a filter that silently discarded what it rejected
  would trade visible false positives for INVISIBLE false negatives, and a property this
  conversion really does touch through a local alias or a loop variable would simply stop
  being mentioned. Listing them keeps that judgement with the user. }
procedure TConvRulesForm.ShowUsageReport(const AMissing, ALoose: TArray<string>);
var
  F   : TForm  ;
  Memo: TMemo  ;
  Btn : TButton;
  N   : string ;
begin
  F:= TForm.CreateScaledNew(Self, 0);
  TDLTheme.ApplyToForm(F);
  try
    F.Caption    := 'Examine -- names not accounted for';
    F.Width      := ScaleToFont(F, 520);  // dl:ok large-magic-number@fb6e -- REVIEWED 2026-12-25 IDEDPI28: a fixed place or size at 96 dpi
    F.Height     := ScaleToFont(F, 420);  // dl:ok large-magic-number@07aa -- REVIEWED 2026-12-25 IDEDPI28: a fixed place or size at 96 dpi
    F.Position   := poOwnerFormCenter;
    F.BorderStyle:= bsSizeable;

    Btn:= TButton.Create(F);
    Btn.Parent := F      ; Btn.Align      := alBottom;
    Btn.Caption:= 'Close'; Btn.ModalResult:= mrOk;

    Memo:= TMemo.Create(F);
    Memo.Parent    := F;
    Memo.Align     := alClient;
    Memo.ReadOnly  := True;
    Memo.ScrollBars:= ssBoth;
    Memo.WordWrap  := False;
    TDLTheme.ApplyCodeFont(Memo.Font, Memo.CurrentPPI, 9);  // dl:ok magic-literal@e975 -- REVIEWED 2026-12-25 IDEDPI28: a fixed place or size at 96 dpi
    if Length(AMissing) > 0 then
    begin
      Memo.Lines.Add(Format('%d name(s) used in the examined files have no row in this grid:', [Length(AMissing)]));
      Memo.Lines.Add('');
      for N in AMissing do
        Memo.Lines.Add('  ' + N);
    end;

    if Length(ALoose) > 0 then
    begin
      if Length(AMissing) > 0 then
        Memo.Lines.Add('');
      Memo.Lines.Add(Format('%d name(s) appear in the .pas on a receiver that is NOT one of', [Length(ALoose)]));
      Memo.Lines.Add('this form''s instances of the From class. They are NOT marked used.');
      Memo.Lines.Add('Usually another component''s property of the same name -- but check,');
      Memo.Lines.Add('since a local alias or a loop variable also lands here:');
      Memo.Lines.Add('');
      for N in ALoose do
        Memo.Lines.Add('  ' + N);
    end;

    F.ShowModal;
  finally
    F.Free;
  end; // try
end; // procedure

{ FGrid.OnDrawCell -- owns ALL cell painting once FGrid.DefaultDrawing is False.
  A data row (ARow > 0) whose From path is in FUsedProps paints green, EXCEPT when
  it is the selected cell/row: selection must stay visible on a marked row, so
  gdSelected always wins and paints the normal highlight colour instead.

  Every colour goes through StyleServices.GetSystemColor rather than the raw cl*
  constant. DefaultDrawing = False keeps the style engine out of this canvas, so
  without that indirection the grid would keep painting the system light palette
  under a dark style. The marking itself is derived from the ACTIVE window colour
  (ConvRules.Theme.ExamineRowColor) so it stays a visible tint on either ground
  instead of a fixed pale green that vanishes on dark. }
procedure TConvRulesForm.GridDrawCell(Sender: TObject; ACol, ARow: Integer; Rect: TRect; State: TGridDrawState);
var
  Cv : TCanvas;
  Win: TColor ;
begin
  Cv:= FGrid.Canvas;
  Win:= StyleServices.GetSystemColor(clWindow);
  if (ARow > 0) and (gdSelected not in State)
     and (Length(FUsedProps) > 0)
     and IsRowUsed(PathOfGridCell(FGrid.Cells[0, ARow]), FUsedProps) then
    // ColorToRGB: under the system style GetSystemColor hands back the clWindow
    // CONSTANT ($FF0000xx), whose bytes are an index, not channels -- tinting that
    // would produce nonsense. Real styles already return RGB, where it is a no-op.
    Cv.Brush.Color:= TColor(ExamineRowColor(Integer(ColorToRGB(Win)), FThemeMode)) // dl-theme:ok REVIEWED 2026-12-23 EXETHEME25: derived from the style's own window colour, tinted per mode (ConvRules.Theme)
  else if gdSelected in State then
    Cv.Brush.Color:= StyleServices.GetSystemColor(clHighlight)
  else if gdFixed in State then
    Cv.Brush.Color:= StyleServices.GetSystemColor(clBtnFace)
  else
    Cv.Brush.Color:= Win;

  if gdSelected in State then
    Cv.Font.Color:= StyleServices.GetSystemColor(clHighlightText)
  else
    Cv.Font.Color:= StyleServices.GetSystemColor(clWindowText);

  // A validation mark on the row's #link shows in the cast AND the glyph column as a
  // prefix (a bad G-expression is reported on the link's line, so the mark belongs
  // beside the expression too) -- painted only: the cell TEXT stays the cast / the
  // expression, which DoAssign and friends read.
  var CellText: string:= FGrid.Cells[ACol, ARow];
  if (ARow > 0) and (ACol in [GRID_CAST_COL, GRID_GLYPH_COL]) then
  begin
    var E: Integer:= 0;
    var W: Integer:= 0;
    // The G[count] link is no grid row of its own (ruling R4): RowMarkNodes adds it in
    // the glyph column of the row it shares a From with.
    var MarkNodes: TArray<TRuleNode>:= RowMarkNodes(ARow, ACol);
    var HasCountLink: Boolean:= Length(MarkNodes) > 1;
    MarksText(MarkNodes, E, W);
    // An empty glyph cell gets no bare prefix (the cast column already carries the
    // link's mark) -- unless the marks are the hidden count link's, shown nowhere else.
    if (ACol = GRID_GLYPH_COL) and (CellText = '') and not HasCountLink then
    begin
      E:= 0;
      W:= 0;
    end;
    if E + W > 0 then
    begin
      CellText:= (if E > 0 then MARK_ERROR_PREFIX else MARK_WARN_PREFIX) + CellText;
      if not (gdSelected in State) then
        Cv.Font.Color:= if E > 0 then TDLTheme.Semantic(dscError) else TDLTheme.Semantic(dscWarn);
    end;
  end;

  Cv.FillRect(Rect);
  Cv.TextRect(Rect, Rect.Left + FGrid.ScaleValue(2), Rect.Top + FGrid.ScaleValue(2), CellText);
end; // procedure

{ Align the highlighted To leaf to the From side: select the From-grid row whose
  property has the SAME last-segment name (case-insensitive), so the two sides can
  be assigned by name. Reports when no From property carries that name. }
procedure TConvRulesForm.DoFindInFrom(Sender: TObject);
var
  toName: string ;
  r     : Integer;
begin
  if FActiveHdr < 0 then
  begin
    SetStatusAfterCancel('Select or create a rule first.');
    Exit;
  end;
  if FPool.ItemIndex < 0 then
  begin SetStatus('Highlight a To leaf in the pool (right) first.'); Exit; end;
  toName:= LeafNameOf(PathOfGridCell(FPool.Items[FPool.ItemIndex]));
  for r:= 1 to FGrid.RowCount - 1 do
    if SameText(LeafNameOf(PathOfGridCell(FGrid.Cells[0, r])), toName) then
    begin
      FGrid.Row:= r; // the Row setter scrolls the cell into view
      SetStatus(Format('From row matching "%s": %s', [toName, FGrid.Cells[0, r]]));
      Exit;
    end;
  SetStatus(Format('No From property named "%s" in this rule.', [toName]));
end; // procedure

{ Toggle a pool type-narrowing: first press restricts the pool to leaves whose
  TYPE matches the highlighted leaf (e.g. only Boolean targets); a second press
  clears it. Cleared automatically when a different rule is loaded. }
procedure TConvRulesForm.DoOnlyType(Sender: TObject);
var
  T: string;
begin
  if FActiveHdr < 0 then
  begin
    SetStatusAfterCancel('Select or create a rule first.');
    Exit;
  end;
  if FPoolTypeFilter <> '' then
  begin
    FPoolTypeFilter:= '';
    FMiOnlyType.Checked:= False;
    RefreshPool;
    SetStatus('Pool type filter cleared.');
    Exit;
  end;
  if FPool.ItemIndex < 0 then
  begin SetStatus('Highlight a To leaf whose type to filter by.'); Exit; end;
  T:= TypeOfCell(FPool.Items[FPool.ItemIndex]);
  if T = '' then begin SetStatus('That leaf has no resolved type to filter by.'); Exit; end;
  FPoolTypeFilter:= T;
  FMiOnlyType.Checked:= True;
  RefreshPool;
  SetStatus(Format('Pool narrowed to type "%s".', [T]));
end; // procedure

{ ---- conditional #mapping rules ---------------------------------------------

  A #mapping is FILE-scope and reaches a block only through an #apply, so both
  helpers below read the WHOLE book for the clauses but only the ACTIVE BLOCK for
  which mappings are in force. The folding itself lives in ConvRules.Mappings; this
  window just asks. }

function TConvRulesForm.ActiveAppliedNames: TArray<string>;
begin
  if FActiveHdr < 0 then
    Exit(nil);
  Result:= AppliedMappingNames(FBook.NodesInBlock(FActiveHdr));
end;

function TConvRulesForm.ActiveConditionals: TArray<TConditionalFrom>;
begin
  if FActiveHdr < 0 then
    Exit(nil);
  Result:= ConditionalFromPaths(FBook.Nodes.ToArray, ActiveAppliedNames);
end;

{ "Mappings..." -- open the conditional-mapping editor for ONE named #mapping and
  splice the result back into the book.

  The name is asked for with InputQuery rather than a second picker window: the
  file's existing names are listed in the prompt, so an unrecognised name reads as
  "create this one" instead of silently editing the wrong mapping.

  Three things happen on the way back in, and each of them is why this is not just
  a ShowModal call:
   * the mapping's OLD lines are replaced by the new ones, because the editor
     rewrites the whole mapping as one unit. The splice itself lives in
     TRuleBook.ReplaceMapping, which is where its rules (where a brand-new mapping
     lands, why the deletes run descending) are written down and tested.
   * FActiveHdr is re-derived from the header NODE, since inserting above it moves
     its index.
   * the #apply is added when it is missing. Without it the mapping is authored,
     validated and completely inert, and the grid would show nothing at all. }
procedure TConvRulesForm.DoMappings(Sender: TObject);
var
  Names  : TArray<string>   ;
  Name   : string           ;
  Prompt : string           ;
  Own    : TArray<TRuleNode>;
  Hdr    : TRuleNode        ;
  N      : TRuleNode        ;
  Applied: Boolean          ;
begin
  if FActiveHdr < 0 then
  begin
    SetStatusAfterCancel('Select or create a rule first.');
    Exit;
  end;

  Names:= MappingNames(FBook.Nodes.ToArray);

  // Default to the mapping this block already applies, else the first one in the file.
  Name:= '';
  for N in FBook.NodesInBlock(FActiveHdr) do
    if (N.Kind = rnkApply) and (N.ApplyName <> '') then begin Name:= N.ApplyName; Break; end;
  if (Name = '') and (Length(Names) > 0) then
    Name:= Names[0];

  Prompt:= 'Mapping name -- an existing one, or a new name to create:';
  if Length(Names) > 0 then
    Prompt:= Prompt + sLineBreak + 'In this file: ' + string.Join(', ', Names);
  if not InputQuery('Mappings', Prompt, Name) then
    Exit;
  Name:= Trim(Name);
  if Name = '' then begin SetStatus('No mapping name given.'); Exit; end;

  // The mapping's lines as they stand -- borrowed, the book still owns them; they are
  // the editor's seed.
  Own:= FBook.MappingNodesNamed(Name);

  Hdr:= FBook.Nodes[FActiveHdr];
  if not TMappingForm.EditMapping(Self, Name, Own, FEngine, FToTree, Hdr.ToType) then
  begin
    SetStatus(Format('Mapping "%s" unchanged.', [Name]));
    Exit;
  end;
  // Own now holds FRESH nodes owned by this method until ReplaceMapping takes them.

  // The splice itself is the BOOK's job, not the window's: the index arithmetic (delete
  // descending, insert at the first freed slot, file scope for a brand-new mapping) is
  // model surgery, and the two data-loss bugs this feature shipped with were both in
  // exactly that seam.
  FBook.ReplaceMapping(Name, Own);

  // Inserting above the header moved it, so the index must be re-derived from the NODE.
  FActiveHdr:= FBook.Nodes.IndexOf(Hdr);

  Applied:= False;
  for N in FBook.NodesInBlock(FActiveHdr) do
    if (N.Kind = rnkApply) and SameText(N.ApplyName, Name) then
    begin Applied:= True; Break; end;
  if not Applied then
  begin
    N:= TRuleNode.Create;
    N.Kind     := rnkApply;
    N.ApplyName:= Name;
    N.Dirty    := True;
    FBook.Nodes.Insert(FActiveHdr + 1, N);
  end;

  LoadGridForBlock(FActiveHdr);
  SyncRawFromModel;
  RefreshRulesList;
  SetStatus(Format('Mapping "%s": %d line(s) written%s.', [Name, Length(Own), IfThen(Applied, '', ' and #apply added to this conversion')]));
end; // procedure

{ Target surface changed (DFM published <-> PAS public+fields): remember the new
  --min-visibility and re-fetch the active rule's From/To trees at that surface. }
procedure TConvRulesForm.SurfaceChanged(Sender: TObject);
begin
  if FCbSurface.ItemIndex = 1 then
    FSurfaceMinVis:= 'public'
  else
    FSurfaceMinVis:= 'published';
  if FActiveHdr >= 0 then
    LoadGridForBlock(FActiveHdr);
  if FSurfaceMinVis = 'public' then
    SetStatusAfterCancel('Surface: PAS -- public props + public fields (public targets tagged PAS-only).')
  else
    SetStatusAfterCancel('Surface: DFM -- published (DFM-streamable) props only.');
end; // procedure

procedure TConvRulesForm.ProbeStartupCapabilities;
begin
  var LCaps  : TArray<string>;
  var LParsed: Boolean;
  var LCode  : Integer:= FEngine.CapabilityProbeTimed(LCaps, LParsed);
  var LCached: Boolean;
  var LNote  : string:= StartupProbeVerdict(LCode, LParsed, LCached);
  FBookDepthOk         := MatchText(CAPABILITY_BOOK_DEPTH, LCaps);
  FEngine.ProgressLines:= MatchText(CAPABILITY_PROGRESS_LINES, LCaps);
  FMigrateOk           := MatchText(CAPABILITY_MIGRATE_MEMBERS, LCaps);
  FMigrateIdOk         := MatchText(CAPABILITY_MIGRATE_IDENTIFIERS, LCaps);
  ApplyMigrateCapability;
  FStartupProbed:= LCached;
  if LCached then
    FProbeFailedAt:= 0
  else
    FProbeFailedAt:= GetTickCount64;
  if LNote <> '' then
    SetError(LNote + ' Capabilities are re-checked on the next engine action.');
end;

procedure TConvRulesForm.RefreshDepthControl;
begin
  if StartupProbeDue(FStartupProbed, FProbeFailedAt, GetTickCount64, (FTreeLoads > 0) or EditorBusy(FTreeLoads, Screen.Cursor = crHourGlass)) then
    ProbeStartupCapabilities;
  // A pending wheel step belongs to the book on screen before this refresh, never the next one.
  FDepthTimer.Enabled:= False;
  FDepthPending:= False;
  SyncDepthCombo;
  FCbDepth.Enabled  := FBookDepthOk;
  FCbDepth.Hint     := if FBookDepthOk then DEPTH_HINT else DEPTH_HINT_UNSUPPORTED;
  FLblDepthNote.Font.Color:= TDLTheme.Semantic(dscError);
  case FBook.DepthState of
    bdsAbsent:
    begin
      FLblDepthNote.Caption   := '(default)';
      FLblDepthNote.Font.Color:= StyleServices.GetSystemColor(clWindowText); // seFont is off: resolve the style's text colour here
    end;
    bdsValid:
    begin
      FLblDepthNote.Caption   := '(from book)';
      FLblDepthNote.Font.Color:= StyleServices.GetSystemColor(clWindowText); // seFont is off: resolve the style's text colour here
    end;
    bdsInvalid:
      FLblDepthNote.Caption:= Format('(book value invalid -- pick a depth to repair it; the engine uses %d)', [BOOK_DEPTH_DEFAULT]);
    bdsDuplicate:
      FLblDepthNote.Caption:= '(several #depth lines -- the engine rejects this book; pick a depth to repair it)';
  end; // case
end; // procedure

procedure TConvRulesForm.PrepareEngineForTrees;
begin
  // --depth only for an engine that understands it: an older one rejects the flag.
  FEngine.TreeDepth:= if FBookDepthOk then FBook.Depth else 0;
end;

procedure TConvRulesForm.DepthChanged(Sender: TObject);
var
  D  : Integer  ;
  Hdr: TRuleNode;
begin
  FDepthPending:= False;
  if FCbDepth.ItemIndex < 0 then
    Exit; // no selection (an invalid / duplicate book awaiting a pick): nothing was picked
  D:= FCbDepth.ItemIndex + BOOK_DEPTH_MIN;
  // An explicit pick is recorded -- the default on a book without #depth too (owner
  // decision, 2026-10-04) -- unless the book already holds exactly that one valid
  // value. On a duplicate / invalid book the write IS the repair (ruling R11).
  if not FBook.DepthPickWrites(D) then
    Exit;
  // Capture the active block's NODE: an inserted or deleted #depth shifts #convert indexes.
  Hdr:= nil;
  if (FActiveHdr >= 0) and (FActiveHdr < FBook.Nodes.Count) then
    Hdr:= FBook.Nodes[FActiveHdr];
  FBook.SetDepth(D);
  if Hdr <> nil then
    FActiveHdr:= FBook.Nodes.IndexOf(Hdr);
  RefreshRulesList; // FRules' Item.Data header indices are stale after an insert
  SyncRawFromModel;
  RefreshDepthControl;
  UpdateMenuEnabled;
  if FActiveHdr >= 0 then
    LoadGridForBlock(FActiveHdr);
  SetStatus(Format('Tree depth %d for this book -- unsaved; File > Save keeps it.', [D]));
end; // procedure

{ Windows does not promise the order of CBN_SELCHANGE and CBN_CLOSEUP for a pick
  from the open list, so both paths may reach DepthChanged for one pick; the
  second finds the book already holding the value and returns without a reload. }
procedure TConvRulesForm.DepthComboChange(Sender: TObject);
begin
  if FDepthCancelled then
    Exit; // the list was dismissed (Esc): a SELCHANGE for the revert is not a pick
  FDepthPending:= True;
  FDepthTimer.Enabled:= False;
  if FCbDepth.DroppedDown then
    Exit; // stepping through the open list: OnCloseUp commits the final pick
  FDepthTimer.Enabled:= True; // restart: the last of a run of steps commits
end;

procedure TConvRulesForm.DepthComboCloseUp(Sender: TObject);
begin
  FDepthTimer.Enabled:= False;
  if FDepthCancelled then
  begin
    // An explicit cancel never modifies the book, not even as a repair. Any
    // notification still on its way for this close-up is dropped too: the queued
    // reset runs after them.
    FDepthPending:= False;
    SyncDepthCombo;
    TThread.ForceQueue(nil,
      procedure
      begin
        FDepthCancelled:= False;
        FDepthPending  := False;
        FDepthTimer.Enabled:= False;
        // A SELCHANGE after the close-up may have moved the combo again.
        SyncDepthCombo;
      end);
    Exit;
  end;
  if not FDepthPending then
    Exit; // opening and closing the list without a pick changes nothing
  if DepthCommitBlocked then
    FDepthTimer.Enabled:= True // picked during a load: commit once it is over
  else
    DepthChanged(FCbDepth);
end;

procedure TConvRulesForm.DepthTimerFire(Sender: TObject);
begin
  if not FDepthPending then
  begin
    FDepthTimer.Enabled:= False;
    Exit;
  end;
  // Deferred, still armed: a commit is a tree reload, and running it inside a load's
  // message pump or a modal window nests loads or edits a book about to be replaced.
  if DepthCommitBlocked then
    Exit;
  FDepthTimer.Enabled:= False;
  DepthChanged(FCbDepth);
end;

procedure TConvRulesForm.DepthComboWndProc(var AMsg: TMessage);
var
  LCode: Word;
begin
  LCode:= 0;
  if AMsg.Msg = CN_COMMAND then
    LCode:= TWMCommand(AMsg).NotifyCode;
  case LCode of
    CBN_DROPDOWN:
    begin
      FDepthDropped  := True;
      FDepthCancelled:= False;
    end;
    CBN_SELENDOK, CBN_SETFOCUS:
      FDepthCancelled:= False; // SETFOCUS: belt and braces against a stale cancel
    CBN_SELENDCANCEL:
      // A drop-down-list combo also sends this on EVERY focus loss with the list
      // CLOSED (kill-focus hides the list before checking it is visible), and no
      // CBN_CLOSEUP follows. Only a cancel of an OPEN list counts.
      if FDepthDropped then
        FDepthCancelled:= True;
  end; // case
  try
    FDepthComboWndProc(AMsg); // CBN_CLOSEUP reaches DepthComboCloseUp in here
  finally
    // Even when the close-up's commit raises (DepthChanged -> LoadGridForBlock): a
    // flag left set would turn every later focus loss into a cancel.
    if LCode = CBN_CLOSEUP then
      FDepthDropped:= False;
  end;
end;

function TConvRulesForm.DepthCommitBlocked: Boolean;
begin
  // A modal TForm makes itself the active form; a common dialog (Open / Save) does
  // not, but disables this window like every modal does.
  // A menu or popup-menu loop dispatches WM_TIMER too: FMenuOpen covers the main
  // menu (WM_ENTERMENULOOP reaches this form); a TPopupMenu's loop is owned by
  // VCL's PopupList window, so the thread's GUI state is asked as well.
  Result:= (FTreeLoads > 0) or FMenuOpen or InMenuLoop or (Screen.ActiveForm <> Self) or not IsWindowEnabled(Handle);
end;

function TConvRulesForm.RunLongCallTracked(const ATitle: string; const AWork: TStreamingWork): Integer;
begin
  var LOuter: string:= FBusyTitle; // a long call inside another one's message pump
  FBusyTitle:= ATitle;
  Inc(FTreeLoads);
  try
    Result:= RunWithProgressDialog(ATitle, AWork);
  finally
    Dec(FTreeLoads);
    FBusyTitle:= LOuter;
  end; // try
end;

function TConvRulesForm.RunProbeCallTracked(const ATitle: string; AShowAfterMs, AAskAfterMs: Cardinal; const AQuestion: TFunc<string>; const AWork: TStreamingWork; out AGaveUp: Boolean): Integer;
begin
  var LOuter: string:= FBusyTitle; // as RunLongCallTracked: busy for the InputGate while it runs
  FBusyTitle:= ATitle;
  Inc(FTreeLoads);
  try
    Result:= RunWithWaitQuestion(ATitle, AShowAfterMs, AAskAfterMs, AQuestion, AWork, AGaveUp);
  finally
    Dec(FTreeLoads);
    FBusyTitle:= LOuter;
  end; // try
end;

procedure TConvRulesForm.WMSetCursor(var Msg: TWMSetCursor);
var
  LPos : TPoint;
  LRect: TRect;
begin
  var LOnConvert: Boolean:= False;
  var LWnd: NativeUInt:= if FConvertTab <> nil then FConvertTab.ConvertButtonWnd else 0;
  if (LWnd <> 0) and GetCursorPos(LPos) and GetWindowRect(HWND(LWnd), LRect) then
    LOnConvert:= PtInRect(LRect, LPos);
  // N1: the press is about to be dropped (the editor is disabled under the progress
  // window); report it once the operation that holds the window has written its status.
  if ConvertClickLost(SmallInt(Msg.HitTest), Msg.MouseMsg, FBusyTitle, LOnConvert) then
  begin
    FLostClickTitle:= FBusyTitle;
    FLostCommand   := LOST_COMMAND_CONVERT;
    FLostClickTimer.Enabled:= True;
  end;
  inherited;  // dl:ok inherited-bare@246d -- REVIEWED 2026-10-23 a message method has no named ancestor method; DefWindowProc keeps the beep and the progress window's flash
end;

procedure TConvRulesForm.LostClickTimerFire(Sender: TObject);
begin
  // DRV-2b: not DepthCommitBlocked -- its Screen.ActiveForm test held the notice back while
  // another application was active (a progress window that closed in the background).
  if LostNoticeDeferred(FTreeLoads, FMenuOpen or InMenuLoop, IsWindowEnabled(Handle), Screen.Cursor = crHourGlass) then
    Exit; // still armed: a modal (a C8 prompt, another load), a menu or an hourglass section is up
  FLostClickTimer.Enabled:= False;
  if FLostClickTitle = '' then
    Exit;
  SetError(LostCommandStatus(FLblStatus.Caption, FLostCommand, FLostClickTitle));
  FLostClickTitle:= '';
  FLostCommand   := '';
end;

procedure TConvRulesForm.AppMessage(var Msg: TMsg; var Handled: Boolean);
begin
  if not HandleAllocated then
    Exit;
  // chainform: a modal of ours (Rule chains) disables the main form, yet its loop still
  // dispatches a WM_COMMAND queued for it -- refuse that like an engine wait's.
  var LMainEnabled: Boolean:= IsWindowEnabled(Handle);
  var LBusy: Boolean:= GateBusy(FTreeLoads, Screen.Cursor = crHourGlass, LMainEnabled);
  var LInMain: Boolean:= (Msg.hwnd <> 0) and (GetAncestor(Msg.hwnd, GA_ROOT) = Handle);
  var LVerdict: TGateVerdict:= GateVerdictFor(Msg.message, LBusy, LInMain, GateTargetClass(Msg.hwnd));
  if LVerdict = gvPass then
    Exit;
  Handled:= True;
  // The first refusal is reported; more clicks under the same busy work add nothing.
  if (LVerdict = gvRefuse) and (FLostClickTitle = '') then
  begin
    FLostCommand   := CommandName(GateTargetCaption(Msg));
    // Under a modal of ours (no engine wait), name that dialog as the busy work.
    var LWaitTitle: string:= FBusyTitle;
    if (LWaitTitle = '') and not LMainEnabled and (Screen.ActiveForm <> nil) and (Screen.ActiveForm <> Self) then
      LWaitTitle:= Screen.ActiveForm.Caption;
    FLostClickTitle:= BusyTitleFor(LWaitTitle, FLblStatus.Caption);
    FLostClickTimer.Enabled:= True;
  end;
end;

procedure TConvRulesForm.NativeLoopMessage(var AMsg: TMsg);
begin
  if not HandleAllocated then
    Exit;
  var LInMain: Boolean:= (AMsg.hwnd <> 0) and (GetAncestor(AMsg.hwnd, GA_ROOT) = Handle);
  var LVerdict: TGateVerdict:= NativeLoopVerdict(AMsg.message, NativeDialogUp, LInMain, GateTargetClass(AMsg.hwnd));
  if LVerdict = gvPass then
    Exit;
  // As AppMessage: the first refusal is reported; LostNoticeDeferred holds it while the dialog disables the editor.
  if (LVerdict = gvRefuse) and (FLostClickTitle = '') then
  begin
    FLostCommand   := CommandName(GateTargetCaption(AMsg));
    FLostClickTitle:= NATIVE_DIALOG_BUSY_TITLE;
    FLostClickTimer.Enabled:= True;
  end;
  AMsg.message:= WM_NULL; // the dialog's loop dispatches a no-op: the command never runs
end;

const
  /// <summary>GetClassName buffer: a Win32 window class name is at most 256 characters.</summary>
  CLASS_NAME_MAX = 256;

function TConvRulesForm.GateTargetClass(AWnd: HWND): string;
var
  LBuf : array[0..CLASS_NAME_MAX - 1] of Char;
  LCtl : TWinControl;
  LWnd : HWND;
begin
  Result:= '';
  if AWnd = 0 then
    Exit;
  if GetClassName(AWnd, LBuf, Length(LBuf)) > 0 then
    Result:= string(PChar(@LBuf));
  // A cx grid's site, a combo's inner edit: the owner is the nearest VCL control above.
  LWnd:= AWnd;
  while (LWnd <> 0) and (LWnd <> Handle) do
  begin
    LCtl:= FindControl(LWnd);
    if LCtl <> nil then
      Exit(LCtl.ClassName);
    LWnd:= GetParent(LWnd);
  end;
end;

function TConvRulesForm.GateTargetCaption(const AMsg: TMsg): string;
var
  LItem: TMenuItem  ;
  LCtl : TWinControl;
  LWnd : HWND       ;
begin
  Result:= '';
  if (AMsg.message = WM_COMMAND) and (AMsg.lParam = 0) then
  begin
    // A menu item (an accelerator would carry 1 in HiWord(wParam): there are none here).
    LItem:= nil;
    if Menu <> nil then
      LItem:= Menu.FindItem(LoWord(AMsg.wParam), fkCommand);
    if LItem <> nil then
      Result:= LItem.Caption;
    Exit;
  end;
  LWnd:= AMsg.hwnd;
  if AMsg.message = WM_COMMAND then
    LWnd:= HWND(AMsg.lParam); // a control notification names the control in lParam
  LCtl:= FindControl(LWnd);
  if LCtl is TButton then
    Result:= TButton(LCtl).Caption;
end;

procedure TConvRulesForm.SyncDepthCombo;
begin
  FCbDepth.ItemIndex:= FBook.DepthComboIndex;
end;

function TConvRulesForm.InMenuLoop: Boolean;
var
  LInfo: TGUIThreadInfo;
begin
  LInfo:= Default(TGUIThreadInfo);
  LInfo.cbSize:= SizeOf(LInfo);
  Result:= GetGUIThreadInfo(GetCurrentThreadId, LInfo)
    and ((LInfo.flags and (GUI_INMENUMODE or GUI_POPUPMENUMODE or GUI_SYSTEMMENUMODE)) <> 0);
end;

procedure TConvRulesForm.CommitPendingDepth;
begin
  if not FDepthPending then
    Exit;
  FDepthTimer.Enabled:= False;
  if FTreeLoads > 0 then
    FDepthTimer.Enabled:= True // never nest a load: the timer commits after it
  else
    DepthChanged(FCbDepth);
end;

{ Create or update the #link mapping ToPath <- FromPath in the active block,
  choosing a default cast from the leaf types (identity when same type). Shared by
  the manual Assign and the Auto-Match pass. Does NOT touch the grid/UI -- callers
  refresh. Assumes CanCast(AFromType, AToType) was already checked.
  The link's glyph expression (C10) survives a re-assign: only LinkTo and Cast
  change. DoAssign never re-assigns a glyph link, or a From with several links
  (ConvRules.Glyph.GlyphAssignBlock refuses first); Auto-Match only fills From
  leaves that have no link. }
procedure TConvRulesForm.AssignLink(const AFromPath, AToPath, AFromType, AToType: string);
var
  Link    : TRuleNode ;
  i       : Integer   ;
  insertAt: Integer   ;
  Casts   : TCastFnSet;
  C       : TCastFn   ;
begin
  Link:= FindLinkForFrom(AFromPath);
  if Link = nil then
  begin
    Link:= TRuleNode.Create;
    Link.Kind    := rnkLink;
    Link.LinkFrom:= AFromPath;
    Link.Dirty   := True;
    insertAt:= FActiveHdr + 1;
    for i:= FActiveHdr + 1 to FBook.Nodes.Count - 1 do
    begin
      if FBook.Nodes[i].Kind = rnkConvert then
        Break;
      insertAt:= i + 1;
    end;
    FBook.Nodes.Insert(insertAt, Link);
  end; // if
  Link.LinkTo:= AToPath;
  Link.Dirty := True;

  // identity (same family or same type) -> no cast; else the first valid cast
  if SameFamily(AFromType, AToType) or SameText(AFromType, AToType) then
    Link.Cast:= ''
  else
  begin
    Casts:= ValidCasts(AFromType, AToType);
    Link.Cast:= '';
    for C:= Low(TCastFn) to High(TCastFn) do
      if C in Casts then begin Link.Cast:= CastFnName(C); Break; end;
    if Link.Cast = '' then
      Link.Cast:= ClassCastName(AFromType, AToType); // library class cast (e.g. AssignGraphic)
  end;
end; // procedure

{ Fill the conversion catalog for the From property on ARow.

  Answers "what can this become?", which no other call in this editor can: every
  cast API takes BOTH types because its caller already had them. Read-only -- the
  actual target is still chosen in the pool, because only the pool knows which
  leaves are still UNASSIGNED, and a target already linked must not be offered
  twice.

  Lives HERE, below PathOfGridCell, because that is an implementation-section
  function: called from above its definition it is simply undeclared. }
procedure TConvRulesForm.RefreshConvOptions(ARow: Integer);
var
  FromPath: string;
  FromType: string;
  Opts    : TArray<TConvOption>;
  O       : TConvOption;
begin
  if FConvList = nil then
    Exit;
  FConvList.Items.BeginUpdate;
  try
    FConvList.Items.Clear;
    FConvOpts:= nil;
    if (ARow < 1) or (ARow >= FGrid.RowCount) then
    begin
      FLblConv.Caption:= 'Can convert to: (select a From row)';
      Exit;
    end;
    FromPath:= PathOfGridCell(FGrid.Cells[0, ARow]);
    FromType:= LeafType(FFromTree, FromPath);
    if IsUnknownType(FromType) then
    begin
      // Say WHICH of the two it is. "no conversions" over an unresolved type
      // reads as "this property converts to nothing", which is a different and
      // much more discouraging claim than "I could not resolve its type".
      FLblConv.Caption:= Format('Can convert to: %s -- type unresolved', [FromPath]);
      Exit;
    end;
    Opts:= ConversionsFor(FromType, FCastDefs, FEnumDefs);
    FConvOpts:= Opts;
    for O in Opts do
      FConvList.Items.Add(ConvOptionText(O));
    FConvCaption:= Format('Can convert to: %s (%s) -- %d option(s)',
      [FromPath, FromType, Length(Opts)]);
    FLblConv.Caption:= FConvCaption;
  finally
    FConvList.Items.EndUpdate;
  end;
end;

{ C1: selecting an option shows its Detail after the caption and as the list's hint
  (ConvOptionHint); no selection restores the caption. }
procedure TConvRulesForm.ConvListClick(Sender: TObject);
var
  LHint: string;
begin
  LHint:= '';
  if (FConvList.ItemIndex >= 0) and (FConvList.ItemIndex < Length(FConvOpts)) then
    LHint:= ConvOptionHint(FConvOpts[FConvList.ItemIndex]);
  FLblConv.Caption:= if LHint <> '' then FConvCaption + ' -- ' + LHint else FConvCaption;
  FConvList.Hint:= if LHint <> '' then LHint + sLineBreak + FConvHintBase else FConvHintBase;
end;

procedure TConvRulesForm.DoAssign(Sender: TObject);
var
  FromPath: string ;
  ToPath  : string ;
  Row     : Integer;
  LCases  : Integer;
  FromType: string ;
  ToType  : string ;
begin
  if FActiveHdr < 0 then
  begin
    SetStatusAfterCancel('Select or create a rule first.');
    Exit;
  end;
  if FPool.ItemIndex < 0 then begin SetStatus('Pick a To property from the pool (right) first.'); Exit; end;
  Row:= FGrid.Row;
  if Row < 1 then begin SetStatus('Pick a From row in the grid (left) first.'); Exit; end;

  FromPath:= PathOfGridCell(FGrid.Cells[0, Row]);
  ToPath:= PathOfGridCell(FPool.Items[FPool.ItemIndex]);
  if (FromPath = '') or (ToPath = '') then
    Exit;

  // Exactly the rule DoAutoMatch applies to the same rows: a From leaf an applied
  // #mapping already decides conditionally is spoken for, even though it has no #link.
  // Writing an unconditional #link beside it leaves TWO rules claiming one source
  // property, and nothing downstream catches that -- RefreshPool withholds its targets
  // and RefreshGrid labels it '<conditional: N cases>', but ValidateMappings is never
  // run over the whole book, so the clash would ship silently.
  LCases:= ConditionalCasesOf(ActiveConditionals, FromPath);
  if LCases > 0 then
  begin
    SetError(Format(
        'Blocked: %s is already decided by an applied #mapping (%d case(s)). '
          + 'Edit that mapping instead -- a #link here would claim the same source property '
          + 'a second time, unconditionally.',
        [FromPath, LCases]));
    Exit;
  end;

  // C10: AssignLink retargets the FIRST link of this From. On a glyph link that would
  // keep the expression against a new target; with several links it would move one
  // the grid does not show. Refuse and name the link instead.
  var LGlyphBlock: string:= GlyphAssignBlock(ActiveLinks, FromPath);
  if LGlyphBlock <> '' then
  begin
    SetError(LGlyphBlock);
    Exit;
  end;

  FromType:= LeafType(FFromTree, FromPath);
  ToType  := LeafType(FToTree  , ToPath  );
  // If one side's type is unknown (inherited from an unresolved parent), infer it
  // from the other side -- a same-named property is the same inherited member.
  ResolveUnknownTypes(FromType, ToType);

  if not LeafWritable(FToTree, ToPath) then
  begin
    SetError(Format('Blocked: %s is read-only -- not a valid assignment target.', [ToPath]));
    Exit;
  end;

  if not CanCast(FromType, ToType) then
  begin
    SetError(Format('Blocked: cannot map %s (%s) to %s (%s) -- no known cast.', [FromPath, FromType, ToPath, ToType]));
    Exit;
  end;

  AssignLink(FromPath, ToPath, FromType, ToType);
  { toType is the RESOLVED type (ResolveUnknownTypes may have inferred it from the
    From side), so this cell can show a type where a bare FToTree lookup would not. }
  FGrid.Cells[1, Row]:= PropCellText(ToPath, ToType);
  FGrid.Cells[2, Row]:= FindLinkForFrom(FromPath).Cast;
  RefreshPool;
  SyncRawFromModel;
  RefreshRulesList;
  // RefreshPool consumed the highlighted leaf, so FPool.ItemIndex is now -1 -- but
  // rebuilding the list does NOT fire FPool.OnClick, so nothing else re-gates and
  // "Assign" would stay enabled over a selection that no longer exists.
  UpdateMenuEnabled;
  SetStatus(Format('Assigned %s <- %s%s', [ToPath, FromPath, IfThen(FindLinkForFrom(FromPath).Cast <> '', ' : ' + FindLinkForFrom(FromPath).Cast, '')]));
end; // procedure

{ Auto-Match: for every UNassigned From leaf, if exactly ONE unassigned To leaf
  matches by leaf-name (case-insensitive) AND is castable, create the #link. Skips
  ambiguous names (more than one candidate) so the user resolves those by hand. }
procedure TConvRulesForm.DoAutoMatch(Sender: TObject);
var
  fromLeaf   : TPropLeaf                   ;
  toLeaf     : TPropLeaf                   ;
  fromName   : string                      ;
  toName     : string                      ;
  candidate  : TPropLeaf                   ;
  nCand      : Integer                     ;
  nMatched   : Integer                     ;
  assignedTo : TDictionary<string, Boolean>;
  toNameCount: TDictionary<string, Integer>;
  cnt        : Integer                     ;
  L          : TRuleNode                   ;
  matchType  : string                      ;
  conds      : TArray<TConditionalFrom>    ;

  function LeafName(const APath: string): string;
  begin
    Result:= APath;
    if LastDelimiter('.', Result) > 0 then
      Result:= Copy(Result, LastDelimiter('.', Result) + 1, MaxInt);
  end;

begin
  var LGuard: IInterface:= HourGlass;
  if FActiveHdr < 0 then
  begin
    SetStatusAfterCancel('Select or create a rule first.');
    Exit;
  end;
  nMatched:= 0;
  conds   := ActiveConditionals;
  assignedTo := TDictionary<string, Boolean>.Create;
  toNameCount:= TDictionary<string, Integer>.Create;
  try
    for L in ActiveLinks do
      if L.LinkTo <> '' then
        assignedTo.AddOrSetValue(LowerCase(L.LinkTo), True);
    // Count each To leaf's LAST-SEGMENT name across the WHOLE tree (global
    // uniqueness). A last-segment auto-match is only safe when the name is unique;
    // otherwise the greedy assigned-pool depletion below pairs infrastructure-noise
    // leaves (dozens of '.Components', '.Owner', ...) arbitrarily.
    for toLeaf in FToTree.Leaves do
    begin
      if not toLeaf.IsWritable then Continue; // read-only leaves are never targets
      toName:= LowerCase(LeafName(toLeaf.Path));
      if toNameCount.TryGetValue(toName, cnt) then
        toNameCount[toName]:= cnt + 1
      else
        toNameCount.Add(toName, 1);
    end;

    for fromLeaf in FFromTree.Leaves do
    begin
      // skip From leaves already mapped
      if FindLinkForFrom(fromLeaf.Path) <> nil then
        Continue;
      // A leaf an applied #mapping decides conditionally is mapped too, just not by a
      // #link. Auto-matching one on top would add a second, UNCONDITIONAL answer for
      // the same source property -- the two rules would then both claim it.
      if ConditionalCasesOf(conds, fromLeaf.Path) > 0 then
        Continue;
      fromName:= LowerCase(LeafName(fromLeaf.Path));

      // PASS 1 -- an EXACT full-path match (From.path == To.path) is unambiguous
      // even when the leaf NAME repeats in nested sub-objects. This is what makes
      // top-level AllowAllUp/Down/ShowHint auto-pick: TcxButton has 14 leaves whose
      // last segment is "AllowAllUp" (Colors.Button.AllowAllUp, ...), but only ONE
      // whose full path is exactly "AllowAllUp".
      nCand:= 0; candidate:= Default(TPropLeaf); matchType:= '';
      for toLeaf in FToTree.Leaves do
      begin
        if not toLeaf.IsWritable then
          Continue;
        if assignedTo.ContainsKey(LowerCase(toLeaf.Path)) then
          Continue;
        if not SameText(toLeaf.Path, fromLeaf.Path) then
          Continue;
        var fT: string:= fromLeaf.TypeName;
        var tT: string:= toLeaf  .TypeName;
        ResolveUnknownTypes(fT, tT);
        if CanCast(fT, tT) then
        begin
          Inc(nCand);
          candidate:= toLeaf;
        end;
      end; // for

      // PASS 2 -- only when no exact-path match exists, fall back to matching by the
      // LAST path segment, still requiring a UNIQUE castable candidate.
      // PASS 2 fires ONLY when the From name is GLOBALLY UNIQUE among To
      // last-segments -- an ambiguous name (noise) is never auto-paired.
      if (nCand = 0) and toNameCount.TryGetValue(fromName, cnt) and (cnt = 1) then
        for toLeaf in FToTree.Leaves do
        begin
          if not toLeaf.IsWritable then
            Continue;
          if assignedTo.ContainsKey(LowerCase(toLeaf.Path)) then
            Continue;
          toName:= LowerCase(LeafName(toLeaf.Path));
          if fromName <> toName then
            Continue;
          var fT: string:= fromLeaf.TypeName;
          var tT: string:= toLeaf  .TypeName;
          ResolveUnknownTypes(fT, tT);
          if CanCast(fT, tT) then
          begin
            Inc(nCand);
            candidate:= toLeaf;
          end;
        end; // for

      if nCand = 1 then
      begin
        var fT: string:= fromLeaf .TypeName;
        var tT: string:= candidate.TypeName;
        ResolveUnknownTypes(fT, tT);
        AssignLink(fromLeaf.Path, candidate.Path, fT, tT);
        assignedTo.AddOrSetValue(LowerCase(candidate.Path), True);
        Inc(nMatched);
      end;
    end; // for
  finally
    assignedTo.Free;
    toNameCount.Free;
  end; // try

  // reload the grid to reflect the new assignments
  LoadGridForBlock(FActiveHdr);
  SyncRawFromModel;
  RefreshRulesList;
  SetStatusAfterCancel(Format('Auto-Match: %d unambiguous assignment(s) created.', [nMatched]));
end; // begin

{ New Conversion: read From/To from the pickers, verify both resolve to indexed
  classes, append a fresh #convert block, load it (populates the grid + To pool),
  then run Auto-Match so the obvious mappings are pre-filled. }
function TConvRulesForm.ChooseTargetForNewRule(const AFrom, ATo: string; ACompletingStub: Boolean): Boolean;
var
  RuledEntry  : TRuleCatalogEntry;
  Folder      : string           ;
  RuleFileName: string           ;
  NewPath     : string           ;
  OpenBook    : string           ;
begin
  Result:= False;

  { The catalog is normally built when a form is examined. Nothing guarantees that
    happened: opening a book and pressing New Conversion straight away is an ordinary
    way to use this editor, and the catalog would then be EMPTY -- so FindRuleForType
    would answer "not ruled" for every type and this guard would never fire.

    Observed 2026-09-09 driving the real UI: TTable, which IS ruled, sailed past the
    duplicate prompt because no form had been examined. Build it on demand instead;
    the scan is a folder read, not an engine call. }
  if Length(FCatalog) = 0 then
    RescanRulesFolder(nil);

  { A rule for this type may already exist elsewhere in the folder, and authoring a
    second one produces exactly the duplicate FindDuplicates reports. Offer the
    existing rule FIRST.

    Deliberately not a hard refusal. The user may be replacing a rule on purpose, and
    a tool that simply says no gets worked around in ways nobody can see. The DEFAULT
    is the safe act and the cost of the other one is stated. }
  if (not ACompletingStub) and FindRuleForType(FCatalog, AFrom, RuledEntry) then
  begin
    // Owner ruling 2026-09-20 (Task 11, SameBookDups): several rules per class are
    // NORMAL across books -- only two rules for one class in the SAME book cannot
    // both apply. This prompt is where every R3.5 "add another To" action lands,
    // so its wording and default must match that ruling rather than treating a
    // routine cross-book pair as a defect.
    var SameBook: Boolean:= (FFilePath <> '') and SameFileNormalised(RuledEntry.FilePath, FFilePath);
    var Choice: Integer;
    if SameBook then
      Choice:= MessageDlg(
          Format('%s already has a rule in %s (line %d) -- the SAME book you have open. '
            + 'One book cannot convert one class two ways.' + sLineBreak + sLineBreak
            + 'Yes = open that rule and edit it.' + sLineBreak
            + 'No  = write a second rule anyway; move or delete one before this catalog is clean.',
            [AFrom, ExtractFileName(RuledEntry.FilePath), RuledEntry.LineNo]),
          mtConfirmation, [mbYes, mbNo, mbCancel], 0, mbYes)
    else
      Choice:= MessageDlg(
          Format('%s already has a rule in %s (line %d), in a different book.' + sLineBreak + sLineBreak
            + 'Yes = open that rule.' + sLineBreak
            + 'No  = add another rule for %s here -- several rules per class across books are normal.',
            [AFrom, ExtractFileName(RuledEntry.FilePath), RuledEntry.LineNo, AFrom]),
          mtConfirmation, [mbYes, mbNo, mbCancel], 0, mbNo);
    case Choice of
      mrCancel: Exit;
      mrYes   :
      begin
        FCbFrom.Text:= AFrom;
        OpenOwningRule(AFrom); // one implementation, shared with the double-click
        Exit;
      end;
    end; // case
  end; // if

  { A rule may live in an existing book or in a file of its own; selective
    Compose picks the rules a job needs out of multi-rule books, so neither is
    "the" shape any more. Atomization was retired 2026-09-09 -- the default is
    now to append to the book that is open, with a new file still one click
    away. RULE_FILE_NAME_FMT still names that new file: owner ruling 1c is open. }
  Folder:= Trim(FRulesFolder);
  if Folder = '' then
    Folder:= ExtractFilePath(FFilePath);
  RuleFileName:= RuleFileNameFor(AFrom, ATo);
  if FFilePath = '' then
    OpenBook:= '(none yet)'
  else
    OpenBook:= ExtractFileName(FFilePath);

  if (not ACompletingStub) and (Folder <> '') and (RuleFileName <> '') then
  case MessageDlg(
      Format('Where should the %s -> %s rule go?' + sLineBreak + sLineBreak + 'Yes = append to the open book, %s' + sLineBreak + 'No  = start a NEW file, %s', [AFrom, ATo, OpenBook, RuleFileName]),
      mtConfirmation, [mbYes, mbNo, mbCancel], 0) of
    mrCancel: Exit;
    { mrYes is unhandled ON PURPOSE: it falls through to the append below,
        which is now the default. mrNo starts a new file. }
    mrNo :
    begin
      // FFilePath is about to point somewhere else and the open book may hold
      // unsaved edits. Ask BEFORE touching FBook: clearing first and prompting
      // afterwards would destroy the very edits the prompt is about.
      if (FFilePath <> '') and (FBook.Nodes.Count > 0) and HasUnsavedEdits then
      case MessageDlg(
          Format('Start %s?' + sLineBreak + sLineBreak + 'Yes = save %s first.' + sLineBreak + 'No  = DISCARD any unsaved edits in it.', [RuleFileName, ExtractFileName(FFilePath)]),
          mtConfirmation, [mbYes, mbNo, mbCancel], 0) of
        mrCancel: Exit;
        mrYes   :
          if not DoSave(nil) then
          begin
            SetError('New file not started: the save failed, so your edits are ' + 'still only in this editor and nothing on disk changed.');
            Exit;
          end;
      end; // case

      // UniqueRulePath never returns an existing path: DoSave OVERWRITES, so a
      // colliding name would silently replace a sibling rule file.
      NewPath:= UniqueRulePath(Folder, RuleFileName);
      FBook.Clear;
      RefreshDepthControl; // bypasses LoadText: the combo still shows the OLD book's depth otherwise
      FSnapshot:= FBook.Snapshot; // the new book starts clean: only the rule about to be added makes it dirty
      FValidatePending:= nil;
      FFilePath:= NewPath;
      FLblFile.Caption:= NewPath;
      FUtf16BomNoted:= False;
      SetBookLevel(tlAscii7); // a new book, as File > New
      FSavedLevel:= FBookLevel;
      FActiveHdr:= -1;
      RefreshRulesList;
      RefreshUnitList;
      // The file is created by the UNCHANGED save routine, never here. If no link
      // is ever assigned, DoSave refuses and no empty file appears.
      SetStatus(Format('New file: %s. It is not on disk until you Save.', [ExtractFileName(NewPath)]));
    end; // case
  end; // case

  Result:= True;
end; // function

procedure TConvRulesForm.DoNewConversion(Sender: TObject);
var
  fromT         : string   ;
  toT           : string   ;
  tree          : TProptree;
  Err           : string   ;
  FromNote      : string   ;
  ToNote        : string   ;
  Notes         : string   ;
  Hdr           : TRuleNode;
  newHdrIdx     : Integer  ;
  CompletingStub: Boolean  ;
begin
  var LGuard: IInterface:= HourGlass;
  CommitPendingDepth; // before the class checks and ChooseTargetForNewRule's prompts
  fromT:= Trim(FCbFrom.Text);
  toT  := Trim(FCbTo  .Text);
  if (fromT = '') or (toT = '') then
  begin
    SetError('Pick (or type) both a From and a To class in the top pickers.');
    Exit;
  end;

  SetStatus(Format('Resolving %s and %s ...', [fromT, toT]));
  Application.ProcessMessages;
  tree:= Default(TProptree);
  PrepareEngineForTrees;
  if not FEngine.GetProptree(fromT, tree, Err, FromNote) or (Length(tree.Leaves) = 0) then
  begin
    if FEngine.LastCancelled then // a cancel is not an unindexed class
      SetStatus(Format('New conversion cancelled while checking the From class %s -- nothing was created.', [fromT]))
    else
      SetError(Format('From class "%s" is not indexed (no properties found). %s', [fromT, Err]));
    Exit;
  end;
  if not FEngine.GetProptree(toT, tree, Err, ToNote) or (Length(tree.Leaves) = 0) then
  begin
    if FEngine.LastCancelled then // a cancel is not an unindexed class
      SetStatus(Format('New conversion cancelled while checking the To class %s -- nothing was created.', [toT]))
    else
      SetError(Format('To class "%s" is not indexed (no properties found). %s', [toT, Err]));
    Exit;
  end;

  // Completing a From-only stub is NOT authoring a second rule -- it finishes the
  // one already here -- so neither guard below applies to it.
  CompletingStub:= (FActiveHdr >= 0) and (FActiveHdr < FBook.Nodes.Count)
     and (FBook.Nodes[FActiveHdr].Kind = rnkConvert)
     and (Trim(FBook.Nodes[FActiveHdr].ToType) = '')
     and SameText(Trim(FBook.Nodes[FActiveHdr].FromType), fromT);

  if not ChooseTargetForNewRule(fromT, toT, CompletingStub) then
    Exit;

  // If the SELECTED rule is a From-only stub whose From matches the picker, SET
  // ITS To in place (the "assign a To to a Fill From-classes row" flow) instead of
  // creating a duplicate. Otherwise append a fresh #convert block.
  if CompletingStub then
  begin
    FBook.Nodes[FActiveHdr].ToType:= toT;
    FBook.Nodes[FActiveHdr].Dirty := True;
    newHdrIdx:= FActiveHdr;
  end
  else
  begin
    // append a blank line + a new #convert header at the end of the model
    if FBook.Nodes.Count > 0 then
    begin
      var Blank: TRuleNode:= TRuleNode.Create; Blank.Kind:= rnkBlank; Blank.Raw:= '';
      FBook.Add(Blank);
    end;
    Hdr:= TRuleNode.Create;
    Hdr.Kind    := rnkConvert;
    Hdr.FromType:= fromT;
    Hdr.ToType  := toT;
    Hdr.Dirty   := True;
    FBook.Add(Hdr);
    newHdrIdx:= FBook.Nodes.Count - 1;
  end; // else

  // A replacement brings its unit rules with it: #unuse the From type's unit and
  // #use the To type's, unless the book already says so. They are atomic -- the
  // engine decides at apply time whether each unit is still needed, already
  // present, or has to move to the interface. Done BEFORE the list refresh and
  // selection below, so the grid still loads once; the inserts shift every
  // #convert index, so the new header is re-found by NODE.
  var NewHdr: TRuleNode:= FBook.Nodes[newHdrIdx];
  var UnitRules: TArray<string>:= AddDerivedUnitRules([newHdrIdx]);
  newHdrIdx:= FBook.Nodes.IndexOf(NewHdr);

  RefreshRulesList;
  // select the target rule (also fires LoadGridForBlock)
  FLastLoadCancelled:= False; // only the load below counts
  var Sel: Integer:= -1;
  for var k:= 0 to FRules.Items.Count - 1 do
    if Integer(FRules.Items[k].Data) = newHdrIdx then begin Sel:= k; Break; end;
  if Sel >= 0 then
  begin
    FRules.ItemIndex:= Sel;
    FRules.Items[Sel].Selected:= True;
  end
  else
    LoadGridForBlock(newHdrIdx);
  // A cancelled load leaves no trees to match against (and no active block).
  var LLoadCancelled: Boolean:= FLastLoadCancelled;

  // pre-fill the obvious matches
  if not LLoadCancelled then
    DoAutoMatch(nil);
  SyncRawFromModel;
  // This is where a bare class name typed into a picker is first resolved, so it is
  // also where an FMX-vs-VCL tie has to be said out loud -- the tree behind every
  // auto-match just made may belong to the other framework.
  Notes:= '';
  if FromNote <> '' then
    Notes:= Notes + '  ' + FromNote;
  if ToNote <> '' then
    Notes:= Notes + '  ' + ToNote;
  if Length(UnitRules) > 0 then
    Notes:= Notes + '  Unit rules added: ' + string.Join(', ', UnitRules) + '.';
  if LLoadCancelled then
    SetStatus(Format('Conversion %s -> %s set, but its property-tree load was cancelled, so nothing was auto-matched. Select the rule to load it.', [fromT, toT]) + Notes)
  else
    SetStatus(Format('Conversion %s -> %s set and auto-matched. Review, then Save.', [fromT, toT]) + Notes);
end; // procedure

procedure TConvRulesForm.DoUnassign(Sender: TObject);
var
  Row     : Integer  ;
  FromPath: string   ;
  Link    : TRuleNode;
begin
  if FActiveHdr < 0 then
    Exit;
  Row:= FGrid.Row;
  if Row < 1 then
    Exit;
  FromPath:= PathOfGridCell(FGrid.Cells[0, Row]);
  Link:= FindLinkForFrom(FromPath);
  if Link = nil then begin SetStatus('That From row has no assignment.'); Exit; end;
  // Read BEFORE Remove: the book owns its nodes, and Remove frees this one.
  var LHadGlyph: Boolean:= Link.GlyphExpr <> '';
  // remove the link node from the model
  FBook.Nodes.Remove(Link);
  // A G[count] link left with no image link from this From is an engine error, and
  // as the From's first link it would take over this grid row: it goes too.
  var LDropped: string:= DropOrphanCountLink(FromPath);
  // Re-read the row from the model: a later link from this From (a hand-ordered block
  // that put the G[count] link first, or a second plain link) now shows here.
  RefreshGrid;
  if Row < FGrid.RowCount then
    FGrid.Row:= Row;
  RefreshPool;
  SyncRawFromModel;
  RefreshRulesList;
  UpdateMenuEnabled; // same reason as DoAssign: the pool list was rebuilt
  if LDropped <> '' then
    SetStatus('Unassigned ' + FromPath + ' -- its glyph expression and ' + LDropped + ' went with it')
  else if LHadGlyph then
    SetStatus('Unassigned ' + FromPath + ' -- its glyph expression went with it')
  else
    SetStatus('Unassigned ' + FromPath);
end; // procedure

{ C10: removes the block's G[count] link from AFromPath when NO image link from that
  From is left (OrphanedCountLink, K = 0 -- one of several image links going keeps
  it). Returns the removed link as '#link To <- From G[count]', or '' when nothing
  was removed. }
function TConvRulesForm.DropOrphanCountLink(const AFromPath: string): string;
var
  LCount: TRuleNode;
begin
  Result:= '';
  LCount:= OrphanedCountLink(ActiveLinks, AFromPath);
  if LCount = nil then
    Exit;
  Result:= Format('#link %s <- %s %s', [LCount.LinkTo, LCount.LinkFrom, LCount.GlyphExpr]);
  FBook.Nodes.Remove(LCount);
end;

{ C10 E6: the selected grid row's link gets its glyph expression from the dialog.
  Decisions (the live check, the block rules, the count-target suggestion, which
  count link exists) are ConvRules.Glyph's; this only moves text between the nodes
  and the dialog. The G[count] link is managed here too (ruling R4): the box is
  checked and reads 'Keep' when the block already has one from this From, and
  unchecking it removes that link. }
procedure TConvRulesForm.DoGlyphExpr(Sender: TObject);
var
  Row      : Integer;
  FromPath : string;
  Link     : TRuleNode;
  Opts     : TGlyphDialogOptions;
  AddCount : Boolean;
  Existing : TRuleNode;
  CountLink: TRuleNode;
  ToPaths  : TArray<string>;
  Extra    : string;
  i        : Integer;
begin
  if FActiveHdr < 0 then
  begin
    SetStatusAfterCancel('Select or create a rule first.');
    Exit;
  end;
  Row:= FGrid.Row;
  if Row < 1 then
  begin
    SetStatus('Pick a From row in the grid (left) first.');
    Exit;
  end;
  FromPath:= PathOfGridCell(FGrid.Cells[0, Row]);
  Link:= FindLinkForFrom(FromPath);
  if Link = nil then
  begin
    SetStatus(Format('%s has no #link yet -- assign a To property first, then add the glyph expression.', [FromPath]));
    Exit;
  end;
  Opts:= Default(TGlyphDialogOptions);
  Opts.FromPath  := FromPath;
  Opts.ToPath    := Link.LinkTo;
  Opts.Expr      := Link.GlyphExpr;
  Opts.BlockNodes:= ActiveLinks; // block-scoped: the block rules never see another block
  Opts.Link      := Link; // left out of the G[count] rule: its expression is being replaced
  // The From's OTHER count link: a row that IS a count link is not its own count link.
  Existing:= FindCountLink(Opts.BlockNodes, FromPath, Link);
  Opts.CountExists:= Existing <> nil;
  if Existing <> nil then
    Opts.CountTarget:= Existing.LinkTo
  else
  begin
    SetLength(ToPaths, Length(FToTree.Leaves));
    for i:= 0 to High(FToTree.Leaves) do
      ToPaths[i]:= FToTree.Leaves[i].Path;
    Opts.CountTarget:= SuggestCountTarget(ToPaths, Opts.BlockNodes);
  end;
  Extra:= '';
  case RunGlyphExprDialog(Self, Opts, AddCount) of
    gerCancel:
      Exit;
    gerSet:
    begin
      // A mark about the OLD expression must not survive the edit; an OK that left the
      // expression as it was keeps the marks the last validation put there.
      if Link.GlyphExpr <> Opts.Expr then
        Link.Marks:= nil;
      Link.GlyphExpr:= Opts.Expr;
      Link.Dirty    := True;
      // CountLinkStepFor never AUTO-adds a count link beside an existing one, nor when
      // the link itself became G[count]; a count link the user writes is the user's.
      var LStep: TCountLinkStep:= CountLinkStepFor(Existing, Opts.Expr, AddCount);
      if LStep = clsAdd then
      begin
        CountLink:= TRuleNode.Create;
        CountLink.Kind     := rnkLink;
        CountLink.LinkTo   := Opts.CountTarget;
        CountLink.LinkFrom := FromPath;
        CountLink.GlyphExpr:= GLYPH_COUNT_EXPR;
        CountLink.Dirty    := True;
        // R3: an insert shifts every later header -- re-find the active one by NODE.
        var LHdr: TRuleNode:= FBook.Nodes[FActiveHdr];
        FBook.Nodes.Insert(FBook.Nodes.IndexOf(Link) + 1, CountLink);
        FActiveHdr:= FBook.Nodes.IndexOf(LHdr);
        Extra:= Format(' -- added #link %s <- %s %s', [Opts.CountTarget, FromPath, GLYPH_COUNT_EXPR]);
      end
      else if LStep = clsRemove then
      begin
        Extra:= Format(' -- removed #link %s <- %s %s', [Existing.LinkTo, Existing.LinkFrom, Existing.GlyphExpr]);
        FBook.Nodes.Remove(Existing);
      end;
      SetStatus(Format('Glyph expression on %s -> %s: %s', [FromPath, Link.LinkTo, Opts.Expr]) + Extra);
    end;
    gerClear:
    begin
      Link.GlyphExpr:= '';
      Link.Dirty    := True;
      Link.Marks    := nil;
      Extra:= DropOrphanCountLink(FromPath);
      if Extra <> '' then
        Extra:= ' -- ' + Extra + ' went with it';
      SetStatus(Format('Glyph expression removed from %s -> %s.', [FromPath, Link.LinkTo]) + Extra);
    end;
  end; // case
  SyncRawFromModel;
  RefreshRulesList;
  RefreshGrid;
  if Row < FGrid.RowCount then
    FGrid.Row:= Row;
  UpdateMenuEnabled;
end; // procedure

procedure TConvRulesForm.SyncRawFromModel;
begin
  FRaw.Lines.Text:= FBook.SaveToString;
  // A4: the Members list holds borrowed nodes -- rebuild it from the book whenever the model changes.
  if FMembersPanel <> nil then
    FMembersPanel.ShowBlock(FBook, FActiveHdr);
end;

{ File > Validate: the syntax pass plus the ACTIVE block with its own pair -- an
  explicit request, so it runs whether or not that block changed. It validates
  the text Save would write (SaveCompleteWithMap), so every "line N" maps to a
  rule; a block that maps nothing yet is not in that text and gets the syntax
  pass only. }
procedure TConvRulesForm.DoValidate(Sender: TObject);
var
  Dropped  : Integer             ;
  LineNodes: TArray<TRuleNode>   ;
  Txt      : string              ;
  Jobs     : TArray<TValidateJob>;
  Job      : TValidateJob        ;
  Note     : string              ;
  IsError  : Boolean             ;
  Msg      : string              ;
begin
  var LGuard: IInterface:= HourGlass;
  if FFilePath = '' then begin SetStatus('Load a file first.'); Exit; end;
  Txt:= FBook.SaveCompleteWithMap(Dropped, LineNodes);
  Jobs:= nil;
  Note:= '';
  if (FActiveHdr >= 0) and (FActiveHdr < FBook.Nodes.Count) then
  begin
    var HdrLine: Integer:= 0;
    for var k:= 0 to High(LineNodes) do
      if LineNodes[k] = FBook.Nodes[FActiveHdr] then
      begin
        HdrLine:= k + 1;
        Break;
      end;
    if HdrLine = 0 then
      Note:= ' (the selected rule maps nothing yet, so Save would not write it -- syntax checked only)'
    else if JobAtLine(Txt, HdrLine, Job) then
      Jobs:= [Job]
    else
      Note:= ' (the selected rule has no To type -- syntax checked only)';
  end;
  Msg:= 'Validate: ' + RunScopedValidate(Txt, LineNodes, Jobs, IsError) + Note;
  if IsError then
    SetError(Msg)
  else
    SetStatus(Msg);
end; // procedure

function TConvRulesForm.RunScopedValidate(const AText: string; const ALineNodes: TArray<TRuleNode>; const AJobs: TArray<TValidateJob>; out AIsError: Boolean): string;
var
  R   : TScopedValidation;
  Work: TStreamingWork   ;
begin
  R:= Default(TScopedValidation);
  // The level the book is (or is about to be) saved at; an unsaved text that does not fit it
  // (Validate before a raising Save) is checked at the lowest level that holds it, never lossy.
  var LLevel: TTextLevel:= SaveLevelFor(FBookLevel);
  if not RoundTrips(AText, LLevel) then
    LLevel:= NeededLevel(AText);
  // Every pass runs on the progress window's worker: the window appears after
  // SHOW_DELAY_MS and its Cancel stops the running engine call and every pass
  // after it. The runner (set in Create) counts FTreeLoads, so a pending depth
  // commit cannot fire inside the window's message pump.
  Work:= function(const AOnProgress: TProgressProc; const ACancel: TCancelToken): Integer
    begin
      R:= RunScopedValidation(AText, AJobs,
        function(const AValidated, AFrom, ATo: string): string
        begin
          // G5: the temp file gets the book's real bytes (LLevel, chosen on the UI thread below).
          Result:= FEngine.ValidateTextAt(AValidated, LLevel, AFrom, ATo, ACancel).Output;
        end,
        function: Boolean
        begin
          Result:= (ACancel <> nil) and ACancel.IsCancelled;
        end);
      Result:= 0;
    end;
  try
    if Assigned(FEngine.LongCallRunner) then
      FEngine.LongCallRunner(Format('Validating the book (syntax + %d changed rule block(s))', [Length(AJobs)]), Work)
    else
      Work(nil, nil);
  except
    // The book is already on disk: a failed validation is a report, never a
    // reason to unwind the save. Nothing completed, so every mark stays.
    on E: Exception do
    begin
      AIsError:= True;
      FValidatePending:= NextPending(FValidatePending, AJobs, Default(TScopedValidation));
      Exit('failed: ' + E.Message);
    end;
  end; // try
  FValidatePending:= NextPending(FValidatePending, AJobs, R);
  ApplyValidateMarks(FBook.Nodes.ToArray, ALineNodes, AJobs, R);
  // A4 (D8 = B): AFTER ApplyValidateMarks, which drops the non-syntax marks of every validated block.
  StaticMigrateMarks(FBook, FMigrateIdOk);
  StaticChainMarks(FBook); // CHAIN-1 M1: after the migrate marks, never twice
  RefreshRuleMarks;
  FGrid.Invalidate;
  AIsError:= R.Errors > 0;
  Result:= ValidateVerdict(R);
end; // function

procedure TConvRulesForm.RefreshRuleMarks;
var
  E: Integer;
  W: Integer;
  k: Integer;
begin
  if FRules = nil then
    Exit;
  for k:= 0 to FRules.Items.Count - 1 do
  begin
    E:= 0;
    W:= 0;
    MarksText(BlockMarkNodes(FBook, Integer(FRules.Items[k].Data)), E, W);
    while FRules.Items[k].SubItems.Count < 2 do
      FRules.Items[k].SubItems.Add('');
    FRules.Items[k].SubItems[1]:= MarkerText(E, W) + MigrateMarkerText(FBook, Integer(FRules.Items[k].Data));
  end;
end; // procedure

{ A4: the Members list's Add / Edit and the Work list's Migrate... button follow the latest
  capability probe (D4 = A: the button is hidden without migrate_members). }
procedure TConvRulesForm.ApplyMigrateCapability;
begin
  if (FMembersPanel = nil) or (FWorkListTab = nil) then
    Exit; // the probe ran before BuildUI made them
  FMembersPanel.SetEngineOk(FMigrateOk);
  // A4: the Migrate... button (hidden without migrate_members, D4 = A) and the Rule cells.
  if FMigrateOk then
    FWorkListTab.SetMigrateHost(
      function(ARow: TPasUseRow): Boolean
      begin
        Result:= ARow.Instance <> '';
      end,
      function(ARows: TArray<TPasUseRow>): string
      begin
        Result:= MigrateWorkRows(ARows);
      end,
      function(ARow: TPasUseRow): string
      begin
        Result:= RuleForRow(FBook, ARow);
      end)
  else
    FWorkListTab.SetMigrateHost(nil, nil,
      function(ARow: TPasUseRow): string
      begin
        Result:= RuleForRow(FBook, ARow);
      end);
end;

function TConvRulesForm.RunMigrateDialog(const AFrom, ATo, AMember, ADetail: string; AOldEditable: Boolean; const ANew: string;  // dl:ok too-many-parameters@3df8 -- the dialog's contract (TMigrateForm.Run) plus the bulk rows of D5 = B
  ASelectedCount: Integer; const ABulkRows: TArray<TPasUseRow>): string;
var
  LBlock    : TMigrateBlock;
  LBlockText: string;
  LPick     : TMigratePick;
  LActive   : TRuleNode;
  LOut      : TMigrateOutcome;
  LBulk     : TMigrateBulkOutcome;
begin
  LBlock:= FindMigrateBlock(FBook, AFrom, ATo, ExtractFileName(FFilePath));
  LBlockText:= if LBlock.State = mbFound then Format(MIGRATE_INTO_FMT, [LBlock.HeaderText, LBlock.NodeIndex + 1, ExtractFileName(FFilePath)]) else LBlock.Reason;
  if not TMigrateForm.Run(Self, AMember, ADetail, LBlockText, AOldEditable, ANew, ASelectedCount,
    function(APick: TMigratePick): string
    begin
      Result:= MigrateCheck(FBook, FBook.Nodes.IndexOf(LBlock.Header), APick);
    end, LPick) then
    Exit('');
  // The active header is held by NODE across the insert and re-found after it.
  LActive:= if (FActiveHdr >= 0) and (FActiveHdr < FBook.Nodes.Count) then FBook.Nodes[FActiveHdr] else nil;
  LOut := Default(TMigrateOutcome);
  LBulk:= Default(TMigrateBulkOutcome);
  if LPick.AllSelected then
    LBulk:= ApplyBreakToRows(FBook, ABulkRows, ExtractFileName(FFilePath))
  else
    LOut:= ApplyMigratePick(FBook, LBlock, LPick);
  if LActive <> nil then
    FActiveHdr:= FBook.Nodes.IndexOf(LActive);
  RefreshMigrateViews;
  Result:= if LPick.AllSelected then BulkMigrateStatusText(FFilePath, LBulk) else MigrateStatusText(FFilePath, LBlock, LOut);
end;

function TConvRulesForm.MigrateWorkRows(const ARows: TArray<TPasUseRow>): string;
var
  LTarget: TMigrateBookTarget;
  LPrefix: string;
  LRow   : TPasUseRow;
begin
  if Length(ARows) = 0 then
    Exit('');
  LTarget:= MigrateTargetForRows(FFilePath, ARows,
    function(APath: string): Boolean
    begin
      Result:= TFile.Exists(APath);
    end);
  LPrefix:= '';
  if LTarget.Action = mbaSwitch then
  begin
    // The QualifyBook shape: the unsaved-changes guard, then the row's book.
    if not ConfirmDiscard then
      Exit('');
    LoadFile(LTarget.Book);
    if not SameFileName(ExpandFileName(FFilePath), ExpandFileName(LTarget.Book)) then
      Exit(''); // LoadFile said why on the status line
    LPrefix:= MigrateOpenedText(FFilePath);
  end
  else if LTarget.Action = mbaMissing then
    LPrefix:= LTarget.Reason + MIGRATE_PREFIX_SEP;
  LRow:= ARows[0];
  Result:= RunMigrateDialog(LRow.FromType, LRow.ToType, LRow.Member,
    Format('%s.%s  (%s, %s, %s)', [LRow.Instance, LRow.Member, LRow.Kind, LRow.Visibility, LRow.DeclaredIn])
    + (if LTarget.Mixed then MIGRATE_MIXED_TEXT else ''), False, '', LTarget.OfferCount, ARows);
  if Result <> '' then
    Result:= LPrefix + Result;
end;

procedure TConvRulesForm.RefreshMigrateViews;
begin
  RefreshRulesList;
  RefreshRuleMarks;
  SyncRawFromModel;
  FWorkListTab.RefreshRules;
end;

procedure TConvRulesForm.MembersAdd;
var
  LText: string;
begin
  if (FActiveHdr < 0) or (FActiveHdr >= FBook.Nodes.Count) then
    Exit;
  LText:= RunMigrateDialog(FBook.Nodes[FActiveHdr].FromType, FBook.Nodes[FActiveHdr].ToType, '', '', True, '', 1, nil);
  if LText <> '' then
    SetStatus(LText);
end;

procedure TConvRulesForm.MembersEdit(ANode: TRuleNode);
var
  LText: string;
begin
  if (ANode = nil) or (FActiveHdr < 0) or (FActiveHdr >= FBook.Nodes.Count) then
    Exit;
  LText:= RunMigrateDialog(FBook.Nodes[FActiveHdr].FromType, FBook.Nodes[FActiveHdr].ToType, ANode.MigOld, '', False, ANode.MigNew, 1, nil);
  if LText <> '' then
    SetStatus(LText);
end;

procedure TConvRulesForm.MembersDelete(ANode: TRuleNode);
var
  LActive: TRuleNode;
  LLine  : string;
begin
  if (ANode = nil) or (FBook.Nodes.IndexOf(ANode) < 0) then
    Exit;
  LActive:= if (FActiveHdr >= 0) and (FActiveHdr < FBook.Nodes.Count) then FBook.Nodes[FActiveHdr] else nil;
  LLine:= ANode.Emit;
  FBook.Nodes.Remove(ANode); // owned: frees the node
  if LActive <> nil then
    FActiveHdr:= FBook.Nodes.IndexOf(LActive);
  RefreshMigrateViews;
  SetStatus(Format(MIGRATE_DELETED_FMT, [LLine, ExtractFileName(FFilePath)]));
end;

procedure TConvRulesForm.RulesInfoTip(Sender: TObject; Item: TListItem; var InfoTip: string);
var
  E: Integer;
  W: Integer;
begin
  if Item = nil then
    Exit;
  var Tip: string:= MarksText(BlockMarkNodes(FBook, Integer(Item.Data)), E, W);
  if Tip <> '' then
    InfoTip:= Tip;
end;

procedure TConvRulesForm.GridMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
var
  ACol: Integer;
  ARow: Integer;
  E   : Integer;
  W   : Integer;
  Tip : string ;
begin
  FGrid.MouseToCell(X, Y, ACol, ARow);
  Tip:= MarksText(RowMarkNodes(ARow, ACol), E, W);
  if Tip <> FGrid.Hint then
  begin
    FGrid.Hint:= Tip;
    Application.CancelHint; // re-show for the new row, not the last one's text
  end;
end; // procedure

function TConvRulesForm.RowMarkNodes(ARow, ACol: Integer): TArray<TRuleNode>;
begin
  if ARow <= 0 then
    Exit(nil);
  var RowFrom: string:= PathOfGridCell(FGrid.Cells[0, ARow]);
  Result:= GridMarkNodes(ActiveLinks, FindLinkForFrom(RowFrom), RowFrom, ACol = GRID_GLYPH_COL);
end; // function

{ Open the curation window on the file currently loaded here. Curation moves
  VERBATIM block text and deliberately does NOT go through this form's canonical
  re-emitter, so a block that was merely moved stays byte-identical. It works on
  the file ON DISK, so unsaved edits here are invisible to it: Yes = save first,
  No = curate the on-disk version anyway, Cancel = out. }
procedure TConvRulesForm.DoCurate(Sender: TObject);
var
  Reload   : string        ;
  FormTypes: TArray<string>;
  TypeRow  : TFormTypeRow  ;
begin
  CommitPendingDepth; // before the save prompt and the reload that replaces the book
  if (FFilePath <> '') and (FBook.Nodes.Count > 0) and HasUnsavedEdits then
  case MessageDlg('Curation works on the file on disk. Save your edits first?', mtConfirmation, [mbYes, mbNo, mbCancel], 0) of
    mrCancel: Exit;
    mrYes   :
      // The user asked to save FIRST. If that failed, opening curation anyway
      // would curate the STALE disk file and the reload afterwards would throw
      // the unsaved edits away -- so stop here instead. DoSave has already put
      // the reason on the status bar; do not overwrite it.
      if not DoSave(nil) then
      begin
        SetError('Curation not opened: the save failed, so your edits are still ' + 'only in this editor and nothing on disk changed.');
        Exit;
      end;
  end; // case

  { Hand the curation window the types actually on the examined form, so its
    "Select by form types" can check exactly the rules this job needs. Skipped
    rows are excluded (the user's own mark); Ruled is deliberately NOT consulted
    -- an unruled type simply matches no block. }
  FormTypes:= nil;
  for TypeRow in FFormTypeRows do
    if not TypeRow.Skipped then
      FormTypes:= FormTypes + [TypeRow.TypeName];

  Reload:= TCurationForm.Execute(Self, FFilePath, FormTypes);
  if Reload <> '' then
  begin
    LoadFile(Reload);
    SetStatus('Reloaded ' + ExtractFileName(Reload) + ' after curation.');
  end;
end; // procedure

procedure TConvRulesForm.DoSaveClick(Sender: TObject);
begin
  if DoSave(Sender) then
    OfferRuleChains;
end;

function TConvRulesForm.DoSave(Sender: TObject): Boolean;
begin
  Result:= SaveBook(False);
end;

procedure TConvRulesForm.DoSaveAsClick(Sender: TObject);
begin
  if SaveBook(True) then
    OfferRuleChains;
end;

{ ---- CHAIN-1 rule chains (spec 5.3-5.5; every decision is in ConvRules.RuleChains) ---- }

procedure TConvRulesForm.OfferRuleChains;
begin
  if Length(ChainsToOffer(FLastSaveChains, FChainsAsked)) = 0 then
    Exit; // O1/Q2: cycles and duplicates alone, or all asked already: marks and status only
  RunChainDialog(FLastSaveChains);
end;

procedure TConvRulesForm.RunChainDialog(const AChains: TArray<TRuleChain>);
var
  LChecked: TArray<TRuleChain>;
begin
  // chainform: AppMessage refuses a queued command under the dialog; a SENT one bypasses the
  // queue, so a second request while the dialog is up is ignored here (the open one stays).
  if FChainDialogUp then
    Exit;
  FChainDialogUp:= True;
  var LResult: TModalResult;
  try
    LResult:= TChainForm.Run(Self, AChains, LChecked);
  finally
    FChainDialogUp:= False;
  end;
  FChainsAsked:= ChainKeysAsked(FChainsAsked, AChains); // Keep, Merge and Split all count as asked
  case LResult of
    mrYes: MergeChains(LChecked);
    mrNo : SplitChains(LChecked);
  end; // case
end;

procedure TConvRulesForm.DoRuleChains(Sender: TObject);
begin
  CommitPendingDepth; // the findings must see a #depth pick still waiting on its timer
  var LChains: TArray<TRuleChain>:= FindRuleChains(FBook);
  if Length(LChains) = 0 then
  begin
    SetStatus('Rule chains: none in this book -- no chain, cycle, duplicate From type or unit chain.');
    Exit;
  end;
  RunChainDialog(LChains);
end;

procedure TConvRulesForm.MergeChains(const AChains: TArray<TRuleChain>);
var
  LOrder   : TArray<TRuleChain>;
  LMerged  : TArray<string>;
  LProblems: TArray<string>;
  LFirstHdr: Integer;
begin
  // Later headers first: a merge replaces its first stage's range, and a range above
  // an earlier one never moves it. Each finding is re-found by Key on the CURRENT
  // model, since an earlier merge may have shifted its later stages.
  LOrder:= Copy(AChains);
  TArray.Sort<TRuleChain>(LOrder, TComparer<TRuleChain>.Construct(
    function(const A, B: TRuleChain): Integer
    begin
      Result:= B.Stages[0].NodeIdx - A.Stages[0].NodeIdx;
    end));
  LMerged  := nil;
  LProblems:= nil;
  LFirstHdr:= -1;
  for var LWanted: TRuleChain in LOrder do
  begin
    var LFound: Boolean:= False;
    for var LNow: TRuleChain in FindRuleChains(FBook) do
      if SameText(LNow.Key, LWanted.Key) then
      begin
        LFound:= True;
        var LPlan: TChainMerge:= MergeChainPlan(FBook, LNow);
        var LHdr: Integer:= if LPlan.Problem = '' then ApplyChainMerge(FBook, LPlan) else -1;
        if LHdr >= 0 then
        begin
          LMerged  := [MergeChainText(ChainPathText(LNow), LPlan)] + LMerged; // file order in the status
          LFirstHdr:= LHdr;
        end
        else
          LProblems:= LProblems + [ChainPathText(LNow) + ': ' + (if LPlan.Problem <> '' then LPlan.Problem else 'its lines changed since it was found')];
        Break;
      end;
    if not LFound then
      LProblems:= LProblems + [ChainPathText(LWanted) + ': no longer in the book'];
  end;
  if Length(LMerged) > 0 then
  begin
    StaticChainMarks(FBook); // the last stage block stays: drop its old chain mark now, not at the next Save
    SyncRawFromModel;
    RefreshRulesList;
    LoadGridForBlock(LFirstHdr); // selects the first merged block (FActiveHdr)
  end;
  var LText: string:= MergeStatusText(LMerged, LProblems);
  if Length(LProblems) > 0 then
    SetError(LText)
  else
    SetStatus(LText);
end;

procedure TConvRulesForm.SplitChains(const AChains: TArray<TRuleChain>);
var
  LPlan    : TChainSplit;
  LPaths   : TArray<string>;
  LTexts   : TArray<string>;
  LLevels  : TArray<TTextLevel>;
  LMoved   : TArray<Integer>;
  LMappings: TArray<string>;
  LWarns   : TArray<string>;
  LDet     : TDetectedText;
  LTotal   : Integer;
  LNewLevel: TTextLevel;
  LBackup  : string;
begin
  if FFilePath = '' then
  begin
    SetError('Split needs a saved book: File > Save As... first, so the stage books have a folder and a name.');
    Exit;
  end;
  LPlan:= SplitChainPlan(FBook, AChains);
  if Length(LPlan.Stages) <= 1 then
  begin
    SetStatus('Nothing to split: the checked chain(s) run into a cycle or a duplicate');
    Exit;
  end;
  // 1) every stage book's text and level, and every encoding question, BEFORE any write (S4).
  LPaths   := nil;
  LTexts   := nil;
  LLevels  := nil;
  LMoved   := nil;
  LMappings:= nil;
  LWarns   := nil;
  for var K: Integer:= 1 to High(LPlan.Stages) do
  begin
    var LPath : string:= StageBookPath(FFilePath, K + 1);
    var LText : string:= StageBookText(FBook, LPlan.Stages[K], LPlan.Mappings[K]);
    var LLevel: TTextLevel:= tlAscii7;
    if TFile.Exists(LPath) then
    begin
      var LOld: string:= ReadTextDetect(LPath, LDet);
      LLevel:= LDet.Level;
      var LDups: TArray<string>:= DuplicateHeaders(SplitBlocksFor(LPath, LOld), SplitBlocksFor(LPath, LText));
      if Length(LDups) > 0 then
        LWarns:= LWarns + [Format('; WARNING %s already had %d of these header(s) (%s) -- it now holds two blocks for them',
          [ExtractFileName(LPath), Length(LDups), string.Join(', ', LDups)])];
      LText:= StageAppendText(LOld, LText);
    end;
    if not RoundTrips(LText, LLevel) then
    begin
      var LUp  : TTextLevel:= RaiseTarget(LLevel, NeededLevel(LText));
      var LLost: TArray<TLostChar>:= LostChars(LText, LLevel, LOST_CHARS_SHOWN, LTotal);
      if MessageDlg(SaveAskMessage(LPath, LLevel, LUp, LLost, LTotal), mtConfirmation, [mbYes, mbCancel], 0) <> mrYes then
      begin
        SetStatus('Split cancelled -- nothing was written');
        Exit;
      end;
      LLevel:= LUp;
    end;
    LPaths := LPaths + [LPath];
    LTexts := LTexts + [LText];
    LLevels:= LLevels + [LLevel];
    LMoved := LMoved + LPlan.Stages[K];
    for var LName: string in LPlan.Mappings[K] do
      if IndexText(LName, LMappings) < 0 then
        LMappings:= LMappings + [LName];
  end;
  // 2) write the stage books (backup + the level answered above, so no question is left).
  for var I: Integer:= 0 to High(LPaths) do
  begin
    var LFail: string:= '';
    try
      if not WriteTextAskingRaise(LPaths[I], LTexts[I], LLevels[I], nil, LNewLevel, LBackup) then
        LFail:= 'the text does not fit ' + LevelName(LLevels[I]);
    except
      on E: Exception do
        LFail:= E.Message;
    end; // try
    if LFail <> '' then
    begin
      SetError(Format('Split stopped: writing %s failed (%s). %d of %d stage book(s) written before it; %s is unchanged.',
        [ExtractFileName(LPaths[I]), LFail, I, Length(LPaths), ExtractFileName(FFilePath)]));
      Exit;
    end;
  end;
  // 3) remove the moved blocks and save the source (S3; the chains are gone, so no dialog).
  LoadText(RemainingBookText(FBook, LMoved), FFilePath);
  var LNames: TArray<string>:= nil;
  for var LPath: string in LPaths do
    LNames:= LNames + [ExtractFileName(LPath)];
  if not SaveBook(False) then
  begin
    SetError(Format('Wrote %d block(s) to %s, but %s could not be saved -- they now exist in BOTH files. %s',
      [Length(LMoved), string.Join(', ', LNames), ExtractFileName(FFilePath), FLblStatus.Caption]));
    Exit;
  end;
  var LText: string:= SplitStatusText(FFilePath, LPaths, Length(LMoved), LMappings) + string.Join('', LWarns);
  if FStatusIsError then
    SetError(LText + ' -- ' + FLblStatus.Caption) // keep a failed validation visible
  else if Length(LWarns) > 0 then
    SetError(LText)
  else
    SetStatus(LText);
end;

procedure TConvRulesForm.DoNew(Sender: TObject);
begin
  if not ConfirmDiscard then
    Exit;
  FFilePath:= '';
  LoadText('', '');
  FUtf16BomNoted:= False;
  SetBookLevel(tlAscii7);
  FSavedLevel:= FBookLevel;
  SetStatus('New rule book -- File > Save As... to give it a name.');
end;

procedure TConvRulesForm.DoExitClick(Sender: TObject);
begin
  Close; // FormCloseQueryHandler runs the unsaved-changes guard
end;

function TConvRulesForm.HasUnsavedEdits: Boolean;
begin
  CommitPendingDepth; // a pick still waiting on its timer is an edit too
  Result:= BookIsDirty(FBook.Snapshot, FSnapshot, FBookLevel, FSavedLevel);
end;

function TConvRulesForm.ConfirmDiscard: Boolean;
var
  LName: string;
begin
  if not HasUnsavedEdits then
    Exit(True);
  if FFilePath <> '' then
    LName:= ExtractFileName(FFilePath)
  else
    LName:= 'the new rule book';
  case MessageDlg(Format('Save changes to %s?', [LName]), mtConfirmation, [mbYes, mbNo, mbCancel], 0) of
    mrYes: Result:= SaveBook(False);
    mrNo : Result:= True;
    else   Result:= False;
  end; // case
end; // function

procedure TConvRulesForm.FormCloseQueryHandler(Sender: TObject; var CanClose: Boolean);
begin
  // Closing mid-run would end the process while a convert-apply is writing a
  // unit, with no restore and no report (TConvertTab's remarks).
  if (FConvertTab <> nil) and FConvertTab.Running then
  begin
    SetError('A conversion is running -- press Cancel on the Convert tab and wait for the current unit to finish before closing.');
    CanClose:= False;
    Exit;
  end;
  CanClose:= ConfirmDiscard;
end;

function TConvRulesForm.LowerBookForConvert(APath: string; ALevel: TTextLevel): string;
var
  LBackup: string;
begin
  var LOpen: Boolean:= (FFilePath <> '') and SameText(ExpandFileName(APath), ExpandFileName(FFilePath));
  if LOpen and not HasUnsavedEdits then
  begin
    var LOldLevel: TTextLevel:= FBookLevel;
    SetBookLevel(ALevel);
    if SaveBook(False) then
      Exit('');
    SetBookLevel(LOldLevel);
    Exit(Format(LOWER_ABORTED_FMT, [ExtractFileName(APath)]));
  end;
  Result:= LowerBookFile(APath, ALevel, LBackup);
  if (Result = '') and LOpen then
    SetBookLevel(ALevel); // the editor's next Save writes what the disk now holds
end;

function TConvRulesForm.SaveBook(APromptPath: Boolean): Boolean;
var
  Bak: string;
begin
  Result:= False; // every early Exit below means nothing reached disk
  FLastSaveChains:= nil; // CHAIN-1: a save that never reached disk offers nothing
  CommitPendingDepth; // a pick still waiting on its timer belongs in this save
  var LGuard: IInterface:= HourGlass;
  var LOldPath: string:= FFilePath;
  var LBytesWritten: Boolean:= False;
  if APromptPath or (FFilePath = '') then
  begin
    var Dlg: TSaveDialog:= TSaveDialog.Create(Self);
    try
      Dlg.Filter    := 'Conversion rules (*.rules)|*.rules';
      Dlg.DefaultExt:= 'rules';
      if FFilePath <> '' then
      begin
        Dlg.InitialDir:= ExtractFilePath(FFilePath);
        Dlg.FileName  := ExtractFileName(FFilePath);
      end;
      Dlg.Options:= Dlg.Options + [ofOverwritePrompt];
      if not RunNativeDialog(function: Boolean begin Result:= Dlg.Execute; end) then
        Exit;
      FFilePath:= Dlg.FileName;
      FLblFile.Caption:= FFilePath;
      SetBookLevel(FBookLevel); // the label's encoding suffix
    finally Dlg.Free; end;
  end; // if

  // Every Exit (and any exception) from here on BEFORE the bytes reach disk restores
  // the path the book had before this save, so a later plain Save never writes to
  // a file the user picked in a Save As that did not complete. Once they are on disk,
  // the new path stays and the snapshot is taken even if validation / rescan raises.
  try
    // 1) the canonical DSL (CRLF) -- only COMPLETE rules (a #convert block with at
    //    least one #link). A From/To pair with nothing mapped yet is scratch and is
    //    not persisted.
    var dropped  : Integer                                                ;
    var lineNodes: TArray<TRuleNode>                                      ;
    var outText  : string:= FBook.SaveCompleteWithMap(dropped, lineNodes);

    { A BRAND-NEW rule file with nothing complete would be created EMPTY.
      SaveCompleteToString drops a #convert that has no #link yet, so "new file AND
      everything dropped" writes a 0-byte .rules -- a file the folder scan picks up,
      the catalog cannot explain, and no backup exists to undo (step 1 only backs up
      a file that already existed).

      Refused NARROWLY, on both conditions. Saving an EXISTING book down to empty is a
      different act -- deliberate deletion -- and it keeps its .Bak. }
    if (Trim(outText) = '') and (dropped > 0) and (not TFile.Exists(FFilePath)) then
    begin
      SetError(Format(
          'Nothing saved and %s was NOT created: it has no completed rule ' + 'yet. A #convert needs at least one #link -- assign a property, then Save.',
          [ExtractFileName(FFilePath)]));
      Exit;
    end;

    // 2) the encoding check (spec 4.2), BEFORE the backup: a Cancel here leaves
    //    neither the book nor a stray .Bak behind.
    var LDecision: TPreSaveDecision:= PreSaveDecision(outText, FBookLevel);
    var LWriteLevel: TTextLevel:= LDecision.WriteLevel;
    if LDecision.Action = psaAsk then
    begin
      var LLostText: string:= LostCharsText(LDecision.Lost);
      if LDecision.LostTotal > Length(LDecision.Lost) then
        LLostText:= LLostText + sLineBreak + Format('... and %d more', [LDecision.LostTotal - Length(LDecision.Lost)]);
      if MessageDlg(Format(ASK_SAVE_FMT, [LDecision.LostTotal, ExtractFileName(FFilePath), LevelName(LDecision.WriteLevel), sLineBreak, LLostText, sLineBreak + sLineBreak, LevelName(LDecision.RaiseTo)]),
          mtWarning, [mbYes, mbCancel], 0) <> mrYes then
      begin
        SetStatus('Save cancelled -- nothing was written.');
        Exit;
      end;
      LWriteLevel:= LDecision.RaiseTo;
    end;

    // 3) backup existing
    if TFile.Exists(FFilePath) then
    begin
      Bak:= BackupPath(FFilePath);
      try
        TFile.Copy(FFilePath, Bak);
      except
        on E: Exception do
        begin
          SetStatus('Backup failed: ' + E.Message);
          Exit;
        end;
      end; // try
    end;

    // 4) write at the checked level. The book takes that level only once the bytes
    //    are on disk, so a failed backup above leaves the book's encoding as it was.
    WriteTextAtLevel(FFilePath, outText, LWriteLevel);
    LBytesWritten:= True;
    var LLevelText: string:= '';
    if LWriteLevel <> FBookLevel then
    begin
      LLevelText:= ' as ' + LevelName(LWriteLevel);
      SetBookLevel(LWriteLevel);
    end;
    var LNoteText: string:= Utf16BomNote(LDecision, FUtf16BomNoted);

    // 5) validate what was saved: the syntax pass over the whole text, plus each
    //    block that CHANGED since the last load / save with its OWN From/To pair
    //    (owner ruling 2026-10-05: "The edited saved block should be validated.
    //    Stuff that is unchanged is presumed validated earlier."). One pair for the
    //    whole book checked every other block against the wrong classes: 145 false
    //    errors on BDE-to-FireDAC.rules.
    var droppedMsg: string:= '';
    if dropped > 0 then
      droppedMsg:= Format(' (%d empty rule(s) not saved)', [dropped]);
    var isError: Boolean;
    var verdict: string:= RunScopedValidate(outText, lineNodes, ChangedBlockJobs(FSnapshot, outText, FValidatePending), isError);
    var LSaveText: string:= Format('Saved %s%s (backup %s)%s.%s Validate: %s', [ExtractFileName(FFilePath), LLevelText, ExtractFileName(Bak), droppedMsg, LNoteText, verdict]);
    // CHAIN-1 M3: the findings this save marked, named at the END of the status.
    FLastSaveChains:= FindRuleChains(FBook);
    var LChainText: string:= ChainStatusText(FLastSaveChains);
    if LChainText <> '' then
      LSaveText:= LSaveText + ' ' + LChainText;
    if isError then
      SetError(LSaveText)
    else
      SetStatus(LSaveText);

    // Surface unit-rule conflicts (ADD wins) after every save, non-blocking.
    RefreshUnitList;
    var us: TUnitSets:= NormalizeUnitSets(FBook);
    if Length(us.Conflicts) > 0 then
    begin
      var LConflictText: string:= Format('Note: unit conflicts (ADD wins): %s', [string.Join(', ', us.Conflicts)]);
      if LChainText <> '' then
        LConflictText:= LConflictText + ' ' + LChainText; // CHAIN-1 M3: the chain note stays at the end
      SetError(LConflictText);
    end;

    { The folder just changed on disk, so the catalog is now one save out of date. Any
      type this save has newly ruled would keep painting as UN-RULED -- inviting a
      second rule for it -- until something else happened to rescan.

      Only when a form has been examined: with no type list there is nothing to re-mark
      and this would be an engine call for no reason. RescanRulesFolder writes its own
      status, so preserve the save message the user is actually waiting for. }
    if Length(FFormTypeRows) > 0 then
    begin
      var SaveMsg: string:= FLblStatus.Caption;
      var SaveWasError: Boolean:= FStatusIsError; // a failed validation must stay red
      RescanRulesFolder(nil);
      RefreshFormTypes;
      if SaveWasError then
        SetError(SaveMsg)
      else
        SetStatus(SaveMsg);
    end;
    // The saved book may be new to the folder, or changed kind (convert / unit rules).
    if FConvertTab <> nil then
      FConvertTab.RefreshBooks;

    Result:= True; // the file IS on disk; a failed validation is a report, not a failure
  finally
    if LBytesWritten then
    begin
      FSnapshot:= FBook.Snapshot;
      FSavedLevel:= FBookLevel;
    end
    else
    begin
      FFilePath:= LOldPath;
      if LOldPath <> '' then
        FLblFile.Caption:= LOldPath
      else
        FLblFile.Caption:= '(new rule book)';
      SetBookLevel(FBookLevel); // the label's encoding suffix
    end;
  end; // try
end; // function

{ ---- Unit Rules tab ---- }

procedure TConvRulesForm.InsertUnitNode(ANode: TRuleNode);
var
  Heads: TArray<Integer>;
  Hdr  : TRuleNode      ;
begin
  // Unit directives live in the top file-level section (before the first #convert)
  // so SaveCompleteToString always preserves them -- a trailing incomplete #convert
  // block would otherwise swallow nodes appended at EOF.
  Heads:= FBook.ConvertHeaders;
  // Capture the active block's NODE (not its index) before the insert, the same
  // pattern DoMappings uses -- inserting before Heads[0] shifts every #convert
  // node's index by one whenever a block is active, and a stale FActiveHdr can
  // then equal another block's NEW index (fix wave, Important 1).
  Hdr:= nil;
  if (FActiveHdr >= 0) and (FActiveHdr < FBook.Nodes.Count) then
    Hdr:= FBook.Nodes[FActiveHdr];
  if Length(Heads) = 0 then
    FBook.Add(ANode)
  else
    FBook.Nodes.Insert(Heads[0], ANode);
  if Hdr <> nil then
  begin
    FActiveHdr:= FBook.Nodes.IndexOf(Hdr);
    RefreshRulesList; // FRules' Item.Data header indices are stale after the shift too
  end;
end;

{ The list shows the rule book's unit directives first, then -- underneath them -- the
  units Examine harvested that STILL have no rule of their own (Item.Data = nil marks a
  candidate). Candidates are re-filtered on every refresh rather than pruned once, so
  authoring a #use/#unuse/#useswap for one silently retires its candidate row, and one
  source unit can fan out to several replacements through the existing #useswap. }
procedure TConvRulesForm.HarvestUsedUnits(const APasTexts: TArray<string>);
var
  UnitParts: TArray<TArray<string>>;
  T        : string                ;
begin
  FUsedUnitRefs:= nil;
  UnitParts    := nil;
  for T in APasTexts do
  begin
    UnitParts:= UnitParts + [ScanUsesClauses(T)];
    for var R: TUsedUnitRef in ScanUsesClausesSectioned(T) do
    begin
      { First occurrence wins ACROSS texts too, matching the within-text rule, so a
        unit pulled in by two of the examined files is offered once. }
      var Dup: Boolean:= False;
      for var X: TUsedUnitRef in FUsedUnitRefs do
        if SameText(X.UnitName, R.UnitName) then
        begin
          Dup:= True;
          Break;
        end;
      if not Dup then
        FUsedUnitRefs:= FUsedUnitRefs + [R];
    end;
  end;
  FUnitCandidates:= MergeUsage(UnitParts);
  RefreshUnitList;
end; // procedure

procedure TConvRulesForm.RefreshUnitList;
var
  N       : TRuleNode       ;
  Item    : TListItem       ;
  S       : TUnitSets       ;
  Cand    : string          ;
  R       : TUnitRow        ;
  View    : THarvestView    ;

  function InConflict(const AUnit: string): Boolean;
  var
    C: string;
  begin
    Result:= False;
    if AUnit = '' then
      Exit;
    for C in S.Conflicts do
      if SameText(C, AUnit) then
        Exit(True);
  end;

{ Which `uses` clause the scan found AUnit in. Falls back to the old wording rather
    than to '' or to 'interface': a blank cell would read as "no section", and
    defaulting to a real clause would assert something the scan never established. }
  function SectionOf(const AUnit: string): string;
  var
    R: TUsedUnitRef;
  begin
    for R in FUsedUnitRefs do
      if SameText(R.UnitName, AUnit) then
        Exit(R.Section);
    Result:= 'from Examine';
  end;

begin
  if FUnitList = nil then
    Exit;
  S:= NormalizeUnitSets(FBook);
  FUnitList.Items.BeginUpdate;
  try
    FUnitList.Items.Clear;
    for N in FBook.UnitNodes do
    begin
      Item:= FUnitList.Items.Add;
      case N.Kind of
        rnkUse:
        begin
          Item.Caption:= '#use';
          Item.SubItems.Add('');
          Item.SubItems.Add(N.UseUnit);
          Item.SubItems.Add(IfThen(InConflict(N.UseUnit), '(!) ADD wins', ''));
        end;
        rnkUnuse:
        begin
          Item.Caption:= '#unuse';
          Item.SubItems.Add(N.UnuseUnit);
          Item.SubItems.Add('');
          Item.SubItems.Add(IfThen(InConflict(N.UnuseUnit), '(!) also added', ''));
        end;
        rnkUseSwap:
        begin
          Item.Caption:= '#useswap';
          Item.SubItems.Add(N.SwapOld);
          Item.SubItems.Add(string.Join(', ', N.SwapNew));
          Item.SubItems.Add(IfThen(InConflict(N.SwapOld), '(!) also added', ''));
        end;
      end; // case
      Item.Data:= Pointer(N);
    end; // for

    // Computed once, before the candidates: a candidate yields to a harvested row
    // of the same name only when that row is actually LISTED (rulings R7, R16) --
    // a harvested twin the check boxes or masks hide must not hide it too.
    View:= FilterHarvestRows(FHarvestRows, FChkMissing.Checked, FChkUnqualified.Checked, UnitHasRule, CurrentMask);
    for Cand in FUnitCandidates do
      if not UnitHasRule(Cand) and (IndexOfRow(View.Shown, Cand) < 0) then
      begin
        Item:= FUnitList.Items.Add;
        Item.Caption:= '(candidate)';
        Item.SubItems.Add(Cand            );
        Item.SubItems.Add(''              );
        Item.SubItems.Add(SectionOf(Cand) );
        Item.Data:= nil; // NOT a rule -- see DoDeleteUnit
      end;

    for R in View.Shown do
    begin
      Item:= FUnitList.Items.Add;
      Item.Caption:= HARVEST_CAPTION;
      Item.SubItems.Add(R.Harvest.UnitName);
      if R.Status.Kind = uskViaScope then
        Item.SubItems.Add(R.Status.Resolved)
      else
        Item.SubItems.Add('');
      Item.SubItems.Add(HarvestFlagText(R.Harvest));
      Item.SubItems.Add(StatusText(R.Status));
      Item.Data:= nil; // NOT a rule -- same convention as a candidate row
    end;
    if FLblHarvest <> nil then
      FLblHarvest.Caption:= Format('%d listed, %d masked, %d filtered', [Length(View.Shown), View.Masked, View.Filtered]);
  finally
    FUnitList.Items.EndUpdate;
  end; // try
end; // begin

{ Does a unit directive already speak about AUnit? SwapOld, not SwapNew: a #useswap's
  new units are replacements the legacy form would not itself have used. }
function TConvRulesForm.UnitHasRule(const AUnit: string): Boolean;
var
  N: TRuleNode;
begin
  Result:= True;
  if AUnit = '' then
    Exit(False);
  for N in FBook.UnitNodes do
    case N.Kind of
      rnkUse    : if SameText(N.UseUnit, AUnit) then Exit;
      rnkUnuse  : if SameText(N.UnuseUnit, AUnit) then Exit;
      rnkUseSwap: if SameText(N.SwapOld, AUnit) then Exit;
    end;
  Result:= False;
end;

{ Selected rows that are NOT rules (candidates and harvested rows, Data = nil). }
function TConvRulesForm.SelectedUnitRows: TArray<TListItem>;
var
  Item: TListItem;
begin
  Result:= nil;
  Item:= FUnitList.Selected;
  while Item <> nil do
  begin
    if Item.Data = nil then
      Result:= Result + [Item];
    Item:= FUnitList.GetNextItem(Item, sdAll, [isSelected]);
  end;
end;

{ The library's own spelling of AName ('vcl.forms' -> 'Vcl.Forms'), so an accepted
  rename writes the canonical name; AName itself when the library does not know it. }
function TConvRulesForm.CanonicalLibraryName(const AName: string): string;
var
  U: string;
begin
  for U in FPickWin64 do
    if SameText(U, AName) then
      Exit(U);
  for U in FPickWin32 do
    if SameText(U, AName) then
      Exit(U);
  Result:= AName;
end;

{ FUnitList.OnSelectItem -- the selection is the whole of the Accept scope renames gate. }
procedure TConvRulesForm.UnitListSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
begin
  UpdateMenuEnabled;
end;

{ One #useswap Name -> Scope.Name per selected "via scope" harvested row; the rule
  then covers the name, so the harvested row drops out of the list on refresh. }
procedure TConvRulesForm.DoAcceptScopeRenames(Sender: TObject);
var
  Item : TListItem;
  N    : TRuleNode;
  Added: TArray<string>;
begin
  Added:= nil;
  for Item in SelectedUnitRows do
    if (Item.Caption = HARVEST_CAPTION) and (Item.SubItems.Count > 1) and (Item.SubItems[1] <> '') then
    begin
      N:= TRuleNode.Create;
      N.Kind   := rnkUseSwap;
      N.SwapOld:= Item.SubItems[0];
      N.SwapNew:= [CanonicalLibraryName(Item.SubItems[1])];
      N.Dirty  := True;
      InsertUnitNode(N);
      Added:= Added + [N.SwapOld + ' -> ' + N.SwapNew[0]];
    end;
  if Length(Added) = 0 then
  begin
    SetStatus('Select one or more "via scope" rows first.');
    Exit;
  end;
  RefreshUnitList;
  SyncRawFromModel;
  UpdateMenuEnabled;
  SetStatus(Format('Added %d #useswap: %s', [Length(Added), string.Join(', ', Added)]));
end; // procedure

function TConvRulesForm.CurrentMask: TUnitMask;
begin
  Result:= Default(TUnitMask);
  if FEdMask = nil then
    Exit;
  Result.NameMask:= Trim(FEdMask.Text);
  if FRbMaskRegex.Checked then
    Result.NameMode:= usmRegex
  else
    Result.NameMode:= usmWildcard;
  Result.HideLibrary  := FChkHideLib.Checked;
  Result.HideProject  := FChkHideProj.Checked;
  Result.HideQualified:= FChkHideQual.Checked;
  // IsUnder expands a relative folder against the CURRENT directory, which is not
  // anything the user chose -- so only a rooted path is applied (MaskChanged greys
  // the edit otherwise).
  if TPath.IsPathRooted(Trim(FEdMaskFolder.Text)) then
    Result.Folder:= Trim(FEdMaskFolder.Text);
end;

procedure TConvRulesForm.MaskChanged(Sender: TObject);
var
  Mask: TUnitMask;
begin
  Mask:= CurrentMask;
  if FEdMask <> nil then
  begin
    // An invalid pattern hides nothing (UnitMask); grey the box so that is visible.
    if (Mask.NameMask <> '') and not IsValidUnitSearch(Mask.NameMask, Mask.NameMode) then
      FEdMask.Font.Color:= clGrayText
    else
      FEdMask.Font.Color:= clWindowText;
    // Likewise a folder that is not rooted is not applied.
    if (Trim(FEdMaskFolder.Text) <> '') and (Mask.Folder = '') then
      FEdMaskFolder.Font.Color:= clGrayText
    else
      FEdMaskFolder.Font.Color:= clWindowText;
  end;
  RefreshUnitList;
end;

procedure TConvRulesForm.DoBrowseMaskFolder(Sender: TObject);
var
  Dir: string;
begin
  if not RunNativeDialog(function: Boolean begin Result:= SelectDirectory('Hide units under this folder', '', Dir); end) then
    Exit;
  FEdMaskFolder.Text:= Dir;
  MaskChanged(Sender);
end;

procedure TConvRulesForm.BuildHarvestStrip(AParent: TWinControl);
const
  ROW_H        = 30;  // one line of controls; a flow row grows past it when it wraps
  LABEL_W      = 76;
  BUTTON_W     = 96;
  BROWSE_W     = 28;
  CHECK_W      = 180; // 'Include unqualified names'
  SHORT_CHECK_W= 100; // 'Find missing', 'hide library' / 'project' / 'qualified'
  RADIO_W      = 76;  // 'Wildcard', 'Regex'
  MASK_EDIT_W  = 140; // name mask and folder mask edits
  PLATFORM_LABEL_W= 150; // 'Platform: Both -> Win64'
var
  DestRow: TPanel;
  OptRow : TFlowPanel;
  RowTop : Integer; // next row's Top: distinct and increasing, so alTop keeps build order

  function NewFlowRow: TFlowPanel;
  begin
    Result:= TFlowPanel.Create(Self);
    Result.Parent    := FHarvestStrip;
    // Below every row so far. A counter, NOT FHarvestStrip.ClientHeight: that asks
    // Windows, which creates the handle chain up to the form mid-BuildUI (CreateWnd
    // would then run before the status label exists); and the auto-sized strip's
    // Height no longer counts rows.
    Result.Top       := RowTop;
    Inc(RowTop, ScaleToFont(Self, ROW_H));
    Result.Align     := alTop;
    Result.Height    := ScaleToFont(Self, ROW_H);
    Result.BevelOuter:= bvNone;
    Result.AutoSize  := True; // wraps onto more lines at a narrow tab instead of clipping
    Result.OnResize  := HarvestRowResize; // ... and the strip follows
  end;

  function NewButton(AParentRow: TWinControl; const ACaption, AHint: string; AOnClick: TNotifyEvent): TButton;
  begin
    Result:= TButton.Create(Self);
    Result.Parent          := AParentRow;
    Result.Caption         := ACaption;
    Result.Hint            := AHint;
    Result.ShowHint        := True;
    Result.Width           := ScaleToFont(Self, BUTTON_W);
    Result.AlignWithMargins:= True;
    Result.OnClick         := AOnClick;
  end;

  function NewCheck(const ACaption, AHint: string; AWidth: Integer): TCheckBox;
  begin
    Result:= TCheckBox.Create(Self);
    Result.Parent          := OptRow;
    Result.Caption         := ACaption;
    Result.Hint            := AHint;
    Result.ShowHint        := True;
    Result.Width           := ScaleToFont(Self, AWidth);
    Result.Checked         := True;
    Result.AlignWithMargins:= True;
    Result.OnClick         := HarvestOptionClick; // after Checked, so building does not fire it
  end;

begin
  FHarvestStrip:= TPanel.Create(Self);
  FHarvestStrip.Parent    := AParent;
  FHarvestStrip.Align     := alTop;
  FHarvestStrip.BevelOuter:= bvNone; // height: set below, then kept by HarvestRowResize
  RowTop:= 0;

  DestRow:= TPanel.Create(Self);
  DestRow.Parent    := FHarvestStrip;
  DestRow.Top       := RowTop;
  Inc(RowTop, ScaleToFont(Self, ROW_H));
  DestRow.Align     := alTop;
  DestRow.Height    := ScaleToFont(Self, ROW_H);
  DestRow.BevelOuter:= bvNone;
  var LLbl: TLabel:= TLabel.Create(Self);
  LLbl.Parent          := DestRow;
  LLbl.Align           := alLeft;
  LLbl.Width           := ScaleToFont(Self, LABEL_W);
  LLbl.AutoSize        := False;
  LLbl.Layout          := tlCenter;
  LLbl.Caption         := 'Destination:';
  var LBrowse: TButton:= NewButton(DestRow, '...', 'Choose the destination .dproj the code is moving INTO', DoBrowseDest);
  LBrowse.Align:= alRight;
  LBrowse.Width:= ScaleToFont(Self, BROWSE_W);
  // Created after the browse button, so alRight places it LEFT of the button
  // (the button's right edge is further right, and alRight orders by it).
  FLblDestPlat:= TLabel.Create(Self);
  FLblDestPlat.Parent          := DestRow;
  FLblDestPlat.Align           := alRight;
  FLblDestPlat.AutoSize        := False;
  FLblDestPlat.Width           := ScaleToFont(Self, PLATFORM_LABEL_W);
  FLblDestPlat.Layout          := tlCenter;
  FLblDestPlat.AlignWithMargins:= True;
  FLblDestPlat.Caption         := DestPlatformLabel(FToPlatform);
  FLblDestPlat.Hint            := 'The TO platform the destination is classified for; change it with the TO platform box';
  FLblDestPlat.ShowHint        := True;
  FEdDest:= TEdit.Create(Self);
  FEdDest.Parent          := DestRow;
  FEdDest.Align           := alClient;
  FEdDest.AlignWithMargins:= True;
  FEdDest.Hint            := 'Destination .dproj: its folder, search path and unit scope names decide what is MISSING (session only)';
  FEdDest.ShowHint        := True;
  FEdDest.OnExit          := DestChanged;
  FEdDest.OnKeyPress      := DestKeyPress; // Enter commits too (ruling R18)

  FHarvestBtnRow:= NewFlowRow;
  NewButton(FHarvestBtnRow, 'Add source...', 'Harvest used units from .pas / .dpr / .dproj files (multi-select)', DoAddSource);
  NewButton(FHarvestBtnRow, 'Paste', 'Harvest used units from files copied in Explorer, or from clipboard text (a uses clause or a list of names). Ctrl+V on the list does the same', DoPasteUnits);
  NewButton(FHarvestBtnRow, 'Clear list', 'Drop every harvested row; unit rules are untouched', DoClearHarvest);

  OptRow:= NewFlowRow;
  FChkMissing    := NewCheck('Find missing', 'List only units the destination cannot resolve', SHORT_CHECK_W);
  FChkUnqualified:= NewCheck('Include unqualified names', 'Also list names that compile only through a unit scope name (Forms -> Vcl.Forms)', CHECK_W);
  FLblHarvest:= TLabel.Create(Self);
  FLblHarvest.Parent          := OptRow;
  FLblHarvest.AlignWithMargins:= True;
  FLblHarvest.Caption         := '';

  var LMaskRow: TFlowPanel:= NewFlowRow;
  var LMaskLbl: TLabel:= TLabel.Create(Self);
  LMaskLbl.Parent          := LMaskRow;
  LMaskLbl.AlignWithMargins:= True;
  LMaskLbl.Caption         := 'Mask:';
  FEdMask:= TEdit.Create(Self);
  FEdMask.Parent          := LMaskRow;
  FEdMask.Width           := ScaleToFont(Self, MASK_EDIT_W);
  FEdMask.AlignWithMargins:= True;
  FEdMask.TextHint        := 'hide names like cx* or ^Db';
  FEdMask.OnChange        := MaskChanged;
  var LRbWild: TRadioButton:= TRadioButton.Create(Self);
  LRbWild.Parent          := LMaskRow;
  LRbWild.Caption         := 'Wildcard';
  LRbWild.Width           := ScaleToFont(Self, RADIO_W);
  LRbWild.Checked         := True;
  LRbWild.AlignWithMargins:= True;
  LRbWild.OnClick         := MaskChanged;
  FRbMaskRegex:= TRadioButton.Create(Self);
  FRbMaskRegex.Parent          := LMaskRow;
  FRbMaskRegex.Caption         := 'Regex';
  FRbMaskRegex.Width           := ScaleToFont(Self, RADIO_W);
  FRbMaskRegex.AlignWithMargins:= True;
  FRbMaskRegex.OnClick         := MaskChanged;

  var LHideRow: TFlowPanel:= NewFlowRow;
  FChkHideLib := NewCheck('hide library', 'Hide units the library index knows as written', SHORT_CHECK_W);
  FChkHideLib.Parent := LHideRow;
  FChkHideProj:= NewCheck('hide project', 'Hide units found in the destination''s folders', SHORT_CHECK_W);
  FChkHideProj.Parent:= LHideRow;
  FChkHideQual:= NewCheck('hide qualified', 'Hide dotted names (already scope-qualified)', SHORT_CHECK_W);
  FChkHideQual.Parent:= LHideRow;
  for var LChk: TCheckBox in TArray<TCheckBox>.Create(FChkHideLib, FChkHideProj, FChkHideQual) do
  begin
    LChk.OnClick:= nil;   // NewCheck ticks it; masks start OFF
    LChk.Checked:= False;
    LChk.OnClick:= MaskChanged;
  end;
  FEdMaskFolder:= TEdit.Create(Self);
  FEdMaskFolder.Parent          := LHideRow;
  FEdMaskFolder.Width           := ScaleToFont(Self, MASK_EDIT_W);
  FEdMaskFolder.AlignWithMargins:= True;
  FEdMaskFolder.TextHint        := 'hide units under folder';
  FEdMaskFolder.Hint            := 'Hide project units under this ABSOLUTE folder; a relative path is not applied and shows grey';
  FEdMaskFolder.ShowHint        := True;
  FEdMaskFolder.OnExit          := MaskChanged;
  NewButton(LHideRow, '...', 'Choose a folder whose units to hide', DoBrowseMaskFolder).Width:= ScaleToFont(Self, BROWSE_W);
  FHarvestStrip.Height:= RowTop; // one line per row until the rows are laid out and resize
end;

function TConvRulesForm.EnsureResolver(ALoadLibrary: Boolean): Boolean;
var
  Dproj   : string;
  Plat    : TConvPlatform;
  Settings: TProjectSettings;
  Members : TArray<TDprMember>;
  Lib     : TArray<string>;
  LibOk   : Boolean;
begin
  Dproj:= Trim(FEdDest.Text);
  Plat := FToPlatform;
  if Plat = cpBoth then
    Plat:= cpWin64;
  // Never reused (ruling R13): a cached resolver kept its .dpr members and folder
  // listings, so a unit copied into the destination stayed MISSING all session.
  FreeAndNil(FResolver);
  FDestNote:= '';
  FDestWarn:= False;
  if Dproj = '' then
    Exit(False);
  if not TFile.Exists(Dproj) then
  begin
    FDestNote:= Format(' Destination %s does not exist.', [Dproj]);
    FDestWarn:= True;
    Exit(False);
  end;
  try
    Settings:= ReadProjectSettings(TSourceFile.ReadAllText(Dproj), ExtractFileDir(Dproj), Plat);
    if (Settings.MainSource = '') or not TFile.Exists(Settings.MainSource) then
    begin
      FDestNote:= Format(' Destination %s: no MainSource .dpr found.', [ExtractFileName(Dproj)]);
      FDestWarn:= True;
      Exit(False);
    end;
    Members:= ReadDprMembers(TSourceFile.ReadAllText(Settings.MainSource), ExtractFileDir(Settings.MainSource));
    if not ALoadLibrary then
    begin
      Lib  := nil; // a deferred classify: this resolver classifies nothing
      LibOk:= True;
    end
    else if Plat = cpWin32 then
    begin
      EnsurePickLists(Plat);
      Lib  := FPickWin32;
      LibOk:= FPickW32Loaded;
    end
    else
    begin
      EnsurePickLists(Plat);
      Lib  := FPickWin64;
      LibOk:= FPickW64Loaded;
    end;
    if not LibOk then
    begin
      FDestNote:= FDestNote + ' Library list unavailable -- MISSING is over-reported.';
      FDestWarn:= True;
    end;
    // Informational notes: FDestWarn stays as it is.
    if Length(Settings.Skipped) > 0 then
      FDestNote:= FDestNote + Format(' %d entr(y/ies) skipped (unexpanded macro): %s.', [Length(Settings.Skipped), string.Join('; ', Settings.Skipped)]);
    if FToPlatform = cpBoth then
      FDestNote:= FDestNote + ' TO platform is Both -- classified for Win64.';
    FResolver:= TDestinationResolver.Create(Settings, Members, Lib, nil);
  except
    on E: Exception do
    begin
      // Reported, not raised: a bad .dproj must not take the handler down.
      FDestNote:= ' Destination could not be read: ' + E.Message;
      FDestWarn:= True;
      FreeAndNil(FResolver);
      Exit(False);
    end;
  end;
  Result:= True; // a failed library load is retried by EnsurePickLists on the next classify
end;

procedure TConvRulesForm.ReclassifyHarvest;
var
  HasDest: Boolean;
  i      : Integer;
begin
  var LGuard: IInterface:= HourGlass;  // dl:ok write-only-local@8f1f -- REVIEWED 2026-09-28 RAII cursor guard: held for its Release side effect at scope exit (HourGlass), never read
  // STARTUP: the library unit list is read only for rows on screen; otherwise the
  // Unit Rules tab's OnShow classifies (UnitsTabShow).
  var LDeferred: Boolean:= ClassifyDeferred(Length(FHarvest), FTabUnits.Showing); // not ActivePage: OnShow runs before it moves
  FClassifyPending:= LDeferred and (Length(FHarvest) > 0);
  HasDest:= EnsureResolver(not LDeferred);
  if FClassifyPending and HasDest then
    FDestNote:= FDestNote + CLASSIFY_PENDING_NOTE;
  // Sized and defaulted up front, so a classification that stops part-way
  // leaves every remaining row UnknownStatus rather than uninitialised.
  SetLength(FHarvestRows, Length(FHarvest));
  for i:= 0 to High(FHarvest) do
  begin
    FHarvestRows[i].Harvest:= FHarvest[i];
    FHarvestRows[i].Status := UnknownStatus;
  end;
  if HasDest and not LDeferred then
  try
    for i:= 0 to High(FHarvest) do
      FHarvestRows[i].Status:= FResolver.Classify(FHarvest[i].UnitName);
  except  // dl:ok try-except-swallowed@1494 -- REVIEWED 2026-09-29 (re-read after the 1.20.1 marker re-hash; code unchanged) not swallowed: E.Message goes into FDestNote with FDestWarn set, and every caller (AddHarvest, DestChanged, PlatformChanged) puts it on the status line through SetError; raising would take the click handler down (rulings R6, R8)
    on E: Exception do
    begin
      // Reported, not raised; the next classify rebuilds the resolver and FDestNote.
      FDestNote:= FDestNote + ' Classification stopped: ' + E.Message;
      FDestWarn:= True;
    end;
  end;
  RefreshUnitList;
end;

function TConvRulesForm.RulesFolderNow: string;
begin
  Result:= Trim(FRulesFolder);
  if Result = '' then
    Result:= ExtractFilePath(FFilePath);
end;

procedure TConvRulesForm.UnitsTabShow(Sender: TObject);
begin
  if not FClassifyPending then
    Exit;
  ReclassifyHarvest; // the tab is on screen now: loads the library list (first time only)
  if FDestWarn then
    SetError('Unit Rules: harvest classified.' + FDestNote)
  else
    SetStatus('Unit Rules: harvest classified.' + FDestNote);
end;

procedure TConvRulesForm.ConvertTabShow(Sender: TObject);
begin
  FConvertTab.RefreshBooks;
  FConvertTab.RefreshIndex;
end;

procedure TConvRulesForm.DoShowConvertTab(Sender: TObject);
begin
  FTabs.ActivePage:= FTabConvert;
end;

procedure TConvRulesForm.DoShowWorkList(Sender: TObject);
begin
  // OnShow does not fire for the page that is already active.
  if FTabs.ActivePage = FTabWorkList then
    WorkListTabShow(FTabWorkList)
  else
    FTabs.ActivePage:= FTabWorkList;
end;

procedure TConvRulesForm.WorkListTabShow(Sender: TObject);
begin
  SetStatus('Work list: ' + FWorkListTab.SummaryText);
end;

procedure TConvRulesForm.DoReindexProject(Sender: TObject);
var
  LDb     : string;
  LProject: string;
  LOut    : string;
  LText   : string;
  LCode   : Integer;
  LIsError: Boolean;
  LWatch  : TStopwatch;
  LWork   : TStreamingWork;
begin
  LDb     := GEditorProjectDb;
  LProject:= ProjectFileForDb(LDb);
  LText:= ReindexRefusal((FConvertTab <> nil) and FConvertTab.Running, LDb, LProject, (LProject <> '') and TFile.Exists(LProject));
  if LText <> '' then
  begin
    SetError(LText);
    Exit;
  end;
  LOut := '';
  LWork:= function(const AOnProgress: TProgressProc; const ACancel: TCancelToken): Integer
    begin
      Result:= FEngine.IndexProject(LProject, LDb, ACancel, LOut);
    end;
  SetStatus(Format('Reindexing %s...', [ExtractFileName(LProject)]));
  LWatch:= TStopwatch.StartNew;
  try
    LCode:= FEngine.LongCallRunner(Format('Reindexing project %s', [ExtractFileName(LProject)]), LWork);
  except
    on E: Exception do
    begin
      LCode:= -1;
      LOut := 'the reindex stopped on an error: ' + E.Message;
    end;
  end; // try
  LText:= ReindexOutcomeText(LCode, LOut, LProject, LDb, LWatch.ElapsedMilliseconds, LIsError);
  // IndexProject has already cleared FEngine's resolve cache (as a Convert run's end does);
  // the Convert tab's unindexed-unit flags read the index.
  if FConvertTab <> nil then
    FConvertTab.RefreshIndex;
  if LIsError then
    SetError(LText)
  else
    SetStatus(LText);
end;

procedure TConvRulesForm.ApplyConvertRequest(const APath: string);
var
  LOk  : Boolean;
  LText: string;
begin
  LOk:= False;
  try
    LOk:= ApplyConvertRequestText(APath);
  finally
    // A --form failure survives a request that fails (both facts stay on the bar); a
    // request that succeeds shows its own status (StartupErrorStatus).
    LText:= StartupErrorStatus(FStartupError, string(FLblStatus.Caption), LOk);
    if LText <> '' then
      SetError(LText);
    FStartupError:= '';
  end;
end;

function TConvRulesForm.ApplyConvertRequestText(const APath: string): Boolean;
var
  LText: string;
  LPrep: TPreparedRequest;
begin
  Result:= False;
  try
    LText:= TFile.ReadAllText(APath, TEncoding.UTF8);
  except
    on E: Exception do
    begin
      SetError(Format('Convert request %s could not be read: %s', [APath, E.Message]));
      Exit;
    end;
  end; // try
  LPrep:= PrepareConvertRequest(LText,
    TRequestEditorState.Make(GEditorProjectDb, ProjectFileForDb(GEditorProjectDb), GEditorRulesFolderArg, RulesFolderNow),
    function(P: string): Boolean
    begin
      Result:= TFile.Exists(P);
    end,
    function(P: string): Boolean
    begin
      Result:= TDirectory.Exists(P);
    end,
    DiskTextReader());
  if not LPrep.Ok then
  begin
    SetError(Format('Convert request %s refused: %s', [APath, LPrep.Error]));
    Exit;
  end;
  // B1: the folder is known BEFORE the request is applied. Through RescanRulesFolder,
  // so the catalog and the skip file follow the folder exactly as on any other rescan.
  FRulesFolder:= LPrep.RulesFolder;
  RescanRulesFolder(nil);
  DoShowConvertTab(nil);     // its OnShow re-lists the books (ConvertTabShow)
  FConvertTab.RefreshBooks;  // R2: explicit -- the tab may already have been the active page
  FConvertTab.LoadRequest(LPrep.Request, LPrep.Scope);
  Result:= True;
end;

procedure TConvRulesForm.AddHarvest(const AAdded: TArray<THarvestedUnit>; const AErrors: TArray<string>; const AWhat: string; AActivate: Boolean);
var
  Before: Integer;
  Msg   : string;
begin
  if AActivate then
    FTabs.ActivePage:= FTabUnits;
  Before  := Length(FHarvest);
  FHarvest:= MergeHarvest(FHarvest, AAdded);
  ReclassifyHarvest;
  Msg:= Format('%s: %d used unit(s), %d new; %d in the list.', [AWhat, Length(AAdded), Length(FHarvest) - Before, Length(FHarvest)]);
  if FResolver = nil then
    Msg:= Msg + ' Unclassified: no usable destination project.';
  Msg:= Msg + FDestNote;
  if Length(AErrors) > 0 then
    SetError(Msg + Format(' %d problem(s): %s', [Length(AErrors), string.Join(' | ', AErrors)]))
  else if FDestWarn then
    SetError(Msg) // a degraded classification must not look like a clean answer (spec 7, R8)
  else
    SetStatus(Msg);
end;

procedure TConvRulesForm.AddSourceFiles(const APaths: TArray<string>);
var
  Errs : TArray<string>;
  Units: TArray<THarvestedUnit>;
begin
  if Length(APaths) = 0 then
    Exit;
  var LGuard: IInterface:= HourGlass;  // dl:ok write-only-local@8f1f -- REVIEWED 2026-09-28 RAII cursor guard: held for its Release side effect at scope exit (HourGlass), never read
  Units:= HarvestFiles(APaths, Errs);
  AddHarvest(Units, Errs, Format('%d source file(s)', [Length(APaths)]));
end;

procedure TConvRulesForm.AddSourceText(const AText: string);
begin
  AddHarvest(HarvestText(AText), nil, 'Pasted text');
end;

procedure TConvRulesForm.DoAddSource(Sender: TObject);
var
  Dlg: TOpenDialog;
begin
  Dlg:= TOpenDialog.Create(Self);
  try
    Dlg.Filter := 'Delphi units and projects (*.pas;*.dpr;*.dproj)|*.pas;*.dpr;*.dproj|All files (*.*)|*.*';
    Dlg.Options:= Dlg.Options + [ofAllowMultiSelect, ofFileMustExist];
    if (FLastFormDir <> '') and TDirectory.Exists(FLastFormDir) then
      Dlg.InitialDir:= FLastFormDir;
    if not RunNativeDialog(function: Boolean begin Result:= Dlg.Execute; end) then
      Exit;
    SetLastFormDir(ExtractFileDir(Dlg.FileName));
    AddSourceFiles(Dlg.Files.ToStringArray);
  finally
    Dlg.Free;
  end;
end;

procedure TConvRulesForm.DoPasteUnits(Sender: TObject);
var
  Files  : TArray<string>;
  Text   : string;
  HasText: Boolean;
begin
  Files:= nil;
  Text := '';
  // OpenClipboard fails while another process holds the clipboard -- clipboard
  // history or the shell inspecting a just-copied file list, typically. VCL raises
  // EClipboardException for that, which would surface as a modal exception box;
  // report it on the status line instead. Only the READ is guarded: the harvest
  // below keeps its own error handling.
  try
    if Clipboard.HasFormat(CF_HDROP) then
    begin
      Clipboard.Open;
      try
        Files:= FilesFromHDrop(HDROP(Clipboard.GetAsHandle(CF_HDROP)));
      finally
        Clipboard.Close;
      end;
    end;
    HasText:= (Length(Files) = 0) and (Clipboard.HasFormat(CF_UNICODETEXT) or Clipboard.HasFormat(CF_TEXT));
    if HasText then
      Text:= Clipboard.AsText;
  except
    on E: EClipboardException do
    begin
      SetError('Paste: ' + E.Message + ' -- another program has the clipboard open; try again.');
      Exit;
    end;
  end;
  if Length(Files) > 0 then
    AddSourceFiles(Files)
  else if HasText then
    AddSourceText(Text)
  else
    SetError('Paste: the clipboard holds neither text nor files.');
end;

procedure TConvRulesForm.UnitListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if (Key = Ord('V')) and (ssCtrl in Shift) then
  begin
    DoPasteUnits(Sender);
    Key:= 0;
  end;
end;

procedure TConvRulesForm.CreateWnd;
begin
  inherited CreateWnd;
  if FDropTarget = nil then
    FDropTarget:= TFormDropTarget.Create(
      procedure(const AFiles: TArray<string>)
      begin
        if FTabs.ActivePage = FTabConvert then
          FConvertTab.AddSources(AFiles)
        else
          AddSourceFiles(AFiles);
      end,
      procedure(const AText: string)
      begin
        AddSourceText(AText);
      end);
  if not RegisterFormDropTarget(Handle, FDropTarget) and (FLblStatus <> nil) then
    SetError('Drag and drop is unavailable (RegisterDragDrop failed); use Add source... or Paste.');
end;

procedure TConvRulesForm.DestroyWindowHandle;
begin
  if WindowHandle <> 0 then
    RevokeFormDropTarget(WindowHandle);
  inherited DestroyWindowHandle;
end;

procedure TConvRulesForm.DoClearHarvest(Sender: TObject);
begin
  FHarvest    := nil;
  FHarvestRows:= nil;
  RefreshUnitList;
  SetStatus('Harvested units cleared; unit rules untouched.');
end;

procedure TConvRulesForm.DoBrowseDest(Sender: TObject);
var
  Dlg: TOpenDialog;
begin
  Dlg:= TOpenDialog.Create(Self);
  try
    Dlg.Filter := 'Delphi project (*.dproj)|*.dproj';
    Dlg.Options:= Dlg.Options + [ofFileMustExist];
    if Trim(FEdDest.Text) <> '' then
      Dlg.InitialDir:= ExtractFileDir(Trim(FEdDest.Text));
    if not RunNativeDialog(function: Boolean begin Result:= Dlg.Execute; end) then
      Exit;
    FEdDest.Text:= Dlg.FileName;
  finally
    Dlg.Free;
  end;
  DestChanged(Sender);
end;

procedure TConvRulesForm.DestChanged(Sender: TObject);
begin
  ReclassifyHarvest;
  if FResolver <> nil then
  begin
    var LMsg: string:= Format('Destination: %s (%s).%s', [ExtractFileName(Trim(FEdDest.Text)), PlatformToStr(FToPlatform), FDestNote]);
    // A degraded classification must not look like a clean answer (spec 7, R8).
    if FDestWarn then
      SetError(LMsg)
    else
      SetStatus(LMsg);
  end
  else if Trim(FEdDest.Text) <> '' then
    SetError('Destination not loaded.' + FDestNote);
end;

{ FEdDest.OnKeyPress: Enter commits the destination, like leaving the edit does.
  The key is swallowed, so a single-line edit does not beep. }
procedure TConvRulesForm.DestKeyPress(Sender: TObject; var Key: Char);
begin
  if Key <> Char(VK_RETURN) then
    Exit;
  Key:= #0;
  DestChanged(Sender);
end;

procedure TConvRulesForm.HarvestOptionClick(Sender: TObject);
begin
  RefreshUnitList;
end;

{ A flow row wrapped or unwrapped: the strip is exactly its rows' heights. Done by
  hand because TPanel.AutoSize on the strip did not re-run after the rows grew
  (measured: strip stayed 150 px over 167 px of rows, the list covering the last). }
procedure TConvRulesForm.HarvestRowResize(Sender: TObject);
var
  H: Integer;
  i: Integer;
begin
  H:= 0;
  for i:= 0 to FHarvestStrip.ControlCount - 1 do
    Inc(H, FHarvestStrip.Controls[i].Height);
  if FHarvestStrip.Height <> H then
    FHarvestStrip.Height:= H;
end;

procedure TConvRulesForm.UnitListCustomDrawItem(Sender: TCustomListView; Item: TListItem; State: TCustomDrawState; var DefaultDraw: Boolean);
begin
  if (Item.Data = nil) and (Item.SubItems.Count > UNIT_STATUS_SUBITEM) and (Item.SubItems[UNIT_STATUS_SUBITEM] = STATUS_MISSING_TEXT) then
    Sender.Canvas.Font.Style:= [fsBold]
  else
    Sender.Canvas.Font.Style:= [];
  DefaultDraw:= True;
end;

{ Uses Units menu: Swap. The selected row IS the Old unit when exactly one row is
  selected -- any kind but #use -- so only the replacement picker opens. With no
  such row the Old unit is asked for first. The list is rebuilt after every rule
  change, which drops the selection: asking for Old from a pre-filled picker that
  looked exactly like the replacement picker is how a replacement once became an
  Old unit (2026-09-29). }
procedure TConvRulesForm.DoAddSwap(Sender: TObject);
var
  OldU: string;
begin
  OldU:= '';
  if FUnitList.SelCount = 1 then
    OldU:= RowOldUnit(FUnitList.Selected);
  if (OldU = '') and not PickUnit('Unit swap: the OLD unit to replace', '', psFrom, OldU) then
    Exit;
  SwapUnit(OldU);
end; // procedure

procedure TConvRulesForm.SwapUnit(const AOld: string);
var
  NewUnits: TArray<string>;
  N       : TRuleNode     ;
  U       : string        ;
begin
  if Trim(AOld) = '' then
    Exit;
  if not PickUnits(Format('Replacements for %s', [AOld]), AOld, psTo, NewUnits) then
    Exit;
  N:= nil;
  for var LNode: TRuleNode in FBook.UnitNodes do
    if (LNode.Kind = rnkUseSwap) and SameText(LNode.SwapOld, AOld) then
    begin
      N:= LNode;
      Break;
    end;
  if N = nil then
  begin
    N:= TRuleNode.Create;
    N.Kind   := rnkUseSwap;
    N.SwapOld:= Trim(AOld);
    N.SwapNew:= nil;
    for U in NewUnits do
      N.SwapNew:= AddPickedUnit(N.SwapNew, U, AOld);
    N.Dirty:= True;
    InsertUnitNode(N);
  end
  else
  begin
    for U in NewUnits do
      N.SwapNew:= AddPickedUnit(N.SwapNew, U, AOld);
    N.Dirty:= True;
  end;
  RefreshUnitList;
  SyncRawFromModel;
  SetStatus(Format('#useswap %s -> %s', [N.SwapOld, string.Join(', ', N.SwapNew)]));
end; // procedure

function TConvRulesForm.RowOldUnit(AItem: TListItem): string;
begin
  Result:= '';
  if (AItem = nil) or (AItem.SubItems.Count = 0) then
    Exit;
  Result:= Trim(AItem.SubItems[0]);
end;

function TConvRulesForm.PickUnits(const ACaption, AExclude: string; ASide: TUnitPickSide; out AUnits: TArray<string>): Boolean;
var
  Src: TUnitPickSource;
begin
  if ASide = psFrom then
    EnsurePickLists(FFromPlatform)
  else
    EnsurePickLists(FToPlatform);
  Src.ProjectUnits:= FPickProj;
  Src.Win32Units  := FPickWin32;
  Src.Win64Units  := FPickWin64;
  Src.FromPlatform:= FFromPlatform;
  Src.ToPlatform  := FToPlatform;
  Result:= TUnitPickerForm.ExecuteMulti(Self, ACaption, AExclude, ASide, Src, AUnits);
end; // function

procedure TConvRulesForm.UnitPopupPopup(Sender: TObject);
var
  Pt  : TPoint;
  OldU: string;
begin
  // PopupPoint is where the menu was invoked -- the right-click, not wherever the
  // cursor has moved to since. A keyboard invocation (Shift+F10 / the menu key)
  // lands on no row, so it falls back to the focused row when that is selected.
  Pt:= FUnitList.ScreenToClient(FUnitPopup.PopupPoint);
  FPopupItem:= FUnitList.GetItemAt(Pt.X, Pt.Y);
  if (FPopupItem = nil) and (FUnitList.ItemFocused <> nil) and FUnitList.ItemFocused.Selected then
    FPopupItem:= FUnitList.ItemFocused;
  // A right-click on an unselected row makes it the selection, as Explorer does,
  // so the Remove / Delete / Accept actions (which act on the selection) act on it.
  if (FPopupItem <> nil) and not FPopupItem.Selected then
  begin
    FUnitList.ClearSelection;
    FPopupItem.Selected:= True;
    FPopupItem.Focused := True;
  end;
  OldU:= RowOldUnit(FPopupItem);
  FMiSwap.Enabled  := OldU <> '';
  if OldU <> '' then
    FMiSwap.Caption:= Format('Swap %s with...', [OldU])
  else
    FMiSwap.Caption:= 'Swap with...';
  FMiScope.Enabled := (FPopupItem <> nil) and (FPopupItem.Caption = HARVEST_CAPTION) and (FPopupItem.SubItems.Count > 1) and (FPopupItem.SubItems[1] <> '');
  // NOT IfThen: it evaluates BOTH arguments, so the Format read FPopupItem.SubItems
  // on a nil row -- an access violation on a right-click over empty space.
  if FMiScope.Enabled then
    FMiScope.Caption:= Format('Accept scope rename -> %s', [FPopupItem.SubItems[1]])
  else
    FMiScope.Caption:= 'Accept scope rename';
  FMiUnuse.Enabled := (FPopupItem <> nil) and (FPopupItem.Data = nil);
  FMiDelete.Enabled:= FPopupItem <> nil;
end; // procedure

procedure TConvRulesForm.PopSwapClick(Sender: TObject);
begin
  SwapUnit(RowOldUnit(FPopupItem));
end;

function TConvRulesForm.AddPopupItem(APopup: TPopupMenu; const ACaption: string; AOnClick: TNotifyEvent): TMenuItem;
begin
  Result:= TMenuItem.Create(Self);
  Result.Caption:= ACaption;
  Result.OnClick:= AOnClick;
  APopup.Items.Add(Result);
end;

procedure TConvRulesForm.DoAddUse(Sender: TObject);
var
  U: string   ;
  N: TRuleNode;
begin
  if not PickUnit('Add unit (#use)', '', psTo, U) then
    Exit;
  N:= TRuleNode.Create; N.Kind:= rnkUse; N.UseUnit:= U; N.Dirty:= True;
  InsertUnitNode(N);
  RefreshUnitList;
  SyncRawFromModel;
  SetStatus('Added #use ' + U);
end; // procedure

procedure TConvRulesForm.DoAddUnuse(Sender: TObject);
var
  U    : string           ;
  N    : TRuleNode        ;
  Rows : TArray<TListItem>;
  Names: TArray<string>   ;
  Item : TListItem        ;
begin
  Rows:= SelectedUnitRows;
  if Length(Rows) = 0 then
  begin
    if not PickUnit('Remove unit (#unuse)', '', psFrom, U) then
      Exit;
    Names:= [U];
  end
  else
  begin
    Names:= nil;
    // No confirmation (owner ruling 2026-09-29): a #unuse is a rule row, undone by Delete.
    for Item in Rows do
      Names:= Names + [Item.SubItems[0]];
  end;
  for U in Names do
  begin
    N:= TRuleNode.Create;
    N.Kind     := rnkUnuse;
    N.UnuseUnit:= U;
    N.Dirty    := True;
    InsertUnitNode(N);
  end;
  RefreshUnitList;
  SyncRawFromModel;
  SetStatus(Format('Added #unuse for %s', [string.Join(', ', Names)]));
end; // procedure

{ Acts on EVERY selected row: a rule row (Data <> nil) deletes its node; a
  harvested '(used)' row or an Examine '(candidate)' row (Data = nil, NOT a rule)
  is dismissed from its own session set only. More than one row asks first. }
procedure TConvRulesForm.DoDeleteUnit(Sender: TObject);
var
  Item     : TListItem        ;
  N        : TRuleNode        ;
  Nodes    : TArray<TRuleNode>;
  UsedNames: TArray<string>   ;
  CandNames: TArray<string>   ;
  Shown    : TArray<string>   ;
  Kept     : TArray<string>   ;
  U        : string           ;
begin
  // Collect every target BEFORE mutating anything: RefreshUnitList and
  // ReclassifyHarvest rebuild the list items, and a freed node leaves its row's
  // Data dangling.
  Nodes    := nil;
  UsedNames:= nil;
  CandNames:= nil;
  Shown    := nil;
  Item:= FUnitList.Selected;
  while Item <> nil do
  begin
    if Item.Data <> nil then
      Nodes:= Nodes + [TRuleNode(Item.Data)]
    else if Item.Caption = HARVEST_CAPTION then
      UsedNames:= UsedNames + [Item.SubItems[0]]
    else
      CandNames:= CandNames + [Item.SubItems[0]];
    Shown:= Shown + [Item.Caption + ' ' + Item.SubItems[0]];
    Item:= FUnitList.GetNextItem(Item, sdAll, [isSelected]);
  end; // while
  if Length(Shown) = 0 then
  begin
    SetStatus('Select a unit rule to delete.');
    Exit;
  end;
  if Length(Shown) > 1 then
    if MessageDlg(Format('%d unit rule(s) will be deleted and %d unit(s) dismissed. Continue?' + sLineBreak + sLineBreak + '%s', [Length(Nodes), Length(UsedNames) + Length(CandNames), string.Join(sLineBreak, Shown)]), mtConfirmation, [mbYes, mbNo], 0) <> mrYes then
      Exit;

  if Length(Nodes) > 0 then
  begin
    // Capture the active block's NODE (not its index) ONCE around the whole batch,
    // the same pattern DoMappings uses -- deleting a unit-directive node ahead of
    // the active #convert block shifts every later node's index by one, and a
    // stale FActiveHdr can then equal another block's NEW index (fix wave,
    // Important 1). No N is ever the active block's header (that is always an
    // rnkConvert node; DoDeleteUnit only reaches unit-directive nodes), so Hdr is
    // not an object TObjectList is about to free.
    var Hdr: TRuleNode:= nil;
    if (FActiveHdr >= 0) and (FActiveHdr < FBook.Nodes.Count) then
      Hdr:= FBook.Nodes[FActiveHdr];
    for N in Nodes do
      FBook.Nodes.Remove(N); // TObjectList owns its items -> frees N
    if Hdr <> nil then
    begin
      FActiveHdr:= FBook.Nodes.IndexOf(Hdr);
      RefreshRulesList; // FRules' Item.Data header indices are stale after the shift too
    end;
  end; // if

  if Length(CandNames) > 0 then
  begin
    Kept:= nil;
    for U in FUnitCandidates do
      if not MatchText(U, CandNames) then
        Kept:= Kept + [U];
    FUnitCandidates:= Kept;
  end; // if
  for U in UsedNames do
    FHarvest:= WithoutUnit(FHarvest, U);

  if Length(UsedNames) > 0 then
    ReclassifyHarvest // rebuilds FHarvestRows and refreshes the list
  else
    RefreshUnitList;
  // The rule book changed only when a rule row was deleted.
  if Length(Nodes) > 0 then
    SyncRawFromModel;
  UpdateMenuEnabled;
  SetStatus(Format('Deleted %d unit rule(s); dismissed %d unit(s) (no rule written).', [Length(Nodes), Length(UsedNames) + Length(CandNames)]));
end; // procedure

{ Setting a conversion already adds its unit rules (AddDerivedUnitRules); this
  button is for books written before that, and is idempotent -- a second press
  adds nothing. }
procedure TConvRulesForm.DoDeriveUnits(Sender: TObject);
var
  Heads: TArray<Integer>;
  Added: TArray<string> ;
begin
  var LGuard: IInterface:= HourGlass;
  Heads:= FBook.ConvertHeaders;
  if Length(Heads) = 0 then
  begin
    SetStatus('No #convert rules to derive units from.');
    Exit;
  end;
  SetStatus('Deriving units (resolving declaring units)...');
  Added:= AddDerivedUnitRules(Heads);
  SyncRawFromModel;
  if Length(Added) = 0 then
    SetStatus('Derived: nothing to add -- every #convert''s units are already ruled.')
  else
    SetStatus(Format('Derived: %d unit rule(s) added: %s.', [Length(Added), string.Join(', ', Added)]));
end; // begin

function TConvRulesForm.AddDerivedUnitRules(const AHeads: TArray<Integer>): TArray<string>;
var
  Pairs  : TArray<TConvPair>;
  Missing: TUnitSets        ;
  i      : Integer          ;
  U      : string           ;
  N      : TRuleNode        ;
begin
  Result:= nil;
  SetLength(Pairs, Length(AHeads));
  for i:= 0 to High(AHeads) do
  begin
    Pairs[i].FromType:= FBook.Nodes[AHeads[i]].FromType;
    Pairs[i].ToType  := FBook.Nodes[AHeads[i]].ToType;
  end;
  // An unresolved type (not indexed, or a From-only stub's empty To) resolves to
  // '' and DeriveUnits drops it, so a partial pair still yields its known half.
  Missing:= MissingUnitNodes(FBook, DeriveUnits(Pairs, function(const T: string): string begin Result:= FEngine.DeclaringUnitOf(T); end));
  for U in Missing.Removes do
  begin
    N:= TRuleNode.Create;
    N.Kind     := rnkUnuse;
    N.UnuseUnit:= U;
    N.Dirty    := True;
    InsertUnitNode(N);
    Result:= Result + ['#unuse ' + U];
  end; // for
  for U in Missing.Adds do
  begin
    N:= TRuleNode.Create;
    N.Kind   := rnkUse;
    N.UseUnit:= U;
    N.Dirty  := True;
    InsertUnitNode(N);
    Result:= Result + ['#use ' + U];
  end; // for
  if Length(Result) > 0 then
    RefreshUnitList;
end; // function

procedure TConvRulesForm.EnsurePickLists(APlatform: TConvPlatform);
type
  TLoadOne = reference to procedure(const ADbs: TArray<string>; const AWhat: string; var AList: TArray<string>; var ALoaded: Boolean);
var
  Failed : Boolean;
  LErrs  : TArray<string>;
  LoadOne: TLoadOne;
begin
  { One list, once. A failure is reported and NOT cached, so the next open
    retries -- the usual cause (a DB mid-rebuild) is transient. Runs on the
    progress window's worker: it touches no VCL; the errors are reported after.
    An anonymous method, not a nested procedure: the worker's closure calls it. }
  LoadOne:=
    procedure(const ADbs: TArray<string>; const AWhat: string; var AList: TArray<string>; var ALoaded: Boolean)
    var
      Names: TArray<string>;
      Err  : string        ;
    begin
      if ALoaded then
        Exit;
      if FEngine.ListUnits(ADbs, Names, Err) then
      begin
        AList  := Names;
        ALoaded:= True;
      end
      else
      begin
        Failed:= True;
        LErrs := LErrs + [Format('Unit picker: %s units unavailable -- %s', [AWhat, Err])];
      end;
    end;

  if FPickProjLoaded and (FPickW32Loaded or (APlatform = cpWin64)) and (FPickW64Loaded or (APlatform = cpWin32)) then
    Exit;
  // A classify or pick reached from inside the window's own message pump: the load
  // in progress answers it; the caller sees what is loaded so far (a failure).
  if FPickLoading then
    Exit;
  var LGuard: IInterface:= HourGlass;  // dl:ok write-only-local@8f1f -- REVIEWED 2026-09-24 RAII cursor guard: held for its Release side effect at scope exit (HourGlass), never read
  SetStatus('Loading unit lists for the unit picker (first time only)...');
  Failed:= False;
  LErrs := nil;
  // STARTUP2: the Win64 library list is an 11.5 s read: behind the progress window, so
  // the editor keeps answering and Cancel works. The worker writes only these fields.
  FPickLoading:= True;
  try
    var LDone: Boolean:= FEngine.RunInLongCall('Loading unit lists for the unit picker',
      procedure
      begin
        LoadOne([GEditorProjectDb], 'project', FPickProj, FPickProjLoaded);
        if APlatform <> cpWin64 then
          LoadOne(LibDbsFor(cpWin32, GEditorLibDir), 'Win32 library', FPickWin32, FPickW32Loaded);
        if APlatform <> cpWin32 then
          LoadOne(LibDbsFor(cpWin64, GEditorLibDir), 'Win64 library', FPickWin64, FPickW64Loaded);
      end);
    if not LDone then
      SetError(PickListsCancelledText)
    else if Failed then
      SetError(string.Join(' ', LErrs))
    else
      SetStatus(Format('Unit picker: %d project, %d Win32, %d Win64 unit(s) loaded.', [Length(FPickProj), Length(FPickWin32), Length(FPickWin64)]));
  finally
    FPickLoading:= False;
  end; // try
end; // procedure

function TConvRulesForm.PickUnit(const ACaption, AInitial: string; ASide: TUnitPickSide; out AUnit: string): Boolean;
var
  Src: TUnitPickSource;
begin
  if ASide = psFrom then
    EnsurePickLists(FFromPlatform)
  else
    EnsurePickLists(FToPlatform);
  Src.ProjectUnits:= FPickProj;
  Src.Win32Units  := FPickWin32;
  Src.Win64Units  := FPickWin64;
  Src.FromPlatform:= FFromPlatform;
  Src.ToPlatform  := FToPlatform;
  Result:= TUnitPickerForm.Execute(Self, ACaption, AInitial, ASide, Src, AUnit);
end; // function

procedure TConvRulesForm.DoPickFromUnit(Sender: TObject);
var
  Initial: string;
  U      : string;
begin
  // A Browse...d full path would filter both lists down to nothing.
  Initial:= Trim(FCbUnit.Text);
  if TPath.IsPathRooted(Initial) then
    Initial:= '';
  if not PickUnit('From Unit: the unit to convert', Initial, psFrom, U) then
    Exit;
  FCbUnit.Text:= U;
  CbUnitSelected(FCbUnit);
end; // procedure

procedure TConvRulesForm.DoCheckUnits(Sender: TObject);
var
  S: TUnitSets;
begin
  S:= NormalizeUnitSets(FBook);
  RefreshUnitList;
  if Length(S.Conflicts) > 0 then
    SetError(Format('Unit conflicts (ADD wins): %s', [string.Join(', ', S.Conflicts)]))
  else
    SetStatus(Format('Units OK: %d add, %d remove, no doubles.', [Length(S.Adds), Length(S.Removes)]));
end;

procedure TConvRulesForm.ClassSearchChange(Sender: TObject);
begin
  RefreshFormTypes;
end;

end.
