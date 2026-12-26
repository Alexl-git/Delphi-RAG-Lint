unit DragLint.Plugin.DockForm;

{ Dockable IDE panel prototype (Phase 3/4 host).

  Proves the OTAPI dockable-window mechanism works: a panel you can park at the
  bottom of the IDE like the GExperts Grep Results window.  For now it shows
  placeholder content; the scoped symbol-search results (Phase 3) and the graph
  (Phase 4) will be hosted in this frame once docking is confirmed.

  Mechanism: implement INTACustomDockableForm, RegisterDockableForm once, then
  CreateDockableForm to get a dockable TCustomForm.  A FreeNotification watcher
  nils our form variable if the IDE frees the panel (no dangling pointer) --
  version-independent (the older RegisterFieldAddress is not in this ToolsAPI).
  Teardown unregisters the dockable form -- same defensive shutdown discipline
  as the rest of the plugin (avoids unload AVs). }

interface

/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.DockForm.ShowDragLintDockButterfly (DragLint.Plugin.DockForm.pas), DragLint.Plugin.DockForm.ShowDragLintDockHelpLine (DragLint.Plugin.DockForm.pas), DragLint.Plugin.DockForm.ShowDragLintDockLintOptions (DragLint.Plugin.DockForm.pas), DragLint.Plugin.DockForm.ShowDragLintDockUsesDeps (DragLint.Plugin.DockForm.pas), DragLint.Plugin.Editor.InvokeDockPanel (DragLint.Plugin.Editor.pas)</para>
/// <para>Calls: DragLint.Plugin.DockForm.RegisterDragLintDockable, Supports</para>
/// <seealso cref="DragLint.Plugin.DockForm.RegisterDragLintDockable"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure ShowDragLintDock; { open / focus the dockable panel }
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.DockForm.ShowDragLintDock (DragLint.Plugin.DockForm.pas), DragLint.Plugin.Wizard.Register (DragLint.Plugin.Wizard.pas)</para>
/// <para>Calls: Supports</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure RegisterDragLintDockable; { register at startup so the IDE restores a saved docked instance }
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.DockForm.finalization (DragLint.Plugin.DockForm.pas), DragLint.Plugin.Wizard.TDragLintWizard.Destroyed (DragLint.Plugin.Wizard.pas)</para>
/// <para>Calls: FreeAndNil, Supports</para>
/// <para>Catches: Exception (empty)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure UnregisterDragLintDock; { idempotent teardown }

/// <summary>Shows the drag-lint dock and selects the Lint Options tab. Used by the
/// Project Manager "Project Rules..." action so a right-click lands on rules.</summary>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.OptionsFrames.TDLLinterOptionsFrame.BtnEditRulesClick (DragLint.Plugin.OptionsFrames.pas), DragLint.Plugin.ProjectMenu.TDLProjectRulesMenu.Execute (DragLint.Plugin.ProjectMenu.pas)</para>
/// <para>Calls: DragLint.Plugin.DockForm.ShowDragLintDock, DragLint.Plugin.DockForm.TDragLintDockFrame.SelectLintOptionsTab</para>
/// <seealso cref="DragLint.Plugin.DockForm.ShowDragLintDock"/>
/// <seealso cref="DragLint.Plugin.DockForm.TDragLintDockFrame.SelectLintOptionsTab"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure ShowDragLintDockLintOptions;

/// <summary>Shows the drag-lint dock and puts the caret in its help line
/// (drag-lint &gt; Help &gt; Help on a feature...).</summary>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.Editor.InvokeHelpOnFeature (DragLint.Plugin.Editor.pas)</para>
/// <para>Calls: DragLint.Plugin.DockForm.ShowDragLintDock, DragLint.Plugin.DockForm.TDragLintDockFrame.FocusHelpLine</para>
/// <seealso cref="DragLint.Plugin.DockForm.ShowDragLintDock"/>
/// <seealso cref="DragLint.Plugin.DockForm.TDragLintDockFrame.FocusHelpLine"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure ShowDragLintDockHelpLine;

/// <summary>Shows the drag-lint dock and selects the Uses &amp; Deps tab -- the
/// reviewed-fix surface for uses-fix and reconcile-project.</summary>
/// <remarks>
/// Deliberately does NOT refresh either section. The tab runs nothing
/// until asked: uses-fix shadow-compiles once per candidate, so opening the
/// panel must never start work the user did not request.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.Editor.InvokeUsesDepsTab (DragLint.Plugin.Editor.pas)</para>
/// <para>Calls: DragLint.Plugin.DockForm.ShowDragLintDock, DragLint.Plugin.DockForm.TDragLintDockFrame.SelectUsesDepsTab</para>
/// <seealso cref="DragLint.Plugin.DockForm.ShowDragLintDock"/>
/// <seealso cref="DragLint.Plugin.DockForm.TDragLintDockFrame.SelectUsesDepsTab"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure ShowDragLintDockUsesDeps;

/// <summary>Shows the drag-lint dock and fills the Call Graph (butterfly) tab from
/// two reverse-calltree/1 JSON documents (see TDragLintDockFrame.PopulateButterfly).
/// Editor.pas's InvokeButterfly/ShowButterflyForQName call this instead of touching
/// GDockFrame directly, since TDragLintDockFrame is declared in this unit's
/// implementation section and is not visible from Editor.pas. No-op if the dock
/// frame is unavailable (mirrors ShowDragLintDockLintOptions's nil guard).</summary>
/// <param name="AQName"><!-- drag-lint:auto type -->const string</param>
/// <param name="ACallersJson"><!-- drag-lint:auto type -->const string</param>
/// <param name="ACalleesJson"><!-- drag-lint:auto type -->const string</param>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.Editor.ShowButterflyForQName (DragLint.Plugin.Editor.pas)</para>
/// <para>Calls: DragLint.Plugin.DockForm.ShowDragLintDock, DragLint.Plugin.DockForm.TDragLintDockFrame.PopulateButterfly</para>
/// <seealso cref="DragLint.Plugin.DockForm.ShowDragLintDock"/>
/// <seealso cref="DragLint.Plugin.DockForm.TDragLintDockFrame.PopulateButterfly"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure ShowDragLintDockButterfly(const AQName, ACallersJson, ACalleesJson: string);

/// <summary>Selects the docked panel's Diagnostics row for editor line ALine,
/// or clears that selection when the line carries no finding.</summary>
/// <param name="ALine">1-based editor line the caret is on.</param>
/// <returns>True when a row was selected.</returns>
/// <remarks>
/// The editor -> panel half of the caret/panel link. Does not show,
/// raise or focus the dock, and does not move the editor caret, so it is a
/// silent no-op when the panel is not open. Exported for the same reason as
/// ShowDragLintDockButterfly: TDragLintDockFrame is declared in this unit's
/// implementation section, so a caret poll elsewhere cannot reach GDockFrame.
/// Never raises.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.HoverTracker.TDragLintHoverHelper.DriveCaretPanelSelection (DragLint.Plugin.HoverTracker.pas)</para>
/// <para>Calls: DragLint.Plugin.StructureForm.SelectEmbeddedStructureDiagnosticForLine</para>
/// <para>Returns: False; SelectEmbeddedStructureDiagnosticForLine(GDockFrame.FStructure, ALine)</para>
/// <para>Catches: Exception (swallowed)</para>
/// <seealso cref="DragLint.Plugin.StructureForm.SelectEmbeddedStructureDiagnosticForLine"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function SelectDockedDiagnosticForLine(ALine: Integer): Boolean;

{ Batch E Task 3: cross-file "open at file:line" nav for butterfly tree nodes.
  Editor.pas's DLNavigateToSource is what we need (opens ANY file's source
  view, not just the current module), but Editor.pas already uses DockForm
  in its implementation section, so DockForm cannot uses-import Editor back
  (and DLNavigateToSource is implementation-private there anyway). Same hook
  pattern as SaveNotifier.GAfterSaveDiagHook: Editor.RegisterDragLintMenu
  assigns this to DLNavigateToSource during wizard init. Declared here in the
  interface section so Editor.pas (which does uses DockForm) can assign it. }
var
  GButterflyNav: procedure(const AFile: string; ALine: Integer) = nil;

  /// <summary>1.69 SHOW-GRAPH: draws a routine's butterfly as a graph (Editor.pas assigns DLShowButterflyAsGraph;
  /// same hook pattern as GButterflyNav). The Call Graph tab's Show as Graph button, its right-click item and the
  /// node-level "Show &lt;routine&gt; as Graph" call it with the qualified name and the depth chosen on the tab.</summary>
  GShowAsGraphHook: procedure(const AQName: string; ADepth: Integer) = nil;  // dl:ok mutable-global-variable@c27d -- REVIEWED 2026-12-15 v169 INT-ROLL6: a hook Editor.pas assigns once at wizard start, the GButterflyNav pattern: DockForm cannot use Editor (cycle)

implementation

uses
  System.SysUtils
  , System.Classes
  , System.IniFiles
  , System.Actions
  , System.JSON
  , System.Generics.Collections
  , Winapi.Windows
  , Winapi.Messages
  , Winapi.ShellAPI
  , Vcl.Controls
  , Vcl.Forms
  , Vcl.StdCtrls
  , Vcl.ComCtrls
  , Vcl.ActnList
  , Vcl.ImgList
  , Vcl.Menus
  , Vcl.ExtCtrls
  , Vcl.Dialogs    { ShowMessage: Show as Graph on an empty Call Graph tab (1.69) }
  , DesignIntf
  , { TEditState / TEditAction }
    ToolsAPI
  , DragLint.Plugin.StructureForm
  , DragLint.Plugin.DiagnosticCache
  , { DiagSetSignature for the watch refresh }
    DragLint.Plugin.DiagList
  , DragLint.Plugin.Telemetry
  , { TEMP debug telemetry }
    DragLint.Plugin.UsagesForm
  , DragLint.Plugin.SearchForm
  , DragLint.Plugin.GraphWindow
  , DragLint.Plugin.DbResolver
  , DragLint.Plugin.EditViewNotifier
  , { v0.47: ForceGutterRepaint }
    DragLint.Plugin.Settings
  , DragLint.Plugin.JobQueue
  , DragLint.Plugin.StatusBar
  , DragLint.Plugin.LintOptionsFrame
  , DragLint.Plugin.LiveDiagnostics { RequestRelint after a save of the rules }
  , DragLint.Plugin.UsesDepsFrame
  , DragLint.Plugin.ExeResolver
  , DragLint.Plugin.HelpLine
  , DragLint.Plugin.HelpIndex   { DLHelpIdForDockTab }
  , DragLint.Plugin.Help        { DLOpenHelp / DLSharedHelpIndex }
  , DragLint.Plugin.ThemeHook
  , DragLint.Plugin.TreeSelection
  ;

{$R *.dfm}

type
  { Batch E Task 3: attached via TTreeNode.Data (AddChildObject) so a
    double-click can jump straight to the caller/callee's source location
    without re-parsing the node caption. Owned by FNavList (OwnsObjects=True)
    -- never freed individually. }
  TNav = class
    FFile: string;
    FLine: Integer;
    FQName: string; { 1.69 SHOW-GRAPH: the routine, for "Show <routine> as Graph" (no " (cycle)" suffix) }
    constructor Create(const AFile: string; ALine: Integer);
  end;

{ v0.42: the dock panel hosts a tabbed view of the drag-lint tools:
    Structure, Search (no grep), and Find Usages. The form-reparent embeds
    (Structure, Find Usages) are built in HandleInitTimer, one message turn
    after construction, because reparenting a TForm while the IDE is still
    constructing the dock host AV'd. }
  TDragLintDockFrame = class(TCustomFrame)
    private
      FPages         : TPageControl;
      FStatusBar     : TDragLintStatusBar; { v0.65.1: R2 job-queue status strip (alBottom) }
      FHelpLine      : TDLHelpLine       ; { 2026-10-23: help line (alTop), spec ide-help-line 3.4 }
      FStructure     : TForm       ; { embedded TDragLintStructureForm }
      FTabStruct          : TTabSheet   ;
      FTabUnifiedSearch   : TTabSheet   ;
      FTabUsages          : TTabSheet   ;
      FTabLintOptions     : TTabSheet   ;
      { The SIXTH tab. Named `Uses & Deps`, not `Uses`, because `Find
        Usages` is already two tabs to its left and the two would sit
        adjacent meaning unrelated things -- who REFERENCES a symbol versus
        uses-clause hygiene. }
      FTabUsesDeps        : TTabSheet   ;
      { FTabGraph was DELETED here (session 78). It was declared and never
        assigned -- the v0.46 Graph tab became its own dockable tool window
        and the field outlived it. It was inert, but it is what made a tab
        COUNT taken from this field list come out one too high, which is the
        same habit that produced two other wrong numbers in session 77:
        count what is CONSTRUCTED, not what is declared. }
      FTabButterfly  : TTabSheet   ; { Batch E Task 3: Call Graph (butterfly) tab }
      FButterflyTree : TTreeView   ;
      FNavList       : TObjectList<TNav>; { owns TNav nodes attached to FButterflyTree.Items[].Data }
      FButterflyQName: string      ; { 1.69 SHOW-GRAPH: the routine the tab shows }
      FGraphDepth    : TComboBox   ; { 1.69 SHOW-GRAPH: depth 1/2/3 of Show as Graph }
      FGraphNodeItem : TMenuItem   ; { 1.69 SHOW-GRAPH: "Show <routine> as Graph", re-captioned on popup }
      FInited        : Boolean     ;
      FInitTimer     : TTimer      ; { v0.42: defers the embed off the ctor }
      FWatchTimer    : TTimer      ; { v0.46: auto-refresh Structure on code-tab switch }
      FLastStructFile: string      ;
      FLastDiagCount : Integer     ; { v0.46: refresh Diagnostics node when cache changes }
      FLastDiagSig   : Cardinal    ; { 2026-10-13: content signature -- a same-count change refreshes too }
      { 2026-10-23 F1 (spec ide-help-line 3.5): the form whose OnKeyDown we
        chained, and the handler that was there before us. }
      FHookedForm     : TCustomForm ;
      FPrevFormKeyDown: TKeyEvent   ;
      procedure HandlePageChange(Sender: TObject);
      procedure HandleInitTimer (Sender: TObject);
      procedure HandleWatchTimer(Sender: TObject);
      function AddTab(const ACaption: string): TTabSheet;
      procedure AddPlaceholder(ATab: TTabSheet; const AText: string);
      { ResolveExe / ResolveDbArgs / BuildGraphTab / HandleOpenGraph were
        DELETED here (session 78) with the dead FTabGraph field. All four
        served the in-dock Graph tab, which became its own dockable tool
        window in v0.46; the code outlived the tab and the compiler had been
        saying so (H2219, three times) ever since. Removed while this file
        was open for the Uses & Deps tab rather than left to accumulate. }
      procedure ButterflyTreeDblClick(Sender: TObject);
      procedure BuildShowGraphControls;
      function SelectedGraphQName: string;
      function GraphDepth: Integer;
      procedure HandleShowGraphClick(Sender: TObject);
      procedure HandleShowNodeGraphClick(Sender: TObject);
      procedure HandleButterflyPopup(Sender: TObject);
      procedure HookDockFormKeys;
      procedure UnhookDockFormKeys;
      procedure HandleDockFormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
      procedure OpenHelpForActiveTab;
      { F1 when the dock is DOCKED: the host's KeyPreview never sees it, but
        DefWindowProc walks WM_HELP up the parent chain to this frame. }
      procedure WMHelp(var Message: TWMHelp); message WM_HELP;
    public
      constructor Create(AOwner: TComponent); override;
      destructor Destroy; override;
      /// <summary>Selects the Lint Options tab, if the page control and tab exist.
      /// Public so external callers (e.g. the Project Manager "Project Rules..."
      /// action) can jump straight to it without touching private frame internals.</summary>
      procedure SelectLintOptionsTab;
      /// <summary>Brings the Uses &amp; Deps tab to the front. Does not query.</summary>
      procedure SelectUsesDepsTab;
      /// <summary>Fills the Call Graph (butterfly) tab from two reverse-calltree/1
      /// JSON documents -- ACallersJson (who calls AQName) under a "Callers of
      /// AQName (N)" root and ACalleesJson (what AQName calls) under a
      /// "Callees of AQName (N)" root -- then selects the tab. Empty/failed
      /// JSON yields a "(0)" root, never an error. Double-clicking a node with
      /// a file jumps to file:line.</summary>
      procedure PopulateButterfly(const AQName, ACallersJson, ACalleesJson: string);
      /// <summary>Brings the Call Graph tab to the front.</summary>
      procedure SelectButterflyTab;
      /// <summary>Puts the caret in the help line's edit (drag-lint &gt; Help &gt;
      /// Help on a feature...). Does nothing while the frame cannot take focus.</summary>
      procedure FocusHelpLine;
  end;

  TDragLintDockable = class(TInterfacedObject, INTACustomDockableForm)
    public
      function GetCaption   : string;
      function GetIdentifier: string;
      function GetFrameClass: TCustomFrameClass;
      procedure FrameCreated(AFrame: TCustomFrame);
      function GetMenuActionList: TCustomActionList;
      function GetMenuImageList : TCustomImageList;
      procedure CustomizePopupMenu(PopupMenu: TPopupMenu);
      function GetToolBarActionList: TCustomActionList;
      function GetToolBarImageList : TCustomImageList;
      procedure CustomizeToolBar(ToolBar: TToolBar);
      procedure SaveWindowState(Desktop: TCustomIniFile; const Section: string; IsProject: Boolean);
      procedure LoadWindowState(Desktop: TCustomIniFile; const Section: string);
      function GetEditState: TEditState                ;
      function EditAction(Action: TEditAction): Boolean;
  end;

  { Nils GForm when the IDE frees the panel, so a later Show cannot touch a
    dangling pointer.  (Replaces the older RegisterFieldAddress mechanism.) }
  TFormWatch = class(TComponent)
    protected
      procedure Notification(AComponent: TComponent; Operation: TOperation); override;
  end;

const
  DOCK_IDENTIFIER = 'DragLintDockable';

var
  GDockable  : INTACustomDockableForm = nil;
  GForm      : TCustomForm            = nil           ;
  GRegistered: Boolean                = False             ;
  GWatch     : TFormWatch             = nil            ;
  GDockFrame : TDragLintDockFrame     = nil            ; { v0.94: captured in FrameCreated so ShowDragLintDockLintOptions can reach FPages/FTabLintOptions without breaking the frame's encapsulation }

  { ---- frame (placeholder content) ---------------------------------------- }

function TDragLintDockFrame.AddTab(const ACaption: string): TTabSheet;
begin
  Result:= TTabSheet.Create(FPages);
  Result.PageControl:= FPages;
  Result.Caption    := ACaption;
end;

procedure TDragLintDockFrame.AddPlaceholder(ATab: TTabSheet; const AText: string);
var
  L: TLabel;
begin
  L:= TLabel.Create(ATab);
  L.Parent   := ATab;
  L.Align    := alClient;
  L.Alignment:= taCenter;
  L.Layout   := tlCenter;
  L.WordWrap := True;
  L.Caption  := AText;
end;

constructor TDragLintDockFrame.Create(AOwner: TComponent);
begin
  inherited;

  { v0.65.1: R2 job-queue status strip along the bottom, visible across all tabs.
    Created before the page control so the alClient pages fill the area above it. }
  FStatusBar:= TDragLintStatusBar.Create(Self);
  FStatusBar.Parent:= Self;

  { 2026-10-23: the help line along the top (alTop), created before the page
    control for the same reason as the strip: alClient fills what is left. }
  FHelpLine:= TDLHelpLine.Create(Self);
  FHelpLine.Parent:= Self;

  FPages:= TPageControl.Create(Self);
  FPages.Parent  := Self;
  FPages.Align   := alClient;
  FPages.OnChange:= HandlePageChange;

  { Tabs are created here (empty); the form-reparent embeds (Structure,
    Find Usages) are filled in HandleInitTimer, one message turn later, because
    reparenting a TForm during the IDE's dock construction AV'd. }
  FTabStruct       := AddTab('Structure'      );
  FTabUnifiedSearch:= AddTab('Search (no grep)');
  FTabUsages       := AddTab('Find Usages'    );
  FTabLintOptions  := AddTab('Lint Options'   );
  FTabUsesDeps     := AddTab('Uses && Deps'   ); { a single & is an accelerator mark: the tab read "Uses _Deps" }
  { v0.46: the Graph tab was removed -- the graph is now its own dockable tool
    window (View > Tool Windows > drag-lint Graph), so the in-dock launcher tab
    was just stale clutter. }

  { Batch E Task 3: butterfly Call Graph tab -- callers + callees TTreeView,
    filled later via PopulateButterfly (Task 4 shells the CLI and calls it). }
  FNavList:= TObjectList<TNav>.Create(True);
  FTabButterfly := AddTab('Call Graph');
  FButterflyTree := TTreeView.Create(Self);
  FButterflyTree.Parent        := FTabButterfly;
  FButterflyTree.Align         := alClient;
  FButterflyTree.ReadOnly      := True;
  FButterflyTree.ShowLines     := True;
  FButterflyTree.HideSelection := False;
  ShowSelectionInThemeColors(FButterflyTree);
  FButterflyTree.OnDblClick    := ButterflyTreeDblClick;
  FButterflyTree.RightClickSelect:= True; { 1.69 SHOW-GRAPH: the node menu acts on the node under the mouse }
  BuildShowGraphControls;

  FPages.ActivePage:= FTabStruct;

  FInitTimer:= TTimer.Create(Self);
  FInitTimer.Interval:= 50;
  FInitTimer.OnTimer := HandleInitTimer;
  FInitTimer.Enabled := True;

  { v0.46: auto-refresh the Structure tab when the active code unit changes
    (switching editor tabs), not only when the Structure tab is re-selected. }
  FWatchTimer:= TTimer.Create(Self);
  FWatchTimer.Interval:= 400;
  FWatchTimer.OnTimer := HandleWatchTimer;
  FWatchTimer.Enabled := True;
end; // constructor

destructor TDragLintDockFrame.Destroy;
begin
  { v0.94: secondary net alongside TFormWatch.Notification -- guard with
    identity check in case a second frame instance was created meanwhile. }
  if GDockFrame = Self then GDockFrame:= nil;
  UnhookDockFormKeys;
  FNavList.Free; { Batch E Task 3: frees every TNav attached to FButterflyTree nodes }
  inherited;
end;

procedure TDragLintDockFrame.SelectLintOptionsTab;
begin
  if (FPages <> nil) and (FTabLintOptions <> nil) then FPages.ActivePage:= FTabLintOptions;
end;

procedure TDragLintDockFrame.FocusHelpLine;
begin
  if FHelpLine <> nil then FHelpLine.FocusEdit;
end;

procedure TDragLintDockFrame.SelectUsesDepsTab;
begin
  if (FPages <> nil) and (FTabUsesDeps <> nil) then FPages.ActivePage:= FTabUsesDeps;
end;

{ ---- TNav ----------------------------------------------------------------- }

constructor TNav.Create(const AFile: string; ALine: Integer);
begin
  inherited Create;
  FFile:= AFile;
  FLine:= ALine;
end;

{ ---- butterfly Call Graph tab ---------------------------------------------
  Batch E Task 3: renders two reverse-calltree/1 JSON documents (callers of
  AQName, callees of AQName) into one TTreeView under "Callers (N)" / "Callees
  (N)" roots. Task 4 shells the CLI and calls PopulateButterfly; this unit only
  owns the tab, the tree, and the JSON walk. }

procedure TDragLintDockFrame.PopulateButterfly(const AQName, ACallersJson, ACalleesJson: string);

  procedure WalkArray(const AArr: TJSONArray; AParent: TTreeNode);
  var
    i    : Integer    ;
    Obj  : TJSONObject;
    QN, F: string      ;
    Ln   : Integer     ;
    Cyc  : Boolean     ;
    Node : TTreeNode   ;
    Nav  : TNav        ;
    Kids : TJSONArray  ;
  begin
    if AArr = nil then Exit;
    for i:= 0 to AArr.Count - 1 do
    begin
      if not (AArr.Items[i] is TJSONObject) then Continue;
      Obj:= AArr.Items[i] as TJSONObject;
      QN := Obj.GetValue<string>('qname', '');
      F  := Obj.GetValue<string>('file', '');
      Ln := Obj.GetValue<Integer>('line', 0);
      Cyc:= False; Obj.TryGetValue<Boolean>('cycle', Cyc);
      if Cyc then QN:= QN + ' (cycle)';
      Nav := TNav.Create(F, Ln); FNavList.Add(Nav);
      Nav.FQName:= Obj.GetValue<string>('qname', '');
      Node:= FButterflyTree.Items.AddChildObject(AParent, QN, Nav);
      if (not Cyc) and Obj.TryGetValue<TJSONArray>('callers', Kids) then
        WalkArray(Kids, Node);
    end;
  end;

var
  CallersV, CalleesV      : TJSONValue  ;
  CallersRoot, CalleesRoot: TJSONObject ;
  RootCallers, RootCallees: TTreeNode   ;
  Arr                     : TJSONArray  ;
  NC, NF                  : Integer     ;
begin
  FButterflyQName:= AQName;
  FButterflyTree.Items.BeginUpdate;
  try
    FButterflyTree.Items.Clear;
    FNavList.Clear; { frees prior TNav objects (OwnsObjects=True) }

    CallersV:= nil; CalleesV:= nil;
    try CallersV:= TJSONObject.ParseJSONValue(ACallersJson); except CallersV:= nil; end;
    try CalleesV:= TJSONObject.ParseJSONValue(ACalleesJson); except CalleesV:= nil; end;
    try
      CallersRoot:= nil; CalleesRoot:= nil;
      if CallersV is TJSONObject then TJSONObject(CallersV).TryGetValue<TJSONObject>('root', CallersRoot);
      if CalleesV is TJSONObject then TJSONObject(CalleesV).TryGetValue<TJSONObject>('root', CalleesRoot);

      NC:= 0;
      if (CallersRoot <> nil) and CallersRoot.TryGetValue<TJSONArray>('callers', Arr) then NC:= Arr.Count;
      RootCallers:= FButterflyTree.Items.Add(nil, Format('Callers of %s (%d)', [AQName, NC]));
      if (CallersRoot <> nil) and CallersRoot.TryGetValue<TJSONArray>('callers', Arr) then WalkArray(Arr, RootCallers);

      NF:= 0;
      if (CalleesRoot <> nil) and CalleesRoot.TryGetValue<TJSONArray>('callers', Arr) then NF:= Arr.Count;
      RootCallees:= FButterflyTree.Items.Add(nil, Format('Callees of %s (%d)', [AQName, NF]));
      if (CalleesRoot <> nil) and CalleesRoot.TryGetValue<TJSONArray>('callers', Arr) then WalkArray(Arr, RootCallees);

      RootCallers.Expand(True);
      RootCallees.Expand(True);
    finally
      CallersV.Free;
      CalleesV.Free;
    end;
  finally
    FButterflyTree.Items.EndUpdate;
  end;
  SelectButterflyTab;
end; // procedure

{ ---- 1.69 SHOW-GRAPH: "Show as Graph" on the Call Graph tab ---------------
  Owner 2026-12-11: a BUTTON and a RIGHT-CLICK item on the tab, plus a node-level item that re-roots on the clicked
  routine. Depth 1/2/3 (the verb's --depth). The drawing is the engine's (butterfly --render); this tab only asks. }

procedure TDragLintDockFrame.BuildShowGraphControls;
const
  BAR_HEIGHT = 30;
  GAP = 6;
  DEFAULT_DEPTH_INDEX = 1;  { depth 2 }
var
  Bar: TPanel;
  Btn: TButton;
  Lbl: TLabel;
  Pop: TPopupMenu;
  Item: TMenuItem;
begin
  Bar:= TPanel.Create(Self);
  Bar.Parent:= FTabButterfly;
  Bar.Align:= alTop;
  Bar.Height:= BAR_HEIGHT;
  Bar.BevelOuter:= bvNone;
  Bar.ShowCaption:= False;

  Btn:= TButton.Create(Self);
  Btn.Parent:= Bar;
  Btn.Caption:= 'Show as Graph';
  Btn.Hint:= 'Draw this call graph (callers + callees) as a picture in the drag-lint Chart window';
  Btn.ShowHint:= True;
  Btn.SetBounds(GAP, (BAR_HEIGHT - Btn.Height) div 2, Btn.Width + 2 * GAP * 2, Btn.Height);
  Btn.OnClick:= HandleShowGraphClick;

  Lbl:= TLabel.Create(Self);
  Lbl.Parent:= Bar;
  Lbl.Caption:= 'Depth:';
  Lbl.Left:= Btn.Left + Btn.Width + 2 * GAP;
  Lbl.Top:= (BAR_HEIGHT - Lbl.Height) div 2;

  FGraphDepth:= TComboBox.Create(Self);
  FGraphDepth.Parent:= Bar;
  FGraphDepth.Style:= csDropDownList;
  FGraphDepth.Items.CommaText:= '1,2,3';
  FGraphDepth.ItemIndex:= DEFAULT_DEPTH_INDEX;
  FGraphDepth.Width:= 4 * GAP * 2;
  FGraphDepth.Left:= Lbl.Left + Lbl.Width + GAP;
  FGraphDepth.Top:= (BAR_HEIGHT - FGraphDepth.Height) div 2;
  FGraphDepth.Hint:= 'How many levels of callers and callees the graph draws';
  FGraphDepth.ShowHint:= True;

  Pop:= TPopupMenu.Create(Self);
  Pop.OnPopup:= HandleButterflyPopup;
  Item:= TMenuItem.Create(Pop);
  Item.Caption:= 'Show as Graph';
  Item.OnClick:= HandleShowGraphClick;
  Pop.Items.Add(Item);
  FGraphNodeItem:= TMenuItem.Create(Pop);
  FGraphNodeItem.Caption:= 'Show routine as Graph';
  FGraphNodeItem.OnClick:= HandleShowNodeGraphClick;
  Pop.Items.Add(FGraphNodeItem);
  FButterflyTree.PopupMenu:= Pop;
end;

function TDragLintDockFrame.GraphDepth: Integer;
begin
  Result:= if (FGraphDepth <> nil) and (FGraphDepth.ItemIndex >= 0) then FGraphDepth.ItemIndex + 1 else 2;
end;

function TDragLintDockFrame.SelectedGraphQName: string;
var
  N: TTreeNode;
begin
  Result:= '';
  N:= FButterflyTree.Selected;
  if (N <> nil) and (TObject(N.Data) is TNav) then Result:= TNav(N.Data).FQName;
end;

procedure TDragLintDockFrame.HandleButterflyPopup(Sender: TObject);
var
  Q: string;
begin
  Q:= SelectedGraphQName;
  FGraphNodeItem.Visible:= Q <> '';
  FGraphNodeItem.Caption:= 'Show ' + Q + ' as Graph';
end;

procedure TDragLintDockFrame.HandleShowGraphClick(Sender: TObject);
begin
  if FButterflyQName = '' then
  begin
    IdeShowMessage('drag-lint: the Call Graph tab is empty -- run drag-lint > Uses & Dependencies > Call Graph (Butterfly)... first.');
    Exit;
  end;
  if Assigned(GShowAsGraphHook) then GShowAsGraphHook(FButterflyQName, GraphDepth);
end;

procedure TDragLintDockFrame.HandleShowNodeGraphClick(Sender: TObject);
var
  Q: string;
begin
  Q:= SelectedGraphQName;
  if (Q <> '') and Assigned(GShowAsGraphHook) then GShowAsGraphHook(Q, GraphDepth);
end;

procedure TDragLintDockFrame.SelectButterflyTab;begin
  if (FPages <> nil) and (FTabButterfly <> nil) then FPages.ActivePage:= FTabButterfly;
end;

procedure TDragLintDockFrame.ButterflyTreeDblClick(Sender: TObject);
var
  N  : TTreeNode;
  Nav: TNav     ;
begin
  N:= FButterflyTree.Selected;
  if N = nil then Exit;
  if not (TObject(N.Data) is TNav) then Exit;
  Nav:= TNav(N.Data);
  if (Nav.FFile <> '') and (Nav.FLine > 0) and Assigned(GButterflyNav) then
    GButterflyNav(Nav.FFile, Nav.FLine);
end;

procedure TDragLintDockFrame.HandleWatchTimer(Sender: TObject);
var
  ES     : IOTAEditorServices;
  Buf    : IOTAEditBuffer    ;
  CurFile: string            ;
begin
  if (FStructure = nil) or (FPages = nil) then Exit;
  if FPages.ActivePage <> FTabStruct then Exit; { only when Structure is shown }
  CurFile:= '';
  try
    if Supports(BorlandIDEServices, IOTAEditorServices, ES) and (ES <> nil) then
    begin
      Buf:= ES.TopBuffer;
      if Buf <> nil then CurFile:= Buf.FileName;
    end;
  except
    Exit;
  end;
  { CLOSING THE LAST EDITOR IS A FILE CHANGE TOO.

    This used to read `(CurFile <> '') and not SameText(...)`, so the one
    transition it never noticed was the transition to NOTHING. After File >
    Close All the panel went on showing the last file's diagnostics and code
    elements indefinitely -- stale data that looks exactly like current data.
    Reported from a live IDE, 2026-08-27.

    The clearing code already existed and was simply never reached:
    TDragLintStructureForm.RefreshForFile('') empties both lists and captions
    the panel '(no active editor)'. The guard was the whole bug.

    Startup is unaffected: FLastStructFile starts empty too, so SameText('','')
    is True and no refresh fires until something actually opens. }
  if not SameText(CurFile, FLastStructFile) then
  begin
    FLastStructFile:= CurFile;
    if CurFile <> '' then FLastDiagCount:= Length(Cache.GetForFile(CurFile))
    else                  FLastDiagCount:= 0;
    FLastDiagSig:= if CurFile <> '' then DiagSetSignature(Cache.GetForFile(CurFile)) else 0;
    if CurFile <> '' then
      DLT('dock', Format('watch: file change -> %s (full structure refresh)', [ExtractFileName(CurFile)]))
    else
      DLT('dock', 'watch: no editor left open -> clearing the structure panel');
    try RefreshEmbeddedStructure(FStructure); except end;
    Exit;
  end;

  { v0.46: same file, but the lint may have populated the cache AFTER the last
    full refresh -> update just the Diagnostics node when the count changes.
    Fixes "Diagnostics (0)" while the gutter already shows the markers. }
  if CurFile <> '' then
  begin
    { Compared by CONTENT, not count (owner report 2026-10-13): a re-lint
      that swaps two findings for two others keeps the count, and the count
      test alone left the panel showing findings that were already gone. }
    var CurDiags: TArray<TDragLintDiagnostic>:= Cache.GetForFile(CurFile);
    var DiagN: Integer:= Length(CurDiags);
    var DiagSig: Cardinal:= DiagSetSignature(CurDiags);
    if (DiagN <> FLastDiagCount) or (DiagSig <> FLastDiagSig) then
    begin
      DLT('dock', Format('watch: diag count %d -> %d (content %s) for %s (diag-only refresh)', [FLastDiagCount, DiagN, if DiagSig <> FLastDiagSig then 'changed' else 'same', ExtractFileName(CurFile)]));
      FLastDiagCount:= DiagN;
      FLastDiagSig  := DiagSig;
      try
        RefreshEmbeddedStructureDiagnostics(FStructure);
      except
        on E: Exception do DLT('dock', 'watch: diag-only refresh failed: ' + E.ClassName + ': ' + E.Message);
      end;
      { v0.47: the diagnostic cache changed -> also force the editor gutter to
        redraw from this reliable 400ms timer context, as a fallback in case a
        path's immediate ForceGutterRepaint was missed. }
      try ForceGutterRepaint; except end;
    end;
  end;

  { v0.48: a compile just pushed findings -> auto-scroll the embedded Structure to
    the Diagnostics section (if it has any), once. The flag is set by the compile
    and consumed here regardless of whether the diag count changed, so even a
    same-count refresh still jumps. Honors AutoJumpToDiagnostics. }
  if GScrollStructureToDiagPending then
  begin
    GScrollStructureToDiagPending:= False;
    if LoadSettings.AutoJumpToDiagnostics then
    begin
      try RefreshEmbeddedStructureDiagnostics(FStructure); except end;
      try ScrollEmbeddedStructureToDiagnostics(FStructure); except end;
    end;
  end;
end; // procedure

procedure TDragLintDockFrame.HandleInitTimer(Sender: TObject);
begin
  FInitTimer.Enabled:= False;
  if FInited then Exit;
  FInited:= True;

  try
    FStructure:= CreateEmbeddedStructure(Self, FTabStruct);
  except
    on E: Exception do
    begin
      FStructure:= nil;
      AddPlaceholder(FTabStruct, 'Structure failed to load: ' + E.Message);
    end;
  end;

  try
    CreateEmbeddedSearch(Self, FTabUnifiedSearch);
  except
    on E: Exception do AddPlaceholder(FTabUnifiedSearch, 'Search failed to load: ' + E.Message);
  end;

  try
    CreateEmbeddedUsages(Self, FTabUsages);
  except
    on E: Exception do AddPlaceholder(FTabUsages, 'Find Usages failed to load: ' + E.Message);
  end;

  try
    CreateEmbeddedLintOptions(Self, FTabLintOptions, RequestRelint);
  except
    on E: Exception do AddPlaceholder(FTabLintOptions, 'Lint Options failed to load: ' + E.Message);
  end;

  { Its own try/except like every neighbour above: one tab failing to build
    must not cost the user the other five. }
  try
    CreateEmbeddedUsesDeps(Self, FTabUsesDeps);
  except
    on E: Exception do AddPlaceholder(FTabUsesDeps, 'Uses & Deps failed to load: ' + E.Message);
  end;

  { Here, not in the constructor: the frame is parented to its dock form by now. }
  HookDockFormKeys;
end; // procedure

type
  { KeyPreview / OnKeyDown are protected on TCustomForm. }
  TDockFormAccess = class(TCustomForm);

procedure TDragLintDockFrame.HookDockFormKeys;
var
  Form: TCustomForm;
begin
  { The dock form itself (TopForm = False): when it floats, its KeyPreview sees
    F1 first. Chained, never replaced -- the IDE may have its own handler. }
  Form:= GetParentForm(Self, False);
  if (Form = nil) or (Form = FHookedForm) then Exit;
  UnhookDockFormKeys;
  FHookedForm:= Form;
  FPrevFormKeyDown:= TDockFormAccess(Form).OnKeyDown;
  TDockFormAccess(Form).KeyPreview:= True;
  TDockFormAccess(Form).OnKeyDown := HandleDockFormKeyDown;
end; // procedure

procedure TDragLintDockFrame.UnhookDockFormKeys;
var
  Ours   : TKeyEvent;
  Current: TKeyEvent;
begin
  if FHookedForm = nil then Exit;
  Ours   := HandleDockFormKeyDown;
  Current:= TDockFormAccess(FHookedForm).OnKeyDown;
  { Restore only if nobody chained after us. }
  if (TMethod(Current).Code = TMethod(Ours).Code) and (TMethod(Current).Data = TMethod(Ours).Data) then
    TDockFormAccess(FHookedForm).OnKeyDown:= FPrevFormKeyDown;
  FHookedForm     := nil;
  FPrevFormKeyDown:= nil;
end; // procedure

procedure TDragLintDockFrame.OpenHelpForActiveTab;
var
  Caption: string;
begin
  Caption:= if (FPages <> nil) and (FPages.ActivePage <> nil) then FPages.ActivePage.Caption else '';
  DLOpenHelp(DLHelpIdForDockTab(Caption, DLSharedHelpIndex.Entries));
end; // procedure

procedure TDragLintDockFrame.HandleDockFormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  { Only for F1 pressed INSIDE this frame: the same form may host other panes. }
  if (Key = VK_F1) and (Shift = []) and (Screen.ActiveControl <> nil) and ContainsControl(Screen.ActiveControl) then
  begin
    Key:= 0;
    OpenHelpForActiveTab;
    Exit;
  end; // if
  if Assigned(FPrevFormKeyDown) then FPrevFormKeyDown(Sender, Key, Shift);
end; // procedure

procedure TDragLintDockFrame.WMHelp(var Message: TWMHelp);
begin
  OpenHelpForActiveTab;
  Message.Result:= 1;
end; // procedure

procedure TDragLintDockFrame.HandlePageChange(Sender: TObject);begin
  { Re-read the active editor file whenever the Structure tab comes forward. }
  if (FPages.ActivePage = FTabStruct) and (FStructure <> nil) then RefreshEmbeddedStructure(FStructure);
end;

{ ---- free watcher -------------------------------------------------------- }

procedure TFormWatch.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited;
  if (Operation = opRemove) and (AComponent = GForm) then
  begin
    GForm:= nil;
    GDockFrame:= nil; { v0.94: the frame is owned by GForm and dies with it }
  end;
end;

{ ---- INTACustomDockableForm --------------------------------------------- }

function TDragLintDockable.GetCaption: string;
begin
  Result:= 'drag-lint';
end;

function TDragLintDockable.GetIdentifier: string;
begin
  Result:= DOCK_IDENTIFIER;
end;

function TDragLintDockable.GetFrameClass: TCustomFrameClass;
begin
  Result:= TDragLintDockFrame;
end;

procedure TDragLintDockable.FrameCreated(AFrame: TCustomFrame);
begin
  { v0.94: capture the frame instance so ShowDragLintDockLintOptions can select
    its Lint Options tab later without a module-level ref to private fields. }
  if AFrame is TDragLintDockFrame then GDockFrame:= TDragLintDockFrame(AFrame);
end;

function TDragLintDockable.GetMenuActionList: TCustomActionList;
begin
  Result:= nil;
end;

function TDragLintDockable.GetMenuImageList: TCustomImageList;
begin
  Result:= nil;
end;

procedure TDragLintDockable.CustomizePopupMenu(PopupMenu: TPopupMenu);
begin
end;

function TDragLintDockable.GetToolBarActionList: TCustomActionList;
begin
  Result:= nil;
end;

function TDragLintDockable.GetToolBarImageList: TCustomImageList;
begin
  Result:= nil;
end;

procedure TDragLintDockable.CustomizeToolBar(ToolBar: TToolBar);
begin
end;

procedure TDragLintDockable.SaveWindowState(Desktop: TCustomIniFile; const Section: string; IsProject: Boolean);
begin
end;

procedure TDragLintDockable.LoadWindowState(Desktop: TCustomIniFile; const Section: string);
begin
end;

function TDragLintDockable.GetEditState: TEditState;
begin
  Result:= [];
end;

function TDragLintDockable.EditAction(Action: TEditAction): Boolean;
begin
  Result:= False;
end;

{ ---- show / teardown ----------------------------------------------------- }

procedure RegisterDragLintDockable;
{ Register at plugin startup (from the wizard's Register) so the IDE can restore
  a saved docked instance when it reloads the desktop. Registering only inside
  ShowDragLintDock (on menu click) is too late for desktop restore. Idempotent. }
var
  NTA: INTAServices;
begin
  if GRegistered then Exit;
  if not Supports(BorlandIDEServices, INTAServices, NTA) then Exit;
  if GWatch    = nil then GWatch:= TFormWatch.Create(nil);
  if GDockable = nil then GDockable:= TDragLintDockable.Create;
  NTA.RegisterDockableForm(GDockable);
  GRegistered:= True;
end;

procedure ShowDragLintDock;
var
  NTA: INTAServices;
begin
  if not Supports(BorlandIDEServices, INTAServices, NTA) then Exit;

  RegisterDragLintDockable;

  if GForm = nil then
  begin
    GForm:= NTA.CreateDockableForm(GDockable);
    if GForm <> nil then GForm.FreeNotification(GWatch);
  end;

  if GForm <> nil then
  begin
    if GForm.WindowState = wsMinimized then GForm.WindowState:= wsNormal;
    GForm.Show;
  end;
end; // procedure

procedure ShowDragLintDockLintOptions;
begin
  ShowDragLintDock;
  if GDockFrame <> nil then GDockFrame.SelectLintOptionsTab;
end;

procedure ShowDragLintDockHelpLine;
begin
  ShowDragLintDock;
  if GDockFrame <> nil then GDockFrame.FocusHelpLine;
end;

procedure ShowDragLintDockUsesDeps;
begin
  ShowDragLintDock;
  if GDockFrame <> nil then GDockFrame.SelectUsesDepsTab;
end;

procedure ShowDragLintDockButterfly(const AQName, ACallersJson, ACalleesJson: string);
begin
  ShowDragLintDock;
  if GDockFrame <> nil then GDockFrame.PopulateButterfly(AQName, ACallersJson, ACalleesJson);
end;

function SelectDockedDiagnosticForLine(ALine: Integer): Boolean;
begin
  Result:= False;
  { Deliberately NOT ShowDragLintDock, unlike the two above. Those are invoked
    by a menu action -- the user asked to see the panel. This one fires off a
    caret poll, and opening a docked window because someone moved the caret
    would be the panel taking over the IDE. A closed panel is a silent no-op. }
  if GDockFrame = nil then Exit;
  { FStructure is private to TDragLintDockFrame, and this function is in the
    same unit, so Delphi's unit-scoped privacy already allows the read -- no
    accessor added and no encapsulation widened for other units. }
  try
    Result:= SelectEmbeddedStructureDiagnosticForLine(GDockFrame.FStructure, ALine);
  { The dl:ok review that used to sit on this line was REMOVED (session 78).
    `review-marker-unused` had been reporting it for a while: the handler
    below does something (Result:= False), so `try-except-swallowed` no
    longer fires here and the marker reviewed nothing. An inert marker is
    not harmless -- it is a permanent hint in every lint-all run, and a
    report with a permanent hint in it is one people learn to skim. If the
    rule ever fires here again it will be reported, and can be reviewed
    then, against the code as it is then. }
  except
    on E: Exception do
      { This runs several times a second off a timer. An exception escaping here
        would become a modal dialog while the user is typing, repeatedly, which
        is far worse than a selection that quietly fails to update. There is no
        report channel from a caret poll, and the visible effect -- the panel
        does not follow the caret -- is exactly what the user would see anyway
        if the panel were closed. }
      Result:= False;
  end;
end;

procedure UnregisterDragLintDock;
var
  NTA: INTAServices;
begin
  if Supports(BorlandIDEServices, INTAServices, NTA) then
  begin
    if GRegistered and (GDockable <> nil) then
    begin
      try NTA.UnregisterDockableForm(GDockable); except end;
      GRegistered:= False;
    end;
  end;
  GForm     := nil; { owned/freed by the IDE }
  GDockFrame:= nil; { owned by GForm, dies alongside it }
  GDockable := nil;
  FreeAndNil(GWatch);
end;

initialization

finalization
{ TEARDOWN BRACKETING. An access violation while the IDE closes leaves NOTHING
  in the log -- the process is going away and the handler that would have said
  so is part of what is being torn down. Bracketing every finalization that
  holds an IDE notifier or interface turns that into a NAMED unit: the last
  'begin' with no matching 'end' is where it died. Cheap, and it is the only
  thing that makes a shutdown AV diagnosable after the fact. }
  DLT('teardown', 'DockForm: finalization BEGIN');
try UnregisterDragLintDock; except end;

  DLT('teardown', 'DockForm: finalization END');

end.
