unit DragLint.Plugin.LintOptionsFrame;

{ TLintOptionsFrame: dock tab for per-project lint rule enable/disable and
  param editing.  Loads the rule catalog via "drag-lint rules --json", renders
  each category as a TGroupBox with per-rule TCheckBoxes and inline param
  editors (TSpinEdit for int params, TEdit for string/stringlist/bool), and
  round-trips the active project's drag-lint-lint.json via TLintConfigWriter.

  Design notes:
  - All controls are built dynamically in the constructor (no .dfm).
  - No ToolsAPI: GetActiveProjDir asks DLHostContext (R18), so the DL Console hosts this frame too.
  - ReloadCatalogAndConfig and Save are the two public operations.
  - A tri-state category checkbox (cbChecked/cbUnchecked/cbGrayed) lets the
    user enable or disable an entire rule group with one click.
  - A "Save" button (rather than autosave) is the round-trip trigger; simpler
    and safer than per-control change handlers mutating the file on every
    keystroke.

  Param routing (all params of all rules are round-tripped):
    naming scalar string params -> cfg.Naming.* fields (by param name):
      class_prefix     -> Naming.ClassPrefix    (under naming.type_prefix.class)
      exception_prefix -> Naming.ExceptionPrefix (naming.type_prefix.exception)
      interface_prefix -> Naming.InterfacePrefix (naming.type_prefix.interface)
      pointer_prefix   -> Naming.PointerPrefix   (naming.type_prefix.pointer)
      field_prefix     -> Naming.FieldPrefix
      param_prefix     -> Naming.ParamPrefix
      method_case      -> Naming.MethodCase
      local_case       -> Naming.LocalCase
      keyword_case     -> Naming.KeywordCase
    naming array params (TEdit, joined/split on comma):
      const_case           -> Naming.ConstCase (TArray<string>)
      hungarian_prefixes   -> Naming.HungarianPrefixes (TArray<string>)
    naming int param:
      min_identifier_len   -> Naming.MinIdentifierLen  (NOT the thresholds block)
    naming bool param (TEdit "true"/"false"):
      short_identifier_check -> Naming.ShortIdentifierCheck
    any other int param -> thresholds block via SetThreshold (e.g. complexity rules)
    routed by TLintConfigWriter.TryParamText / SetParamText (TEdit, lists joined/split on comma):
      ifdef_allow              -> IfdefAllow (ifdef-undefined-symbol; top-level key)
      platform_divergent_allow -> PlatformDivergentAllow (platform-divergent-define; top-level key)
      param_exempt             -> Naming.ParamExempt
      param_hungarian          -> Naming.ParamHungarian
      param_prefix             -> Naming.ParamPrefix (also put first in the accepted list when missing)
      param_prefixes           -> Naming.ParamPrefixes (the accepted list, as entered)
      exception_class          -> IndexGuardExceptionClass (params.index-possibly-out-of-range; an invalid
                                  class name is reported by Save and nothing is written)

  Naming preset combo (Task 7): a "Naming preset" TComboBox sits at the top
  of the "naming" category group box (Embarcadero (A...) / House (p...) /
  Custom). Selecting Embarcadero or House bulk-sets the 8 prefix/casing
  editors (param_prefix, field_prefix, class_prefix, exception_prefix,
  interface_prefix, pointer_prefix, method_case, local_case) to that
  bundle's values; the normal Save walk then persists them -- no separate
  write path. Custom is a detection-only sentinel: selecting it is a no-op,
  and it is shown automatically whenever the live values match neither
  bundle (including right after any manual edit to one of the 8 fields).
  See ApplyPreset / DetectAndSetPreset / NamingFieldChanged / PresetSelected.
}

interface

uses
  System.Classes
  , System.SysUtils { TProc }
  , System.Generics.Collections
  , Vcl.Controls
  , Vcl.Forms
  , Vcl.ExtCtrls
  , Vcl.StdCtrls
  , Vcl.Buttons
  , DRagLint.Lint.Config
  , DragLint.Plugin.CliAsync
  , DragLint.Plugin.SettingsStamp
  , DragLint.Plugin.UnreadStrip
  ;

type
  /// <summary>One saved naming-convention preset: a user-chosen Name plus
  /// the 8 prefix/casing values, indexed in the same order as
  /// NAMING_PRESET_PARAMS (param_prefix, field_prefix, class_prefix,
  /// exception_prefix, interface_prefix, pointer_prefix, method_case,
  /// local_case).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DragLint.Plugin.LintOptionsFrame.pas), DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.ReadNamingPresets (DragLint.Plugin.LintOptionsFrame.pas), DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.SavePresetClick (DragLint.Plugin.LintOptionsFrame.pas), DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.WriteNamingPreset (DragLint.Plugin.LintOptionsFrame.pas)</para>
  /// <para>Used in units: DragLint.Plugin.LintOptionsFrame</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TNamingPreset = record
    Name  : string;
    Values: array[0..7] of string;
  end;
  /// <summary>Dock tab frame that loads the drag-lint rule catalog and lets
  /// the user enable/disable rules and edit per-rule parameters, then saves
  /// the result back to the active project's drag-lint-lint.json.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DragLint.Plugin.LintOptionsFrame.pas) ?, DragLint.Plugin.LintOptionsFrame.CreateEmbeddedLintOptions (DragLint.Plugin.LintOptionsFrame.pas), DragLint.Plugin.LintOptionsFrame.TOverridesDialog.Create (DragLint.Plugin.LintOptionsFrame.pas) ?</para>
  /// <para>Used in units: DragLint.Plugin.LintOptionsFrame</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TLintOptionsFrame = class(TForm)
  private
    FOnSaved: TProc;
    { top bar }
    FPanelTop  : TPanel   ;
    FLblCounts : TLabel   ;
    FBtnOverrides: TButton ; { B44: opens the rule_overrides list }
    FPending   : TDictionary<string, Boolean>; { B36: rule id -> checked, for every toggle not yet saved; survives a search refill }
    FDirty     : Boolean  ;   { True after a rule toggle until Save (B-OWN2) }
    FBtnReload : TButton  ;
    FBtnSave   : TButton  ;
    FLblProfile: TLabel   ;
    FCboProfile: TComboBox;
    FChkUse    : TCheckBox;     { the shown profile is the one every run of the project uses }
    FShowingUse: Boolean;       { FChkUse is being set by the page, not by the user }
    { scrollable body }
    FScroll    : TScrollBox;
    { internal catalog + config state }
    FCatalogJSON: string;       { last successful raw JSON from "rules --json" }
    FRun        : TCliRunSlot;  { the "rules --json" in flight }
    FHasData   : Boolean;       { True after at least one successful load }
    FProfile   : string;        { active profile name; '' = base config }
    FCfg       : TLintConfig;   { active config (base or profile-merged) }
    FStamp     : TSettingsStamp; { OPTSAVE27: the file FCfg and the shown rules came from; Save asks it }
    FUnread    : TUnreadStrip;   { LOCK28: visible while the settings file could not be read }
    { auto-fix checkboxes (rule-id -> box), one per FIXABLE rule. References
      only; the boxes are owned by Self / their parent GroupBox and freed by
      ClearBody. Persists past RenderCatalog so Save can read the toggles;
      rebuilt (cleared) at the start of each RenderCatalog. }
    FAutoFixCBs: TDictionary<string, TCheckBox>;
    { search filter (own row below the top panel) }
    FSearch       : string;      { current trimmed search text; '' = show all }
    FPanelSearch  : TPanel;      { second top row hosting the search field }
    FLblSearchIcon: TLabel;      { magnifier glyph (Segoe MDL2 Assets) }
    FLblSearch    : TLabel;      { the word "Search" }
    FEdtSearch    : TEdit;       { search box }
    FBtnSearchClear: TSpeedButton; { (x) clear button, visible only while the box has text }
    FSearchTimer  : TTimer;      { debounce: refill only after SEARCH_DEBOUNCE_MS of quiet }
    FRenderCount  : Integer;     { refills done -- test seam for the debounce check }
    FCursorInRender: TCursor;    { Screen.Cursor seen inside the last refill -- test seam }
    { naming-convention preset combo (top of the "naming" category group).
      FNamingEditors maps naming param name -> its editor control (TEdit for
      every bundle-relevant param; all are string params) so ApplyPreset can
      bulk-set them and DetectAndSetPreset can read them back. Rebuilt (cleared)
      at the start of each RenderCatalog, same lifetime as FAutoFixCBs. }
    FLblPreset    : TLabel;
    FCboPreset    : TComboBox;
    FBtnSavePreset  : TButton;   { "Save as..." -- writes the current 8 values
                                    as a new/updated named preset (Task 7) }
    FBtnDeletePreset: TButton;   { "Delete" -- removes the selected SAVED
                                    preset; disabled for built-ins/Custom }
    FNamingEditors: TDictionary<string, TEdit>;
    FApplyingPreset: Boolean;    { guard: True while ApplyPreset is bulk-setting
                                    editors, so their OnChange handlers do not
                                    fight back with DetectAndSetPreset (avoids
                                    the apply/detect feedback loop) }
    FSavedPresets : TArray<TNamingPreset>; { cache of user-saved presets, backing
                                    the combo's saved-preset range [2..CustomIndex-1];
                                    refreshed by RebuildPresetCombo }
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.Create (DragLint.Plugin.LintOptionsFrame.pas)</para>
    /// <para>Calls: DragLint.Plugin.PlugUiCore.OverridesButtonCaption, WideChar</para>
    /// <para>Reads: FPanelTop, FBtnSave, FBtnReload, FCboProfile, FLblProfile, FLblCounts, FPanelSearch, FLblSearchIcon (+6 more)   Writes: FPanelTop, FBtnSave, FBtnReload, FCboProfile, FLblProfile, FLblCounts, FPanelSearch, FLblSearchIcon (+6 more)</para>
    /// <seealso cref="DragLint.Plugin.PlugUiCore.OverridesButtonCaption"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.ApplyPreset"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BtnReloadClick"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BtnSaveClick"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.CatHeaderClick"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure BuildControls;
    /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BuildControls (DragLint.Plugin.LintOptionsFrame.pas)</para>
    /// <para>Calls: DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.ReloadCatalogAndConfig, MessageDlg</para>
    /// <para>Reads: FDirty   Writes: FDirty</para>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.ReloadCatalogAndConfig"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.ApplyPreset"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BtnSaveClick"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BuildControls"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.CatHeaderClick"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure BtnReloadClick  (Sender: TObject);
    /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BuildControls (DragLint.Plugin.LintOptionsFrame.pas)</para>
    /// <para>Calls: DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.Save</para>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.Save"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.ApplyPreset"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BtnReloadClick"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BuildControls"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.CatHeaderClick"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure BtnSaveClick    (Sender: TObject);
    { B-OWN2: any editable control (auto-fix box, param editor, preset) marks the page unsaved. }
    /// <summary><!-- drag-lint:auto sum -->B-OWN2: any editable control (auto-fix box,
    /// param editor, preset) marks the page unsaved.</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.ControlChanged (DragLint.Plugin.LintOptionsFrame.pas), DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.NamingFieldChanged (DragLint.Plugin.LintOptionsFrame.pas), DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.PresetSelected (DragLint.Plugin.LintOptionsFrame.pas)</para>
    /// <para>Calls: DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.UpdateCountsLabel</para>
    /// <para>Reads: FHasData   Writes: FDirty</para>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.UpdateCountsLabel"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.ApplyPreset"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BtnReloadClick"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BtnSaveClick"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BuildControls"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure MarkDirty;
    /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.RenderCatalogCore (DragLint.Plugin.LintOptionsFrame.pas)</para>
    /// <para>Calls: DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.MarkDirty</para>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.MarkDirty"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.ApplyPreset"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BtnReloadClick"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BtnSaveClick"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BuildControls"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure ControlChanged(Sender: TObject);
    /// <summary><!-- drag-lint:auto sum -->---- category header OnClick: toggle all rule
    /// boxes in the group ----</summary>
    /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.RenderCatalogCore (DragLint.Plugin.LintOptionsFrame.pas), DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.RuleChecked (DragLint.Plugin.LintOptionsFrame.pas)</para>
    /// <para>Calls: TCatTag, TCheckBox, TObject</para>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.ApplyPreset"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BtnReloadClick"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BtnSaveClick"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BuildControls"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.CfgPath"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure CatHeaderClick  (Sender: TObject);
    /// <summary><!-- drag-lint:auto sum -->---- rule checkbox OnClick: propagate to
    /// parent cat header ----</summary>
    /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.RenderCatalogCore (DragLint.Plugin.LintOptionsFrame.pas)</para>
    /// <para>Calls: DragLint.Plugin.LintOptionsFrame.RecomputeCatTriState, DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.UpdateCountsLabel, TCheckBox, TObject, TRuleTag</para>
    /// <para>Reads: FHasData, FPending   Writes: FDirty</para>
    /// <para>UI thread only -- touches Prnt</para>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.RecomputeCatTriState"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.UpdateCountsLabel"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.ApplyPreset"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BtnReloadClick"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BtnSaveClick"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure RuleChecked     (Sender: TObject);
    /// <summary><!-- drag-lint:auto sum -->============================================================
    /// ProfileSelected: fires when the user picks or edits the combo. Updates FProfile
    /// and reloads catalog + config.
    /// ============================================================</summary>
    /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BuildControls (DragLint.Plugin.LintOptionsFrame.pas)</para>
    /// <para>Calls: DRagLint.Lint.Config.TLintConfig.Load, DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.CfgPath, DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.ReloadCatalogAndConfig, DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.RenderCatalog, DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.UpdateOverridesButton, SameText, Trim</para>
    /// <para>Reads: FCboProfile, FHasData, FCatalogJSON, FProfile, FPending   Writes: FProfile, FCfg</para>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.Load"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.CfgPath"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.ReloadCatalogAndConfig"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.RenderCatalog"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.UpdateOverridesButton"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure ProfileSelected (Sender: TObject);
    /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BuildControls (DragLint.Plugin.LintOptionsFrame.pas)</para>
    /// <para>Reads: FBtnSearchClear, FEdtSearch, FSearchTimer</para>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.ApplyPreset"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BtnReloadClick"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BtnSaveClick"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BuildControls"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.CatHeaderClick"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure SearchChanged   (Sender: TObject);
    /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BuildControls (DragLint.Plugin.LintOptionsFrame.pas)</para>
    /// <para>Calls: DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.ShowOverridesDialog</para>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.ShowOverridesDialog"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.ApplyPreset"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BtnReloadClick"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BtnSaveClick"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BuildControls"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure OverridesClick  (Sender: TObject);
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.ProfileSelected (DragLint.Plugin.LintOptionsFrame.pas), DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.Save (DragLint.Plugin.LintOptionsFrame.pas), DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.ShowCatalog (DragLint.Plugin.LintOptionsFrame.pas), DragLint.Plugin.LintOptionsFrame.TOverridesDialog.RevertClick (DragLint.Plugin.LintOptionsFrame.pas)</para>
    /// <para>Calls: DragLint.Plugin.PlugUiCore.OverridesButtonCaption</para>
    /// <para>Reads: FBtnOverrides, FCfg</para>
    /// <seealso cref="DragLint.Plugin.PlugUiCore.OverridesButtonCaption"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.ApplyPreset"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BtnReloadClick"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BtnSaveClick"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BuildControls"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure UpdateOverridesButton;
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.OverridesClick (DragLint.Plugin.LintOptionsFrame.pas)</para>
    /// <para>Calls: DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.CfgPath, DragLint.Plugin.LintOptionsFrame.TOverridesDialog.Create, ShowMessage</para>
    /// <para>UI thread only -- touches Dlg</para>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.CfgPath"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TOverridesDialog.Create"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.ApplyPreset"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BtnReloadClick"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BtnSaveClick"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure ShowOverridesDialog;
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.RenderCatalogCore (DragLint.Plugin.LintOptionsFrame.pas), DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.ShowCatalog (DragLint.Plugin.LintOptionsFrame.pas)</para>
    /// <para>Reads: FScroll</para>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.ApplyPreset"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BtnReloadClick"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BtnSaveClick"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BuildControls"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.CatHeaderClick"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure ClearBody;
    /// <summary><!-- drag-lint:auto sum -->---- RenderCatalog: clear body, parse, build
    /// GroupBoxes + controls ----</summary>
    /// <param name="AJSON"><!-- drag-lint:auto type -->const string</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.ProfileSelected (DragLint.Plugin.LintOptionsFrame.pas), DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.SearchTimerTick (DragLint.Plugin.LintOptionsFrame.pas), DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.ShowCatalog (DragLint.Plugin.LintOptionsFrame.pas), DragLint.Plugin.LintOptionsFrame.TOverridesDialog.RevertClick (DragLint.Plugin.LintOptionsFrame.pas)</para>
    /// <para>Calls: DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.RenderCatalogCore</para>
    /// <para>Reads: FScroll   Writes: FRenderCount, FCursorInRender</para>
    /// <para>UI thread only -- touches Screen</para>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.RenderCatalogCore"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.ApplyPreset"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BtnReloadClick"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BtnSaveClick"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BuildControls"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure RenderCatalog(const AJSON: string);
    /// <summary>The unwrapped refill; RenderCatalog adds the wait cursor and the redraw/align lock.</summary>
    /// <param name="AJSON"><!-- drag-lint:auto type -->const string</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.RenderCatalog (DragLint.Plugin.LintOptionsFrame.pas)</para>
    /// <para>Calls: DRagLint.Lint.Config.TLintConfig.IsAutoFixOff, DRagLint.Lint.Config.TLintConfig.ShouldKeep, DRagLint.Lint.Config.TLintConfig.ThresholdFor, DragLint.Plugin.LintOptionsFrame.IsNamingIntParam, DragLint.Plugin.LintOptionsFrame.LoadParamInitText, DragLint.Plugin.LintOptionsFrame.ParseCatalog, DragLint.Plugin.LintOptionsFrame.RecomputeCatTriState, DragLint.Plugin.LintOptionsFrame.RuleMatchesSearch, DragLint.Plugin.LintOptionsFrame.TCatTag.CreateForCat, DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.ClearBody (+9 more)</para>
    /// <para>Complexity: 16 (cyclomatic, outer body), 363 lines (full implementation)</para>
    /// <para>Reads: FAutoFixCBs, FNamingEditors, FScroll, FLblCounts, FSearch, FLblPreset, FCboPreset, FBtnSavePreset (+3 more)   Writes: FCatalogJSON, FAutoFixCBs, FNamingEditors, FLblPreset, FCboPreset, FBtnSavePreset, FBtnDeletePreset, FHasData (+1 more)</para>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.IsAutoFixOff"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.ShouldKeep"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.ThresholdFor"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.IsNamingIntParam"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.LoadParamInitText"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure RenderCatalogCore(const AJSON: string);
    /// <summary>Debounce timer: applies the search text once typing has paused.</summary>
    /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BuildControls (DragLint.Plugin.LintOptionsFrame.pas)</para>
    /// <para>Calls: DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.RenderCatalog, DragLint.Plugin.PlugUiCore.SearchRefillNeeded, Trim</para>
    /// <para>Reads: FSearchTimer, FSearch, FEdtSearch, FHasData, FCatalogJSON   Writes: FSearch</para>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.RenderCatalog"/>
    /// <seealso cref="DragLint.Plugin.PlugUiCore.SearchRefillNeeded"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.ApplyPreset"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BtnReloadClick"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BtnSaveClick"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure SearchTimerTick(Sender: TObject);
    /// <summary>(x) button: empties the search box (the refill is debounced like typing).</summary>
    /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BuildControls (DragLint.Plugin.LintOptionsFrame.pas)</para>
    /// <para>Reads: FEdtSearch</para>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.ApplyPreset"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BtnReloadClick"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BtnSaveClick"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BuildControls"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.CatHeaderClick"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure SearchClearClick(Sender: TObject);
    /// <param name="AExitCode"><!-- drag-lint:auto type -->Integer</param>
    /// <param name="AOutput"><!-- drag-lint:auto type -->const string</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.ReloadCatalogAndConfig (DragLint.Plugin.LintOptionsFrame.pas)</para>
    /// <para>Calls: DRagLint.Lint.Config.TLintConfig.Load, DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.CfgPath, DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.ClearBody, DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.ReloadProfileList, DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.RenderCatalog, DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.UpdateOverridesButton, Format</para>
    /// <para>Reads: FScroll, FLblCounts, FProfile, FPending   Writes: FCfg</para>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.Load"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.CfgPath"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.ClearBody"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.ReloadProfileList"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.RenderCatalog"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure ShowCatalog(AExitCode: Integer; const AOutput: string);
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.MarkDirty (DragLint.Plugin.LintOptionsFrame.pas), DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.RenderCatalogCore (DragLint.Plugin.LintOptionsFrame.pas), DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.RuleChecked (DragLint.Plugin.LintOptionsFrame.pas), DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.Save (DragLint.Plugin.LintOptionsFrame.pas)</para>
    /// <para>Calls: DragLint.Plugin.LintOptionsFrame.ParseCatalog, Format, TCheckBox, TGroupBox, TObject</para>
    /// <para>Complexity: 14 (cyclomatic, outer body), 58 lines (full implementation)</para>
    /// <para>Reads: FHasData, FCatalogJSON, FLblCounts, FBtnSave, FScroll, FDirty</para>
    /// <para>UI thread only -- touches C</para>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.ParseCatalog"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.ApplyPreset"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BtnReloadClick"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BtnSaveClick"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BuildControls"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure UpdateCountsLabel;
    { naming preset helpers }
    /// <summary><!-- drag-lint:auto sum -->naming preset helpers</summary>
    /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.RenderCatalogCore (DragLint.Plugin.LintOptionsFrame.pas)</para>
    /// <para>Calls: DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.ApplyPreset, DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.CustomIndex, DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.MarkDirty, DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.UpdatePresetButtons</para>
    /// <para>Reads: FCboPreset</para>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.ApplyPreset"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.CustomIndex"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.MarkDirty"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.UpdatePresetButtons"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BtnReloadClick"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure PresetSelected    (Sender: TObject);
    /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.RenderCatalogCore (DragLint.Plugin.LintOptionsFrame.pas)</para>
    /// <para>Calls: DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.DetectAndSetPreset, DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.MarkDirty, DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.UpdatePresetButtons</para>
    /// <para>Reads: FApplyingPreset</para>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.DetectAndSetPreset"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.MarkDirty"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.UpdatePresetButtons"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.ApplyPreset"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BtnReloadClick"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure NamingFieldChanged(Sender: TObject);
    /// <param name="AKind"><!-- drag-lint:auto type -->Integer</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.PresetSelected (DragLint.Plugin.LintOptionsFrame.pas)</para>
    /// <para>Calls: DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.CustomIndex</para>
    /// <para>Complexity: 10 (cyclomatic, outer body), 31 lines (full implementation)</para>
    /// <para>Reads: FNamingEditors, FSavedPresets   Writes: FApplyingPreset</para>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.CustomIndex"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BtnReloadClick"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BtnSaveClick"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BuildControls"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.CatHeaderClick"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure ApplyPreset       (AKind: Integer);
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.NamingFieldChanged (DragLint.Plugin.LintOptionsFrame.pas), DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.RenderCatalogCore (DragLint.Plugin.LintOptionsFrame.pas)</para>
    /// <para>Calls: DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.CustomIndex</para>
    /// <para>Complexity: 15 (cyclomatic, outer body), 64 lines (full implementation)</para>
    /// <para>Reads: FCboPreset, FNamingEditors, FSavedPresets</para>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.CustomIndex"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.ApplyPreset"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BtnReloadClick"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BtnSaveClick"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BuildControls"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure DetectAndSetPreset;
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.DeletePresetClick (DragLint.Plugin.LintOptionsFrame.pas), DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.RenderCatalogCore (DragLint.Plugin.LintOptionsFrame.pas), DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.SavePresetClick (DragLint.Plugin.LintOptionsFrame.pas)</para>
    /// <para>Calls: DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.ReadNamingPresets</para>
    /// <para>Reads: FCboPreset, FSavedPresets   Writes: FSavedPresets</para>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.ReadNamingPresets"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.ApplyPreset"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BtnReloadClick"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BtnSaveClick"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BuildControls"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure RebuildPresetCombo;
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.DeletePresetClick (DragLint.Plugin.LintOptionsFrame.pas), DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.NamingFieldChanged (DragLint.Plugin.LintOptionsFrame.pas), DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.PresetSelected (DragLint.Plugin.LintOptionsFrame.pas), DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.RenderCatalogCore (DragLint.Plugin.LintOptionsFrame.pas), DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.SavePresetClick (DragLint.Plugin.LintOptionsFrame.pas)</para>
    /// <para>Calls: DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.IsSavedPresetSelected</para>
    /// <para>Reads: FBtnDeletePreset, FCboPreset</para>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.IsSavedPresetSelected"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.ApplyPreset"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BtnReloadClick"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BtnSaveClick"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BuildControls"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure UpdatePresetButtons;
    /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.RenderCatalogCore (DragLint.Plugin.LintOptionsFrame.pas)</para>
    /// <para>Calls: DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.RebuildPresetCombo, DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.UpdatePresetButtons, DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.WriteNamingPreset, InputQuery, SameText, ShowMessage, Trim</para>
    /// <para>Complexity: 10 (cyclomatic, outer body), 35 lines (full implementation)</para>
    /// <para>Reads: FCboPreset, FNamingEditors</para>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.RebuildPresetCombo"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.UpdatePresetButtons"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.WriteNamingPreset"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.ApplyPreset"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BtnReloadClick"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure SavePresetClick  (Sender: TObject);
    /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.RenderCatalogCore (DragLint.Plugin.LintOptionsFrame.pas)</para>
    /// <para>Calls: DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.CustomIndex, DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.DeleteNamingPreset, DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.IsSavedPresetSelected, DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.RebuildPresetCombo, DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.UpdatePresetButtons, Format, MessageDlg</para>
    /// <para>Reads: FCboPreset</para>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.CustomIndex"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.DeleteNamingPreset"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.IsSavedPresetSelected"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.RebuildPresetCombo"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.UpdatePresetButtons"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure DeletePresetClick(Sender: TObject);
    /// <returns><!-- drag-lint:auto -->Integer -- Observed: -1; FCboPreset.Items.Count -
    /// 1.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.ApplyPreset (DragLint.Plugin.LintOptionsFrame.pas), DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.DeletePresetClick (DragLint.Plugin.LintOptionsFrame.pas), DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.DetectAndSetPreset (DragLint.Plugin.LintOptionsFrame.pas), DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.IsSavedPresetSelected (DragLint.Plugin.LintOptionsFrame.pas), DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.PresetSelected (DragLint.Plugin.LintOptionsFrame.pas)</para>
    /// <para>Reads: FCboPreset</para>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.ApplyPreset"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BtnReloadClick"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BtnSaveClick"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BuildControls"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.CatHeaderClick"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function  CustomIndex: Integer;
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: (FCboPreset.ItemIndex &gt;
    /// PRESET_HOUSE) and (FCboPreset.ItemIndex &lt;&gt; CustomIndex).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.DeletePresetClick (DragLint.Plugin.LintOptionsFrame.pas), DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.UpdatePresetButtons (DragLint.Plugin.LintOptionsFrame.pas)</para>
    /// <para>Calls: DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.CustomIndex</para>
    /// <para>Reads: FCboPreset</para>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.CustomIndex"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.ApplyPreset"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BtnReloadClick"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BtnSaveClick"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BuildControls"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function  IsSavedPresetSelected: Boolean;
    { helpers }
    /// <summary><!-- drag-lint:auto sum -->helpers</summary>
    /// <returns><!-- drag-lint:auto -->string -- Observed: '';
    /// IncludeTrailingPathDelimiter(ProjDir) + 'drag-lint-lint.json'.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.DeleteNamingPreset (DragLint.Plugin.LintOptionsFrame.pas), DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.ProfileSelected (DragLint.Plugin.LintOptionsFrame.pas), DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.ReadNamingPresets (DragLint.Plugin.LintOptionsFrame.pas), DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.ReloadCatalogAndConfig (DragLint.Plugin.LintOptionsFrame.pas), DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.ReloadProfileList (DragLint.Plugin.LintOptionsFrame.pas) (+5 more)</para>
    /// <para>Calls: DragLint.Plugin.LintOptionsFrame.GetActiveProjDir, IncludeTrailingPathDelimiter</para>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.GetActiveProjDir"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.ApplyPreset"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BtnReloadClick"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BtnSaveClick"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BuildControls"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function  CfgPath: string;
    /// <summary><!-- drag-lint:auto sum -->============================================================
    /// ReloadProfileList: fills FCboProfile with '(base)' plus any named profiles found
    /// in the on-disk config file.
    /// ============================================================</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.Save (DragLint.Plugin.LintOptionsFrame.pas), DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.ShowCatalog (DragLint.Plugin.LintOptionsFrame.pas)</para>
    /// <para>Calls: DRagLint.Lint.ConfigWriter.TLintConfigWriter.ListProfileNames, DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.CfgPath</para>
    /// <para>Reads: FCboProfile, FProfile</para>
    /// <seealso cref="DRagLint.Lint.ConfigWriter.TLintConfigWriter.ListProfileNames"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.CfgPath"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.ApplyPreset"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BtnReloadClick"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BtnSaveClick"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure ReloadProfileList;
    { LOCK28: reads the settings of the active project into the page. '' = done; otherwise why it could not be read, and FCfg,
      FStamp and the page are as they were. }
    function ReadConfig(const pProfile: string): string;
    { LOCK28: the file could not be read (pWhy) or can be read again (''): strip on or off, fields off or on. }
    procedure ShowReadState(const pWhy: string);
    procedure TryAgainClick(Sender: TObject);
    { LOCK28: may the rules on show go into this profile? Asks before another existing one is replaced. }
    function MayReplace(const pTarget: string): Boolean;
    { Puts a profile name into the box without picking it. }
    procedure ShowProfileName(const pProfile: string);
    { LEGACY300: the profiles that ship with the engine, less those the project file defines itself. }
    function BuiltInProfiles: TArray<string>;
    { LEGACY300: FChkUse as the file says it; UseClick writes the choice at once ("profile" of drag-lint-lint.json). }
    procedure ShowUse;
    procedure UseClick(Sender: TObject);
    { OPTSAVE27: may the settings file be written? Tells the user when not. }
    function MaySave: Boolean;
  protected
    /// <summary>Shows one message to the user.</summary>
    /// <param name="pText">The message.</param>
    /// <remarks>Virtual so that a test without a window can keep the text. UI thread only.</remarks>
    procedure TellUser(const pText: string); virtual;
    /// <summary>Asks the user one yes / no question; No is the default button.</summary>
    /// <param name="pText">The question.</param>
    /// <returns>True for Yes.</returns>
    /// <remarks>Virtual as TellUser.</remarks>
    function AskUser(const pText: string): Boolean; virtual;
  public
    /// <summary>Creates the frame and builds all controls dynamically.
    /// No catalog is loaded yet; call ReloadCatalogAndConfig explicitly.</summary>
    /// <param name="AOwner"><!-- drag-lint:auto type -->TComponent</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DragLint.Plugin.LintOptionsFrame.CreateEmbeddedLintOptions (DragLint.Plugin.LintOptionsFrame.pas)</para>
    /// <para>Calls: CreateNew, DRagLint.Lint.Config.TLintConfig.Load, DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BuildControls</para>
    /// <para>constructor</para>
    /// <para>Writes: FCatalogJSON, FRun, FHasData, FDirty, FProfile, FCfg, FAutoFixCBs, FPending (+2 more)</para>
    /// <para>Directives: override</para>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.Load"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BuildControls"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.ApplyPreset"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BtnReloadClick"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BtnSaveClick"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    constructor Create(AOwner: TComponent); override;
    /// <summary>As Create, for a host and a resolution.</summary>
    /// <param name="AOwner">The owner; may be nil.</param>
    /// <param name="pHost">The control it will be embedded in; nil for a window of its own.</param>
    /// <param name="pPPI">Pixels per inch to lay out for; 0 = the screen's.</param>
    constructor CreatePage(AOwner: TComponent; pHost: TWinControl; pPPI: Integer = 0);
    /// <summary>Frees the auto-fix checkbox reference map (not the boxes,
    /// which are owned by the form / their parent group boxes).</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Calls: DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.Save, MessageDlg, OutputDebugString, PChar</para>
    /// <para>Reads: FDirty, FHasData, FRun, FAutoFixCBs, FNamingEditors, FPending</para>
    /// <para>Catches: Exception (swallowed)</para>
    /// <para>Directives: override</para>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.Save"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.ApplyPreset"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BtnReloadClick"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BtnSaveClick"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BuildControls"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    destructor Destroy; override;
    /// <summary>Loads the active project's drag-lint-lint.json, then runs
    /// "drag-lint rules --json" off the main thread; when the answer arrives,
    /// parses the catalog and re-renders all rule controls with the resulting
    /// enabled/disabled/param state.</summary>
    /// <remarks>
    /// Returns at once (IDE-MAINTHREAD-CLI). A newer call supersedes the
    /// run; freeing the frame abandons it. Save before the answer arrives keeps the
    /// loaded config: no rule is rendered, so none overrides it.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DragLint.Plugin.LintOptionsFrame.CreateEmbeddedLintOptions (DragLint.Plugin.LintOptionsFrame.pas), DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BtnReloadClick (DragLint.Plugin.LintOptionsFrame.pas), DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.ProfileSelected (DragLint.Plugin.LintOptionsFrame.pas)</para>
    /// <para>Calls: DRagLint.Lint.Config.TLintConfig.Load, DragLint.Plugin.CliAsync.TCliRunSlot.Start, DragLint.Plugin.LintOptionsFrame.ResolveExe, DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.CfgPath</para>
    /// <para>Reads: FProfile, FLblCounts, FRun   Writes: FCfg</para>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.Load"/>
    /// <seealso cref="DragLint.Plugin.CliAsync.TCliRunSlot.Start"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.ResolveExe"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.CfgPath"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.ApplyPreset"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure ReloadCatalogAndConfig;
    /// <summary>Walks all rendered rule controls, mutates an in-memory
    /// TLintConfig via TLintConfigWriter setters, and saves the result to
    /// the active project's drag-lint-lint.json.</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DragLint.Plugin.Editor.InsertCompletionAtCursor (DragLint.Plugin.Editor.pas) ?, DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BtnSaveClick (DragLint.Plugin.LintOptionsFrame.pas), DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.Destroy (DragLint.Plugin.LintOptionsFrame.pas)</para>
    /// <para>Calls: DRagLint.Lint.Config.TLintConfig.FindRuleOverride, DRagLint.Lint.Config.TLintConfig.Load, DRagLint.Lint.Config.TLintConfig.SetAutoFixOff, DRagLint.Lint.ConfigWriter.TLintConfigWriter.RevertRuleOverride, DRagLint.Lint.ConfigWriter.TLintConfigWriter.SaveToFile, DRagLint.Lint.ConfigWriter.TLintConfigWriter.SaveToProfile, DRagLint.Lint.ConfigWriter.TLintConfigWriter.SetRuleDisabled, DRagLint.Lint.ConfigWriter.TLintConfigWriter.SetRuleEnabled, DRagLint.Lint.ConfigWriter.TLintConfigWriter.SetThreshold, DragLint.Plugin.LintOptionsFrame.IsNamingIntParam (+16 more)</para>
    /// <para>Complexity: 29 (cyclomatic, outer body), 122 lines (full implementation)</para>
    /// <para>Reads: FHasData, FCfg, FCatalogJSON, FPending, FScroll, FAutoFixCBs, FCboProfile, FProfile   Writes: FProfile, FCfg, FDirty</para>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.FindRuleOverride"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.Load"/>
    /// <seealso cref="DRagLint.Lint.Config.TLintConfig.SetAutoFixOff"/>
    /// <seealso cref="DRagLint.Lint.ConfigWriter.TLintConfigWriter.RevertRuleOverride"/>
    /// <seealso cref="DRagLint.Lint.ConfigWriter.TLintConfigWriter.SaveToFile"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure Save;
    /// <summary>Reads all saved naming presets from the top-level
    /// "naming.presets" array in CfgPath (the active project's
    /// drag-lint-lint.json). Returns an empty array when no project is
    /// open, the file does not exist, or the key is absent/malformed.</summary>
    /// <returns>One TNamingPreset per well-formed entry (a "name" string
    /// plus a "values" object keyed by the 8 NAMING_PRESET_PARAMS names;
    /// entries with an empty/missing name are skipped).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.RebuildPresetCombo (DragLint.Plugin.LintOptionsFrame.pas)</para>
    /// <para>Calls: DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.CfgPath, TJSONArray, TJSONObject</para>
    /// <para>Complexity: 14 (cyclomatic, outer body), 71 lines (full implementation)</para>
    /// <para>Catches: Exception (swallowed)</para>
    /// <para>Touches: file system</para>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.CfgPath"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.ApplyPreset"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BtnReloadClick"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BtnSaveClick"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BuildControls"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function  ReadNamingPresets: TArray<TNamingPreset>;
    /// <summary>Read-modify-writes APreset into CfgPath's top-level
    /// "naming.presets" array, replacing any existing entry with the same
    /// Name (case-insensitive) or appending a new one. Preserves every
    /// other top-level key (rules, profiles, etc.) and every other key
    /// already under "naming". No-op when CfgPath is '' (no project
    /// open).</summary>
    /// <param name="APreset">The preset to save; Name must not be empty.</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.SavePresetClick (DragLint.Plugin.LintOptionsFrame.pas)</para>
    /// <para>Calls: DRagLint.Core.JsonFile.WriteJsonFileAtomic, DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.CfgPath, SameText, TJSONArray, TJSONObject</para>
    /// <para>Complexity: 13 (cyclomatic, outer body), 84 lines (full implementation)</para>
    /// <para>Catches: Exception (swallowed)</para>
    /// <para>Touches: file system</para>
    /// <seealso cref="DRagLint.Core.JsonFile.WriteJsonFileAtomic"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.CfgPath"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.ApplyPreset"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BtnReloadClick"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BtnSaveClick"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure WriteNamingPreset(const APreset: TNamingPreset);
    /// <summary>Read-modify-writes CfgPath's top-level "naming.presets"
    /// array, removing the entry whose Name matches AName
    /// (case-insensitive). Preserves every other top-level and "naming"
    /// key. No-op when CfgPath is '' (no project open) or the preset is
    /// not found.</summary>
    /// <param name="AName">Name of the preset to remove.</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.DeletePresetClick (DragLint.Plugin.LintOptionsFrame.pas)</para>
    /// <para>Calls: DRagLint.Core.JsonFile.WriteJsonFileAtomic, DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.CfgPath, SameText, TJSONArray, TJSONObject</para>
    /// <para>Complexity: 11 (cyclomatic, outer body), 65 lines (full implementation)</para>
    /// <para>Catches: Exception (swallowed)</para>
    /// <para>Touches: file system</para>
    /// <seealso cref="DRagLint.Core.JsonFile.WriteJsonFileAtomic"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.CfgPath"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.ApplyPreset"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BtnReloadClick"/>
    /// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.BtnSaveClick"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure DeleteNamingPreset(const AName: string);
    /// <summary>Called on the UI thread after Save has written the rules; nil = nobody. Not called when the save was refused.</summary>
    property OnSaved: TProc read FOnSaved write FOnSaved;
  end;

/// <summary>Creates a TLintOptionsFrame owned by AOwner and parented into
/// AParent (typically a dock tab sheet).  Mirrors the CreateEmbeddedXxx
/// pattern used by other dock tabs.  Task 3 calls this from DockForm.</summary>
/// <param name="AOwner"><!-- drag-lint:auto type -->TComponent</param>
/// <param name="AParent"><!-- drag-lint:auto type -->TWinControl</param>
/// <param name="AOnSaved">Called after each save of the rules; may be nil.</param>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.DockForm.TDragLintDockFrame.HandleInitTimer (DragLint.Plugin.DockForm.pas)</para>
/// <para>Calls: DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.Create, DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.ReloadCatalogAndConfig</para>
/// <para>UI thread only -- touches Frame, AParent</para>
/// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.Create"/>
/// <seealso cref="DragLint.Plugin.LintOptionsFrame.TLintOptionsFrame.ReloadCatalogAndConfig"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure CreateEmbeddedLintOptions(AOwner: TComponent; AParent: TWinControl; const AOnSaved: TProc);

implementation

uses
  DRagLint.Core.Encoding
  , System.StrUtils
  , System.JSON
  , System.Math
  , System.IOUtils
  , Winapi.Windows
  , Vcl.ComCtrls
  , Vcl.Samples.Spin
  , Vcl.Dialogs
  , Vcl.Graphics
  , DragLint.Plugin.HostContext { R18: GetActiveProjDir }

  , DragLint.Plugin.Settings
  , DragLint.Plugin.UnsavedPolicy
  , DRagLint.Lint.ConfigWriter
  , DragLint.Plugin.ExeResolver
  , DragLint.Plugin.PlugUiCore  { SEARCH_DEBOUNCE_MS, SearchRefillNeeded }
  
  , DRagLint.Core.JsonFile    { WriteJsonFileAtomic -- pretty, no BOM, atomic }
  , DragLint.Plugin.ThemeHook
  , DragLint.Plugin.WindowFit // dl:unit DragLint.Plugin.WindowFit accepted -- the measures of every window built in code
  , DragLint.Plugin.Dialogs
  ;

{ ============================================================
  Internal data types for catalog rows
  ============================================================ }

type
  TParamKind = (pkInt, pkString, pkStringList, pkBool);

  TRuleParam = record
    Name        : string    ;
    Kind        : TParamKind;
    DefaultValue: string    ;
  end;

  TCatalogRule = record
    Id             : string;
    Category       : string;
    Title          : string;
    DefaultSeverity: string;
    DefaultEnabled : Boolean;
    Fixable        : Boolean;  { True iff this rule has a registered auto-fix }
    Source         : string;
    Params         : TArray<TRuleParam>;
  end;

  TCatalogRules = TArray<TCatalogRule>;

{ ============================================================
  Naming-convention preset bundles (Task 7).

  Each preset is a fixed set of values for the 8 naming.* scalar-string
  params that carry prefixes/casing: param_prefix, field_prefix,
  class_prefix, exception_prefix, interface_prefix, pointer_prefix,
  method_case, local_case. Selecting a preset bulk-sets those 8 editor
  controls; the existing Save walk then persists them exactly as if the
  user had typed them by hand. "Custom" is never applied -- it is the
  sentinel shown when the live values match neither a built-in nor a
  saved preset.

  Verified against TNamingConfig.Default (DRagLint.Lint.Config.pas:109):
  ClassPrefix='T', ExceptionPrefix='E', InterfacePrefix='I',
  PointerPrefix='P', FieldPrefix='F', MethodCase='PascalCase',
  LocalCase='PascalCase'. Default.ParamPrefix is '' (prefix check off);
  both presets below set it explicitly (Embarcadero 'A', House 'p') per
  the brief, so neither preset equals Default verbatim -- that is
  intentional, not a bug: picking a preset always turns ON param-prefix.

  Combo layout (Task 7): 0=Embarcadero, 1=House, [2..CustomIndex-1]=user-
  saved presets (FSavedPresets, name-ordered as returned by
  ReadNamingPresets), CustomIndex (= FCboPreset.Items.Count - 1, always the
  LAST item) = Custom. The combo is rebuilt (RebuildPresetCombo) every time
  RenderCatalog runs, so Custom's numeric index moves as saved presets are
  added/removed -- callers must use CustomIndex, never a literal.
  ============================================================ }

const
  { the Windows icon font the search box draws its magnifier and clear glyphs with (not text) }
  ICON_GLYPH_FONT = 'Segoe MDL2 Assets';
  { pixels at 96 dpi: a threshold (at least, and beside its digits), the text shown instead of the rules }
  SPIN_W      = 80;
  SPIN_EXTRA  = 40;
  ERROR_GAP   = 8;
  ERROR_MIN_W = 300;
  PRESET_EMBARCADERO = 0;
  PRESET_HOUSE        = 1;

  { Reserved built-in preset combo labels; also the collision-check names in
    SavePresetClick. Single source of truth so the label text never drifts
    between where the combo is populated and where new names are validated. }
  PRESET_LABEL_EMBARCADERO = 'Embarcadero (A...)';
  PRESET_LABEL_HOUSE       = 'House (p...)';
  PRESET_LABEL_CUSTOM      = 'Custom';

  BASE_NAME    = '(base)';
  { What Save writes and the page shows, see TSettingsStamp.Take: the members of TLintConfigWriter plus the two lists. }
  PAGE_KEYS: TArray<string> = ['profile', 'disabled', 'enabled', 'autofix_off', 'severity', 'thresholds', 'naming', 'ifdef_allow',
    'platform_divergent_allow', 'params', 'profiles', 'rule_overrides'];
  PRESS_RELOAD = 'Your changes stay on this page. Reload shows the present state of the file; it drops them.';

  { Parallel to the 8-field bundle: param_prefix, field_prefix,
    class_prefix, exception_prefix, interface_prefix, pointer_prefix,
    method_case, local_case. Index by PRESET_EMBARCADERO / PRESET_HOUSE. }
  NAMING_PRESET_BUNDLES: array[0..1] of array[0..7] of string = (
    ( 'A', 'F', 'T', 'E', 'I', 'P', 'PascalCase', 'PascalCase' ), { Embarcadero (A...) }
    ( 'p', 'F', 'T', 'E', 'I', 'P', 'PascalCase', 'PascalCase' )  { House (p...) }
  );

  { Param names in the same order as the bundle columns above; also the
    keys used in FNamingEditors. }
  NAMING_PRESET_PARAMS: array[0..7] of string = (
    'param_prefix', 'field_prefix', 'class_prefix', 'exception_prefix',
    'interface_prefix', 'pointer_prefix', 'method_case', 'local_case'
  );

{ ============================================================
  TParamEditor: holds ONE param control (SpinEdit or TEdit)
  together with its param name and kind so Save can route it.
  ============================================================ }

type
  TParamEditor = record
    ParamName: string    ;
    Kind     : TParamKind;
    Ctrl     : TControl  ;  { TSpinEdit for pkInt, TEdit for pkString/pkStringList/pkBool }
  end;

{ ============================================================
  Tag object: each rule checkbox carries one of these as Tag
  so the Save walk can recover (Rule, ALL param editors).
  We use a TComponent-descendant so VCL owns it.
  ============================================================ }

type
  TRuleTag = class(TComponent)
  public
    Rule    : TCatalogRule;
    Editors : TArray<TParamEditor>;  { one entry per rule param, in catalog order }
    constructor CreateForRule(AOwner: TComponent; const ARule: TCatalogRule);
    destructor  Destroy; override;
  end;

const
  RULES_CATALOG_STALL_MS = 15000;

constructor TRuleTag.CreateForRule(AOwner: TComponent; const ARule: TCatalogRule);
begin
  inherited Create(AOwner);
  Rule   := ARule;
  Editors:= nil;
end;

destructor TRuleTag.Destroy;
begin
  Editors:= nil;
  inherited;
end;

{ ============================================================
  Tag for category-header checkbox
  ============================================================ }

type
  TCatTag = class(TComponent)
  public
    RuleBoxes: TList<TCheckBox>;
    constructor CreateForCat(AOwner: TComponent);
    destructor  Destroy; override;
  end;

constructor TCatTag.CreateForCat(AOwner: TComponent);
begin
  inherited Create(AOwner);
  RuleBoxes:= TList<TCheckBox>.Create;
end;

destructor TCatTag.Destroy;
begin
  RuleBoxes.Free;
  inherited;
end;

{ ============================================================
  Helper: exe resolution (mirrors DockForm pattern)
  ============================================================ }

function ResolveExe: string;
begin
  Result:= EngineExeOrEmpty;
end;

{ The built-in profiles of that engine; '' without an engine. }
function HouseProfilesFile: string;
begin
  Result:= if ResolveExe = '' then '' else TPath.Combine(ExtractFilePath(ResolveExe) + 'rules', HOUSE_PROFILES_FILE);
end;

{ ============================================================
  Helper: active project directory (from the host: IDE or DL Console)
  ============================================================ }

function GetActiveProjDir: string;
begin
  Result:= DLHostContext.ActiveProjectDir;
end;

{ ============================================================
  Helper: parse TParamKind from JSON "type" string
  ============================================================ }

function ParseParamKind(const AType: string): TParamKind;
begin
  if SameText(AType, 'int') then
    Result:= pkInt
  else if SameText(AType, 'bool') then
    Result:= pkBool
  else if SameText(AType, 'stringlist') then
    Result:= pkStringList
  else
    Result:= pkString;
end;

{ ============================================================
  Helper: parse catalog JSON into TCatalogRules
  ============================================================ }

function ParseCatalog(const AJSON: string): TCatalogRules;
var
  Root    : TJSONValue;
  RulesArr: TJSONArray;
  RuleVal : TJSONValue;
  RuleObj : TJSONObject;
  ParamsArr: TJSONArray;
  ParamVal : TJSONValue;
  ParamObj : TJSONObject;
  Rule    : TCatalogRule;
  Param   : TRuleParam  ;
  EnabledV: TJSONValue  ;
  FixableV: TJSONValue  ;
  i       : Integer     ;
begin
  Result:= nil;
  Root:= TJSONObject.ParseJSONValue(AJSON);
  if Root = nil then Exit;
  try
    if not (Root is TJSONObject) then Exit;
    { The cast is LOAD-BEARING, not redundant, and an autofix removed it in
      41134be leaving the package unbuildable. Root is statically TJSONValue,
      whose GetValue is GENERIC (GetValue<T>) and cannot be called without a type
      argument; the non-generic GetValue(const Name: string): TJSONValue belongs
      to TJSONObject. The `is TJSONObject` guard above narrows the VALUE, not the
      static type, so the compiler still needs to be told. }
    RulesArr:= TJSONObject(Root).GetValue('rules') as TJSONArray;
    if RulesArr = nil then Exit;
    SetLength(Result, RulesArr.Count);
    i:= 0;
    for RuleVal in RulesArr do
    begin
      if not (RuleVal is TJSONObject) then Continue;
      RuleObj:= RuleVal as TJSONObject;
      Rule.Id             := RuleObj.GetValue('id')              .Value;
      Rule.Category       := RuleObj.GetValue('category')        .Value;
      Rule.Title          := RuleObj.GetValue('title')           .Value;
      Rule.DefaultSeverity:= '';
      Rule.Source         := '';
      Rule.Fixable        := False;
      Rule.Params         := nil;
      if RuleObj.GetValue('default_severity') <> nil then
        Rule.DefaultSeverity:= RuleObj.GetValue('default_severity').Value;
      if RuleObj.GetValue('source') <> nil then
        Rule.Source:= RuleObj.GetValue('source').Value;
      { default_enabled: JSON bool }
      EnabledV:= RuleObj.GetValue('default_enabled');
      if (EnabledV <> nil) and (EnabledV is TJSONBool) then
        Rule.DefaultEnabled:= TJSONBool(EnabledV).AsBoolean
      else if EnabledV <> nil then
        Rule.DefaultEnabled:= SameText(EnabledV.Value, 'true')
      else
        Rule.DefaultEnabled:= True;
      { fixable: JSON bool (absent -> False) }
      FixableV:= RuleObj.GetValue('fixable');
      if (FixableV <> nil) and (FixableV is TJSONBool) then
        Rule.Fixable:= TJSONBool(FixableV).AsBoolean
      else if FixableV <> nil then
        Rule.Fixable:= SameText(FixableV.Value, 'true')
      else
        Rule.Fixable:= False;
      { params array }
      if RuleObj.GetValue('params') is TJSONArray then
      begin
        ParamsArr:= RuleObj.GetValue('params') as TJSONArray;
        for ParamVal in ParamsArr do
        begin
          if not (ParamVal is TJSONObject) then Continue;
          ParamObj:= ParamVal as TJSONObject;
          Param.Name:= '';
          Param.DefaultValue:= '';
          Param.Kind:= pkString;
          if ParamObj.GetValue('name')    <> nil then Param.Name        := ParamObj.GetValue('name').Value;
          if ParamObj.GetValue('default') <> nil then Param.DefaultValue:= ParamObj.GetValue('default').Value;
          if ParamObj.GetValue('type')    <> nil then Param.Kind        := ParseParamKind(ParamObj.GetValue('type').Value);
          Rule.Params:= Rule.Params + [Param];
        end;
      end;
      Result[i]:= Rule;
      Inc(i);
    end;
    SetLength(Result, i);
  finally
    Root.Free;
  end;
end;

{ ============================================================
  Helper: join a string array into a comma-separated string
  ============================================================ }

function JoinStrArr(const AArr: TArray<string>): string;
var
  i: Integer;
begin
  Result:= '';
  for i:= 0 to High(AArr) do
  begin
    if i > 0 then Result:= Result + ', ';
    Result:= Result + AArr[i];
  end;
end;

{ ============================================================
  Helper: split a comma-separated string into a trimmed array,
  dropping empty parts
  ============================================================ }

function SplitCommaTrimmed(const AText: string): TArray<string>;
var
  Parts: TArray<string>;
  S    : string;
begin
  Result:= nil;
  Parts:= AText.Split([',']);
  for S in Parts do
    if Trim(S) <> '' then
      Result:= Result + [Trim(S)];
end;

{ ============================================================
  Helper: is this param name a naming-block int param?
  Only min_identifier_len maps to Naming.MinIdentifierLen.
  ============================================================ }

function IsNamingIntParam(const AName: string): Boolean;
begin
  Result:= SameText(AName, 'min_identifier_len');
end;

{ ============================================================
  Helper: is this param name a naming-block bool param?
  ============================================================ }

function IsNamingBoolParam(const AName: string): Boolean;
begin
  Result:= SameText(AName, 'short_identifier_check');
end;

{ ============================================================
  Helper: is this param name a naming-block array param?
  ============================================================ }

function IsNamingArrayParam(const AName: string): Boolean;
begin
  Result:= SameText(AName, 'const_case') or SameText(AName, 'hungarian_prefixes');
end;

{ ============================================================
  Helper: is this param name a naming-block scalar string?
  ============================================================ }

function IsNamingStringParam(const AName: string): Boolean;
begin
  Result:= SameText(AName, 'class_prefix') or
           SameText(AName, 'exception_prefix') or
           SameText(AName, 'interface_prefix') or
           SameText(AName, 'pointer_prefix') or
           SameText(AName, 'field_prefix') or
           SameText(AName, 'param_prefix') or
           SameText(AName, 'method_case') or
           SameText(AName, 'local_case') or
           SameText(AName, 'keyword_case');
end;

{ ============================================================
  Helper: read a naming scalar string from cfg by param name
  ============================================================ }

function GetNamingString(const ACfg: TLintConfig; const AName: string): string;
begin
  if SameText(AName, 'class_prefix') then
    Result:= ACfg.Naming.ClassPrefix
  else if SameText(AName, 'exception_prefix') then
    Result:= ACfg.Naming.ExceptionPrefix
  else if SameText(AName, 'interface_prefix') then
    Result:= ACfg.Naming.InterfacePrefix
  else if SameText(AName, 'pointer_prefix') then
    Result:= ACfg.Naming.PointerPrefix
  else if SameText(AName, 'field_prefix') then
    Result:= ACfg.Naming.FieldPrefix
  else if SameText(AName, 'param_prefix') then
    Result:= ACfg.Naming.ParamPrefix
  else if SameText(AName, 'method_case') then
    Result:= ACfg.Naming.MethodCase
  else if SameText(AName, 'local_case') then
    Result:= ACfg.Naming.LocalCase
  else if SameText(AName, 'keyword_case') then
    Result:= ACfg.Naming.KeywordCase
  else
    Result:= '';
end;

{ ============================================================
  Helper: write a naming scalar string back to cfg by param name
  ============================================================ }

procedure SetNamingString(var ACfg: TLintConfig; const AName, AValue: string);
begin
  if SameText(AName, 'class_prefix') then
    ACfg.Naming.ClassPrefix:= AValue
  else if SameText(AName, 'exception_prefix') then
    ACfg.Naming.ExceptionPrefix:= AValue
  else if SameText(AName, 'interface_prefix') then
    ACfg.Naming.InterfacePrefix:= AValue
  else if SameText(AName, 'pointer_prefix') then
    ACfg.Naming.PointerPrefix:= AValue
  else if SameText(AName, 'field_prefix') then
    ACfg.Naming.FieldPrefix:= AValue
  else if SameText(AName, 'param_prefix') then
    ACfg.Naming.ParamPrefix:= AValue
  else if SameText(AName, 'method_case') then
    ACfg.Naming.MethodCase:= AValue
  else if SameText(AName, 'local_case') then
    ACfg.Naming.LocalCase:= AValue
  else if SameText(AName, 'keyword_case') then
    ACfg.Naming.KeywordCase:= AValue;
end;

{ ============================================================
  Helper: recompute category header tri-state from its rule boxes
  ============================================================ }

procedure RecomputeCatTriState(ACatCB: TCheckBox);
var
  CT     : TCatTag  ;
  CB     : TCheckBox;
  HaveOn , HaveOff: Boolean;
begin
  if not (TObject(ACatCB.Tag) is TCatTag) then Exit;
  CT:= TCatTag(TObject(ACatCB.Tag));
  HaveOn := False;
  HaveOff:= False;
  for CB in CT.RuleBoxes do
  begin
    if CB.Checked then HaveOn:= True else HaveOff:= True;
    if HaveOn and HaveOff then Break;
  end;
  ACatCB.OnClick:= nil;
  try
    if HaveOn and not HaveOff then
      ACatCB.State:= cbChecked
    else if HaveOff and not HaveOn then
      ACatCB.State:= cbUnchecked
    else
      ACatCB.State:= cbGrayed;
  finally
    { re-connect OnClick from the stored tag }
  end;
end;

{ ============================================================
  Search helpers
  ============================================================ }

/// <summary>Returns True iff ARule should be shown given ASearch filter.
/// Case-insensitive substring match on Id or Title; empty ASearch = show all.</summary>
function RuleMatchesSearch(const ARule: TCatalogRule; const ASearch: string): Boolean;
begin
  if ASearch = '' then
    Result:= True
  else
    Result:= ContainsText(ARule.Id, ASearch) or ContainsText(ARule.Title, ASearch);
end;

/// <summary>OnChange handler for the search TEdit.  Shows/hides the (x) button and
/// (re)starts the debounce timer; the refill itself runs in SearchTimerTick, from the
/// cached JSON without a CLI re-call.</summary>
procedure TLintOptionsFrame.SearchChanged(Sender: TObject);
begin
  FBtnSearchClear.Visible:= FEdtSearch.Text <> '';
  FSearchTimer.Enabled:= False;
  FSearchTimer.Enabled:= True;  { restart: every keystroke / clear pushes the refill back }
end;

procedure TLintOptionsFrame.UpdateOverridesButton;
begin
  FBtnOverrides.Caption:= OverridesButtonCaption(Length(FCfg.RuleOverrides));
end;

procedure TLintOptionsFrame.OverridesClick(Sender: TObject);
begin
  ShowOverridesDialog;
end;

{ B44: the modal list of the active config's rule_overrides entries (Disable Rule... in
  the editor writes them) with a Revert button. Revert removes the entry from the file,
  reloads the config and redraws the rules list; unsaved toggles are kept. }
type
  TOverridesDialog = class(TComponent)
  private
    FFrame : TLintOptionsFrame;
    FLst   : TListBox;
    FBtnRev: TButton;
    FIds   : TList<string>;
    procedure Fill;
    procedure RevertClick(Sender: TObject);
  public
    constructor Create(AFrame: TLintOptionsFrame; ADlg: TForm; AList: TListBox; ARevert: TButton); reintroduce;
    destructor Destroy; override;
  end;

constructor TOverridesDialog.Create(AFrame: TLintOptionsFrame; ADlg: TForm; AList: TListBox; ARevert: TButton);
begin
  inherited Create(ADlg);
  FFrame := AFrame;
  FIds   := TList<string>.Create;
  FLst   := AList;
  FBtnRev:= ARevert;
  FBtnRev.Hint    := 'Remove the selected override from the config: the rule runs again';
  FBtnRev.ShowHint:= True;
  FBtnRev.OnClick := RevertClick;
  Fill;
end;

destructor TOverridesDialog.Destroy;
begin
  FIds.Free;
  inherited Destroy;
end;

procedure TOverridesDialog.Fill;
begin
  FLst.Items.BeginUpdate;
  try
    FLst.Items.Clear;
    FIds.Clear;
    for var Ov: TRuleOverride in FFrame.FCfg.RuleOverrides do
    begin
      FLst.Items.Add(RuleOverrideCaption(Ov));
      FIds.Add(Ov.RuleId);
    end;
  finally
    FLst.Items.EndUpdate;
  end;
  FBtnRev.Enabled:= FLst.Count > 0;
  if FLst.Count > 0 then FLst.ItemIndex:= 0;
end;

procedure TOverridesDialog.RevertClick(Sender: TObject);
begin
  if (FLst.ItemIndex < 0) or (FLst.ItemIndex >= FIds.Count) then Exit;
  if FFrame.MaySave and TLintConfigWriter.RevertRuleOverride(FFrame.CfgPath, FIds[FLst.ItemIndex]) then
  begin
    FFrame.ShowReadState(FFrame.ReadConfig(FFrame.FProfile));
    FFrame.RenderCatalog(FFrame.FCatalogJSON);
    FFrame.UpdateOverridesButton;
  end;
  Fill;
end;

procedure TLintOptionsFrame.ShowOverridesDialog;
var
  Dlg   : TForm;
  List  : TListBox;
  Revert: TButton;
begin
  if CfgPath = '' then
  begin
    IdeShowMessage('drag-lint: no active project, so there is no config to list.');
    Exit;
  end;
  Dlg:= BuildListActionDialog(Self, 'drag-lint rule overrides', 'Revert', List, Revert);
  try
    TOverridesDialog.Create(Self, Dlg, List, Revert);
    ThemeForm(Dlg, TForm);
    Dlg.ShowModal;
  finally
    Dlg.Free;
  end;
end;
procedure TLintOptionsFrame.SearchTimerTick(Sender: TObject);
begin
  FSearchTimer.Enabled:= False;
  if not SearchRefillNeeded(FSearch, FEdtSearch.Text, FHasData) then Exit;
  FSearch:= Trim(FEdtSearch.Text);
  RenderCatalog(FCatalogJSON);
end;

procedure TLintOptionsFrame.SearchClearClick(Sender: TObject);
begin
  FEdtSearch.Clear;
  if FEdtSearch.CanFocus then FEdtSearch.SetFocus;
end;

{ ============================================================
  TLintOptionsFrame
  ============================================================ }

constructor TLintOptionsFrame.Create(AOwner: TComponent);
begin
  CreatePage(AOwner, nil);
end;

constructor TLintOptionsFrame.CreatePage(AOwner: TComponent; pHost: TWinControl; pPPI: Integer);
begin
  { CreateScaledNew (NOT Create) -- this is a code-built form with NO .dfm resource;
    the TFrame/TCustomForm Create path would call InitInheritedComponent and
    raise EResNotFound. Mirrors TDragLintStructureForm (the working dock tab). }
  inherited CreateScaledNew(AOwner, pPPI);
  SetFormFont(Self, pHost); { before the layout: the sizes follow the font }
  FCatalogJSON:= '';
  FRun        := TCliRunSlot.Create;
  FHasData    := False;
  FDirty      := False;
  FProfile    := '';
  FCfg        := TLintConfig.Load('', '');  { default no-op config }
  FAutoFixCBs := TDictionary<string, TCheckBox>.Create;
  FPending    := TDictionary<string, Boolean>.Create;
  FNamingEditors := TDictionary<string, TEdit>.Create;
  FApplyingPreset:= False;
  BuildControls;
  ThemeForm(Self, TLintOptionsFrame);
end;

destructor TLintOptionsFrame.Destroy;
begin
  { Only holds references to VCL-owned checkboxes/edits; free the maps, not
    the controls themselves (owned by Self / their parent GroupBox). }
  { N5 (1.51.2): the dock frame is destroyed while the IDE tears down. 1.51.1 asked
    and saved here; the dialog came late and Save hit freed IDE services (5-6 error
    boxes). At teardown: no UI, no save -- discard and log one line. }
  if DecideUnsaved(FDirty, FHasData, upTeardown) = uaDiscard then
    OutputDebugString(PChar(UnsavedDiscardLogLine('Lint Options')));  // dl:ok outputdebugstring@7c48 -- teardown cannot prompt or write files; the debugger channel is the only safe sink
  FRun.Free;  { abandons the run in flight: its answer never reaches a dead frame }
  FAutoFixCBs.Free;
  FNamingEditors.Free;
  FPending.Free;
  inherited;
end;

procedure TLintOptionsFrame.BuildControls;
const
  { pixels at 96 dpi }
  FRAME_W = 500;
  FRAME_H = 600;
  ROW_H   = 24;   { a button, box or edit of the two top rows }
  ROW_PAD = 8;    { room above and below its text }
  BTN_W   = 60;
  COMBO_W = 100;
  USE_W   = 44;   { the Use box }
  OVR_W   = 108;  { the Overrides button }
  EDGE    = 4;    { around and between them }
  INDENT  = 8;    { left edge of the texts }
  POINTS_PER_INCH = 72;
  MANY    = 999;  { overrides: the button caption is measured with it }
  GLYPH_CANCEL = $E711;  { Segoe MDL2 Assets 'Cancel' }
begin
  Width := ScaleValue(FRAME_W);
  Height:= ScaleValue(FRAME_H);
  var Gap: Integer:= ScaleValue(EDGE);
  var RowH: Integer:= FitHeight(Self, ROW_H, ROW_PAD);
  { a text in the middle of a row }
  var TextTop: Integer:= Gap + (RowH - LineHeight(Font)) div 2;

  { --- Top panel: counts + buttons --- }
  FPanelTop:= TPanel.Create(Self);
  FPanelTop.Parent     := Self;
  FPanelTop.Align      := alTop;
  FPanelTop.Height     := RowH + 2 * Gap;
  FPanelTop.BevelOuter := bvNone;

  FBtnSave:= TButton.Create(Self);
  FBtnSave.Parent  := FPanelTop;
  FBtnSave.Caption := 'Save';
  FBtnSave.Width   := Max(ScaleValue(BTN_W), WidestText(Font, ['Save *'], [fsBold]) + ScaleValue(BUTTON_EXTRA)); { its caption with unsaved changes }
  FBtnSave.Height  := RowH;
  FBtnSave.Top     := Gap;
  FBtnSave.Anchors := [akTop, akRight];
  FBtnSave.Left    := FPanelTop.Width - FBtnSave.Width - Gap;
  FBtnSave.OnClick := BtnSaveClick;

  FBtnReload:= TButton.Create(Self);
  FBtnReload.Parent  := FPanelTop;
  FBtnReload.Caption := 'Reload';
  FBtnReload.Width   := FitWidth(FBtnReload, [FBtnReload.Caption], BTN_W, BUTTON_EXTRA);
  FBtnReload.Height  := RowH;
  FBtnReload.Top     := Gap;
  FBtnReload.Anchors := [akTop, akRight];
  FBtnReload.Left    := FBtnSave.Left - FBtnReload.Width - Gap;
  FBtnReload.OnClick := BtnReloadClick;

  { Profile combo: editable drop-down; (base) = top-level config, any other
    name = named profile.  Placed to the left of Reload with a short label. }
  FCboProfile:= TComboBox.Create(Self);
  FCboProfile.Parent  := FPanelTop;
  FCboProfile.Style   := csDropDown;   { editable -- lets the user type a new name }
  FCboProfile.Width   := ScaleValue(COMBO_W);
  FCboProfile.Top     := Gap;
  FCboProfile.Anchors := [akTop, akRight];
  FChkUse:= TCheckBox.Create(Self);
  FChkUse.Parent  := FPanelTop;
  FChkUse.Caption := 'Use';
  FChkUse.Width   := FitWidth(FChkUse, [FChkUse.Caption], USE_W, BUTTON_EXTRA);
  FChkUse.Height  := RowH;
  FChkUse.Top     := Gap;
  FChkUse.Anchors := [akTop, akRight];
  FChkUse.Left    := FBtnReload.Left - FChkUse.Width - Gap;
  FChkUse.Hint    := 'Every lint run of this project, the marks in the editor included, uses the profile shown. Written at once.';
  FChkUse.ShowHint:= True;
  FChkUse.OnClick := UseClick;

  FCboProfile.Left    := FChkUse.Left - FCboProfile.Width - Gap;
  FCboProfile.OnSelect:= ProfileSelected;
  FCboProfile.Items.Add('(base)');
  FCboProfile.ItemIndex:= 0;

  FLblProfile:= TLabel.Create(Self);
  FLblProfile.Parent  := FPanelTop;
  FLblProfile.Caption := 'Profile:';
  FLblProfile.AutoSize:= True;
  FLblProfile.Top     := TextTop;
  FLblProfile.Left    := FCboProfile.Left - FLblProfile.Width - Gap;
  FLblProfile.Anchors := [akTop, akRight];

  FLblCounts:= TLabel.Create(Self);
  FLblCounts.Parent  := FPanelTop;
  FLblCounts.AutoSize:= False;
  FLblCounts.Caption := 'Not loaded';
  { up to the Profile label, never under it; the hint has the whole text }
  FLblCounts.SetBounds(ScaleValue(INDENT), Gap, FLblProfile.Left - Gap - ScaleValue(INDENT), RowH);
  FLblCounts.Layout:= tlCenter;
  FLblCounts.EllipsisPosition:= epEndEllipsis;
  FLblCounts.ShowHint:= True;
  FLblCounts.Anchors := [akLeft, akTop, akRight];

  FUnread:= TUnreadStrip.CreateIn(Self, TryAgainClick);

  { --- Search row: its own line below the top button panel --- }
  FPanelSearch:= TPanel.Create(Self);
  FPanelSearch.Parent     := Self;
  FPanelSearch.Align      := alTop;
  FPanelSearch.Top        := FPanelTop.Height; { stack directly below FPanelTop }
  FPanelSearch.Height     := RowH + 2 * Gap;
  FPanelSearch.BevelOuter := bvNone;

  { Magnifier glyph -- Segoe MDL2 Assets U+E721 (Search). Assigned via WideChar
    so the .pas source stays strict 7-bit ASCII (no literal Unicode glyph). }
  FLblSearchIcon:= TLabel.Create(Self);
  FLblSearchIcon.Parent    := FPanelSearch;
  FLblSearchIcon.Left      := ScaleValue(INDENT);
  FLblSearchIcon.Top       := TextTop;
  FLblSearchIcon.AutoSize  := True;
  FLblSearchIcon.Font.Name := ICON_GLYPH_FONT;  // theme-ok: an icon glyph font, not text -- REVIEWED 2026-12-23 IDETHEME25
  FLblSearchIcon.Font.Height:= -MulDiv(10, PixelsPerInch, POINTS_PER_INCH);  // theme-ok: size of the fallback / icon font above -- REVIEWED 2026-12-23 IDETHEME25
  FLblSearchIcon.Caption   := WideChar($E721);

  FLblSearch:= TLabel.Create(Self);
  FLblSearch.Parent  := FPanelSearch;
  FLblSearch.Left    := FLblSearchIcon.Left + FLblSearchIcon.Width + 2 * Gap;
  FLblSearch.Top     := TextTop;
  FLblSearch.AutoSize:= True;
  FLblSearch.Caption := 'Search';

  FBtnOverrides:= TButton.Create(Self);
  FBtnOverrides.Parent  := FPanelSearch;
  FBtnOverrides.Width   := FitWidth(FBtnOverrides, [OverridesButtonCaption(0), OverridesButtonCaption(MANY)], OVR_W, BUTTON_EXTRA);
  FBtnOverrides.Height  := RowH;
  FBtnOverrides.Top     := Gap;
  FBtnOverrides.Anchors := [akTop, akRight];
  FBtnOverrides.Left    := FPanelSearch.Width - FBtnOverrides.Width - Gap;
  FBtnOverrides.Caption := OverridesButtonCaption(0);
  FBtnOverrides.Hint    := 'Rules switched off by Disable Rule... in the project config; revert one to run it again';
  FBtnOverrides.ShowHint:= True;
  FBtnOverrides.OnClick := OverridesClick;

  FEdtSearch:= TEdit.Create(Self);
  FEdtSearch.Parent   := FPanelSearch;
  FEdtSearch.Left     := FLblSearch.Left + FLblSearch.Width + 2 * Gap;
  FEdtSearch.Top      := Gap;
  FEdtSearch.Height   := RowH;
  { right of it: the (x) button and the Overrides button }
  FEdtSearch.Width    := FBtnOverrides.Left - FEdtSearch.Left - RowH - 2 * Gap;
  FEdtSearch.Anchors  := [akLeft, akTop, akRight];
  FEdtSearch.TextHint := 'Search rules...';
  FEdtSearch.OnChange := SearchChanged;

  { (x) clear button -- Segoe MDL2 Assets U+E711 (Cancel), via WideChar to keep the source 7-bit ASCII. }
  FBtnSearchClear:= TSpeedButton.Create(Self);
  FBtnSearchClear.Parent    := FPanelSearch;
  FBtnSearchClear.Flat      := True;
  FBtnSearchClear.Width     := RowH;
  FBtnSearchClear.Height    := RowH;
  FBtnSearchClear.Left      := FEdtSearch.Left + FEdtSearch.Width + Gap div 2;
  FBtnSearchClear.Top       := Gap;
  FBtnSearchClear.Anchors   := [akTop, akRight];
  FBtnSearchClear.Font.Name := ICON_GLYPH_FONT;  // theme-ok: an icon glyph font, not text -- REVIEWED 2026-12-23 IDETHEME25
  FBtnSearchClear.Font.Height:= -MulDiv(9, PixelsPerInch, POINTS_PER_INCH);  // theme-ok: size of the fallback / icon font above -- REVIEWED 2026-12-23 IDETHEME25
  FBtnSearchClear.Caption   := WideChar(GLYPH_CANCEL);
  FBtnSearchClear.Hint      := 'Clear the search';
  FBtnSearchClear.ShowHint  := True;
  FBtnSearchClear.Visible   := False;
  FBtnSearchClear.OnClick   := SearchClearClick;

  FSearchTimer:= TTimer.Create(Self);
  FSearchTimer.Enabled := False;
  FSearchTimer.Interval:= SEARCH_DEBOUNCE_MS;
  FSearchTimer.OnTimer := SearchTimerTick;

  { --- Scrollable body --- }
  FScroll:= TScrollBox.Create(Self);
  FScroll.Parent    := Self;
  FScroll.Align     := alClient;
  FScroll.AutoScroll:= True;
  FScroll.BorderStyle:= bsNone;
end;

procedure TLintOptionsFrame.ClearBody;
var
  i: Integer;
begin
  { Remove all child controls from the scroll box, oldest-first to avoid
    reparenting artefacts.  Owned controls are freed by Self on destroy,
    but we want them gone from the scroll box now. }
  for i:= FScroll.ControlCount - 1 downto 0 do
    FScroll.Controls[i].Free;
end;

{ ---- category header OnClick: toggle all rule boxes in the group ---- }

procedure TLintOptionsFrame.CatHeaderClick(Sender: TObject);
var
  CB : TCheckBox;
  CT : TCatTag  ;
  RCB: TCheckBox;
  WantChecked: Boolean;
begin
  CB:= TCheckBox(Sender);
  if not (TObject(CB.Tag) is TCatTag) then Exit;
  CT:= TCatTag(TObject(CB.Tag));
  { Use new state as target; if grayed, user click moves to checked. }
  WantChecked:= CB.State <> cbUnchecked;
  CB.AllowGrayed:= False; { user click collapses grayed to checked/unchecked }
  for RCB in CT.RuleBoxes do
    RCB.Checked:= WantChecked;
end;

{ ---- rule checkbox OnClick: propagate to parent cat header ---- }

procedure TLintOptionsFrame.RuleChecked(Sender: TObject);
var
  RuleCB  : TCheckBox  ;
  Prnt    : TWinControl;
  HeaderCB: TCheckBox  ;
  j       : Integer    ;
begin
  RuleCB:= TCheckBox(Sender);
  if FHasData then
  begin
    if (RuleCB.Tag <> 0) and (TObject(RuleCB.Tag) is TRuleTag) then
      FPending.AddOrSetValue(TRuleTag(TObject(RuleCB.Tag)).Rule.Id, RuleCB.Checked);  { B36: a refill rebuilds from the saved config; this is what it must re-apply }
    FDirty:= True;          { B-OWN2: live count + unsaved marker on every toggle }
    UpdateCountsLabel;
  end;
  { Walk siblings to find the category header checkbox (carries TCatTag) }
  Prnt:= RuleCB.Parent;
  if Prnt = nil then Exit;
  for j:= 0 to Prnt.ControlCount - 1 do
  begin
    if Prnt.Controls[j] is TCheckBox then
    begin
      HeaderCB:= TCheckBox(Prnt.Controls[j]);
      if TObject(HeaderCB.Tag) is TCatTag then
      begin
        RecomputeCatTriState(HeaderCB);
        { re-attach OnClick (RecomputeCatTriState clears it) }
        HeaderCB.OnClick:= CatHeaderClick;
        Break;
      end;
    end;
  end;
end;

{ ============================================================
  Helper: Load initial text for a non-int param editor from cfg
  ============================================================ }

function LoadParamInitText(const ACfg: TLintConfig; const AParam: TRuleParam): string;
begin
  if TLintConfigWriter.TryParamText(ACfg, AParam.Name, Result) then
  begin
    { an unconfigured exception class shows the catalogue default; SetParamText does not store that back }
    if (Result = '') and SameText(AParam.Name, 'exception_class') then Result:= AParam.DefaultValue;
    Exit;
  end;
  { Naming int (min_identifier_len): handled by pkInt branch in RenderCatalog }
  if IsNamingStringParam(AParam.Name) then
    Result:= GetNamingString(ACfg, AParam.Name)
  else if SameText(AParam.Name, 'const_case') then
    Result:= JoinStrArr(ACfg.Naming.ConstCase)
  else if SameText(AParam.Name, 'hungarian_prefixes') then
    Result:= JoinStrArr(ACfg.Naming.HungarianPrefixes)

  else if SameText(AParam.Name, 'short_identifier_check') then
  begin
    if ACfg.Naming.ShortIdentifierCheck then Result:= 'true'
    else Result:= 'false';
  end
  else
    Result:= AParam.DefaultValue;
end;

{ ---- RenderCatalog: clear body, parse, build GroupBoxes + controls ---- }

procedure TLintOptionsFrame.RenderCatalog(const AJSON: string);
var
  SavedCursor: TCursor;
begin
  { Rebuilding ~400 rules creates ~1500 controls; with the scroll box shown and aligning,
    each one repaints / re-lays-out the whole box (27 s measured on the full list, ~4.6 s hidden). }
  Inc(FRenderCount);
  SavedCursor:= Screen.Cursor;
  Screen.Cursor:= crHourGlass;
  FCursorInRender:= Screen.Cursor;
  FScroll.DisableAlign;
  FScroll.Visible:= False;
  try
    RenderCatalogCore(AJSON);
  finally
    FScroll.Visible:= True;
    FScroll.EnableAlign;
    Screen.Cursor:= SavedCursor;
  end;
end;

procedure TLintOptionsFrame.RenderCatalogCore(const AJSON: string);
const
  { pixels at 96 dpi; a height or width is at least this and grows with the font }
  LEFT_96         = 8;   { left margin inside a group }
  GAP_96          = 6;
  INDENT_96       = 16;  { of a parameter }
  GROUP_HEAD_96   = 26;
  ROW_96          = 22;  { check box, edit }
  LABEL_96        = 18;  { of a parameter }
  BUTTON_96       = 84;  { also the auto-fix box at the right }
  PRESET_LABEL_96 = 96;
  PRESET_LIST_96  = 100;
  LINE_EXTRA      = 4;   { above and below the text of a row }
  EDIT_EXTRA      = 8;
var
  Rules   : TCatalogRules;
  CatNames: TList<string>;
  GrpMap  : TDictionary<string, TGroupBox>;
  RuleMap : TDictionary<string, TCheckBox>; { id -> checkbox, for cat tristate }
  CatCBMap: TDictionary<string, TCheckBox>;
  CatTagMap: TDictionary<string, TCatTag> ;
  CatYMap : TDictionary<string, Integer>  ; { running Y per category }
  Rule    : TCatalogRule;
  Param   : TRuleParam  ;
  CatName : string      ;
  Grp     : TGroupBox   ;
  CatCB   : TCheckBox   ;
  RuleCB  : TCheckBox   ;
  AutoFixCB: TCheckBox  ;
  RuleTag : TRuleTag    ;
  CatTag  : TCatTag     ;
  SpnEdt  : TSpinEdit   ;
  StrEdt  : TEdit       ;
  PrmLbl  : TLabel      ;
  GrpY    : Integer     ;
  GrpW    : Integer     ;
  Checked : Boolean     ;
  DefVal  : Integer     ;
  GrpLeft : Integer     ;
  PE      : TParamEditor;
begin
  { sizes at the resolution and in the font the page has now }
  var LM: Integer := ScaleValue(LEFT_96);
  var GM: Integer := ScaleValue(GAP_96);
  var IND: Integer:= ScaleValue(INDENT_96);
  var GHH: Integer:= FitHeight(Self, GROUP_HEAD_96, LINE_EXTRA + GAP_96);
  var CH: Integer := FitHeight(Self, ROW_96, LINE_EXTRA);
  var AFW: Integer:= FitWidth(Self, ['auto-fix'], BUTTON_96, CHECK_EXTRA);
  var EH: Integer := FitHeight(Self, ROW_96, EDIT_EXTRA);
  var PH: Integer := FitHeight(Self, LABEL_96, LINE_EXTRA - 1);
  var PEH: Integer:= EH + ScaleValue(GAP_96);                 { an editor with the gap below it }
  var PRH: Integer:= EH + ScaleValue(LINE_EXTRA);             { the row of the naming preset }
  var PLW: Integer:= FitWidth(Self, ['Naming preset:'], PRESET_LABEL_96, LEFT_96);
  var PBW: Integer:= FitWidth(Self, ['Save as...', 'Delete'], BUTTON_96, BUTTON_EXTRA);
  var PBG: Integer:= ScaleValue(GAP_96);
  var PCW: Integer:= FitWidth(Self, [PRESET_LABEL_EMBARCADERO, PRESET_LABEL_HOUSE, PRESET_LABEL_CUSTOM], PRESET_LIST_96, COMBO_EXTRA);
  var MinGrp: Integer:= 2 * LM + PLW + PCW + 2 * (PBW + PBG); { below it the page scrolls sideways }
  ClearBody;
  FCatalogJSON:= AJSON;

  { ClearBody freed the old checkboxes; drop the now-dangling references.
    The dictionary persists (form field) so Save can read the rebuilt set. }
  if FAutoFixCBs = nil then
    FAutoFixCBs:= TDictionary<string, TCheckBox>.Create
  else
    FAutoFixCBs.Clear;

  { Same lifetime as FAutoFixCBs: ClearBody freed the old naming editors too. }
  if FNamingEditors = nil then
    FNamingEditors:= TDictionary<string, TEdit>.Create
  else
    FNamingEditors.Clear;
  FLblPreset      := nil;
  FCboPreset      := nil;
  FBtnSavePreset  := nil;
  FBtnDeletePreset:= nil;

  Rules:= ParseCatalog(AJSON);
  if Length(Rules) = 0 then
  begin
    var ErrLbl: TLabel:= TLabel.Create(Self);
    ErrLbl.Parent  := FScroll;
    ErrLbl.Left    := LM;
    ErrLbl.Top     := LM;
    ErrLbl.Caption := 'No rules returned by drag-lint rules --json.';
    ErrLbl.AutoSize:= True;
    FLblCounts.Caption:= 'No rules loaded.';
    Exit;
  end;

  { Config is loaded into FCfg by ReloadCatalogAndConfig before RenderCatalog
    is called; use it directly here. }

  { Collect categories in order of first appearance }
  CatNames := TList<string>.Create;
  GrpMap   := TDictionary<string, TGroupBox>.Create;
  RuleMap  := TDictionary<string, TCheckBox>.Create;
  CatCBMap := TDictionary<string, TCheckBox>.Create;
  CatTagMap:= TDictionary<string, TCatTag>.Create;
  CatYMap  := TDictionary<string, Integer>.Create;
  try
    { Compute group box heights: one pass to count rows }
    var CatHeights: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
    try
      for Rule in Rules do
      begin
        if not RuleMatchesSearch(Rule, FSearch) then Continue;
        CatName:= Rule.Category;
        if not CatHeights.ContainsKey(CatName) then
        begin
          CatHeights.AddOrSetValue(CatName, GHH + CH); { header checkbox }
          CatNames.Add(CatName);
        end;
        { one checkbox row }
        CatHeights[CatName]:= CatHeights[CatName] + CH;
        { param rows }
        for Param in Rule.Params do
        begin
          CatHeights[CatName]:= CatHeights[CatName] + PH + PEH;
        end;
      end;

      { Reserve one extra row in the "naming" category for the preset combo
        (Task 7), placed above its rule rows. }
      var NamingHeight: Integer;
      if CatHeights.TryGetValue('naming', NamingHeight) then
        CatHeights['naming']:= NamingHeight + PRH;

      { Create group boxes in order, stacked vertically }
      var GrpTop: Integer:= GM;
      for CatName in CatNames do
      begin
        Grp:= TGroupBox.Create(Self);
        Grp.Parent  := FScroll;
        GrpLeft     := GM;
        Grp.Left    := GrpLeft;
        Grp.Top     := GrpTop;
        Grp.Constraints.MinWidth:= MinGrp;
        Grp.Width   := Max(MinGrp, FScroll.ClientWidth - GM * 2);
        Grp.Height  := CatHeights[CatName] + LM;
        Grp.Caption := CatName;
        Grp.Anchors := [akLeft, akTop, akRight];
        Inc(GrpTop, Grp.Height + GM);
        GrpMap.AddOrSetValue(CatName, Grp);

        { Category header tri-state checkbox }
        CatTag:= TCatTag.CreateForCat(Self);
        CatTagMap.AddOrSetValue(CatName, CatTag);

        CatCB:= TCheckBox.Create(Self);
        CatCB.Parent     := Grp;
        CatCB.Left       := LM;
        CatCB.Top        := GHH;
        CatCB.Width      := Grp.Width - LM * 2;
        CatCB.Height     := CH;
        CatCB.Anchors    := [akLeft, akTop, akRight];
        CatCB.Caption    := 'All';
        CatCB.AllowGrayed:= True;
        CatCB.State      := cbGrayed;
        CatCB.Tag        := NativeInt(CatTag);
        CatCB.OnClick    := CatHeaderClick;
        CatCBMap.AddOrSetValue(CatName, CatCB);

        var NextY: Integer:= GHH + CH; { y for next rule row inside this grp }

        { Naming preset combo (Task 7): top of the "naming" group, above its
          rule rows. Bulk-applies a bundle to the 8 naming.* editors below;
          detection/selection is finished after the second pass builds them. }
        if SameText(CatName, 'naming') then
        begin
          FLblPreset:= TLabel.Create(Self);
          FLblPreset.Parent  := Grp;
          FLblPreset.Left    := LM;
          FLblPreset.Top     := NextY + (EH - LineHeight(Font)) div 2;
          FLblPreset.AutoSize:= True;
          FLblPreset.Caption := 'Naming preset:';

          FCboPreset:= TComboBox.Create(Self);
          FCboPreset.Parent    := Grp;
          FCboPreset.Style     := csDropDownList;
          FCboPreset.Left      := LM + PLW;
          FCboPreset.Top       := NextY;
          { Width leaves room for the two buttons anchored to the right edge
            (PBW each, PBG gap before each -- see below). }
          FCboPreset.Width     := Grp.Width - LM * 2 - PLW - 2 * (PBW + PBG);
          FCboPreset.Anchors   := [akLeft, akTop, akRight];
          FCboPreset.OnSelect  := PresetSelected;

          { "Save as..." / "Delete" (Task 7), right of the combo, anchored to
            the group box's right edge so they track FCboPreset.Width as the
            frame resizes (FCboPreset itself is anchored akLeft+akRight, so
            its right edge tracks the same resize). }
          FBtnSavePreset:= TButton.Create(Self);
          FBtnSavePreset.Parent  := Grp;
          FBtnSavePreset.Caption := 'Save as...';
          FBtnSavePreset.Top     := NextY;
          FBtnSavePreset.Width   := PBW;
          FBtnSavePreset.Height  := EH;
          FBtnSavePreset.Left    := Grp.Width - LM - 2 * PBW - PBG;
          FBtnSavePreset.Anchors := [akTop, akRight];
          FBtnSavePreset.OnClick := SavePresetClick;

          FBtnDeletePreset:= TButton.Create(Self);
          FBtnDeletePreset.Parent  := Grp;
          FBtnDeletePreset.Caption := 'Delete';
          FBtnDeletePreset.Top     := NextY;
          FBtnDeletePreset.Width   := PBW;
          FBtnDeletePreset.Height  := EH;
          FBtnDeletePreset.Left    := Grp.Width - LM - PBW;
          FBtnDeletePreset.Anchors := [akTop, akRight];
          FBtnDeletePreset.OnClick := DeletePresetClick;

          { Populate combo (built-ins + saved + Custom) now that FCboPreset
            exists; then Custom's numeric index is known for button state. }
          RebuildPresetCombo;
          UpdatePresetButtons;
          Inc(NextY, PRH);
        end;

        CatYMap.AddOrSetValue(CatName, NextY);
      end;
    finally
      CatHeights.Free;
    end;

    { Second pass: create rule controls }
    for Rule in Rules do
    begin
      if not RuleMatchesSearch(Rule, FSearch) then Continue;
      CatName:= Rule.Category;
      Grp    := GrpMap[CatName];
      GrpW   := Grp.Width - LM * 2;
      GrpY   := CatYMap[CatName];

      { Enabled overlay: ShouldKeep(id, not default_enabled) }
      Checked:= FCfg.ShouldKeep(Rule.Id, not Rule.DefaultEnabled);
      var PendingChecked: Boolean;
      if FPending.TryGetValue(Rule.Id, PendingChecked) then Checked:= PendingChecked;  { B36: an unsaved toggle wins over the saved config }

      RuleCB:= TCheckBox.Create(Self);
      RuleCB.Parent  := Grp;
      RuleCB.Left    := LM;
      RuleCB.Top     := GrpY;
      RuleCB.Width   := GrpW;
      RuleCB.Height  := CH;
      RuleCB.Caption := Rule.Id + ' - ' + Rule.Title;
      RuleCB.Hint    := StringReplace(RuleCB.Caption, '|', '/', [rfReplaceAll]); { the whole text when the page is narrow }
      RuleCB.ShowHint:= True;
      RuleCB.Checked := Checked;
      RuleCB.Anchors := [akLeft, akTop, akRight];
      RuleCB.OnClick := RuleChecked;
      Inc(GrpY, CH);

      RuleTag:= TRuleTag.CreateForRule(Self, Rule);
      RuleCB.Tag:= NativeInt(RuleTag);

      { For a FIXABLE rule, add a second 'auto-fix' checkbox on the SAME row,
        right-aligned. Narrow the enable box to leave room. The auto-fix box
        carries NO TRuleTag (Tag stays 0) so the Save enable-walk and
        UpdateCountsLabel -- which both filter on (Tag<>0) and (Tag is TRuleTag)
        -- never treat it as an enable box. It is tracked in FAutoFixCBs (by
        rule-id) so Save can read its toggle. Do NOT Inc(GrpY) again -- the
        enable box already advanced the row. }
      if Rule.Fixable then
      begin
        RuleCB.Width:= GrpW - AFW;

        AutoFixCB:= TCheckBox.Create(Self);
        AutoFixCB.Parent  := Grp;
        AutoFixCB.Top     := RuleCB.Top;
        AutoFixCB.Left    := LM + (GrpW - AFW);
        AutoFixCB.Width   := AFW;
        AutoFixCB.Height  := CH;
        AutoFixCB.Caption := 'auto-fix';
        AutoFixCB.Checked := not FCfg.IsAutoFixOff(Rule.Id); // every fix is on by default (1.37.0); unchecked = autofix_off
        AutoFixCB.Anchors := [akTop, akRight];
        AutoFixCB.OnClick := ControlChanged;
        FAutoFixCBs.AddOrSetValue(Rule.Id, AutoFixCB);
      end;

      { Param editors -- build one TParamEditor per param (ALL params) }
      for Param in Rule.Params do
      begin
        PrmLbl:= TLabel.Create(Self);
        PrmLbl.Parent  := Grp;
        PrmLbl.Left    := LM + IND;
        PrmLbl.Top     := GrpY;
        PrmLbl.Width   := GrpW - IND;
        PrmLbl.Caption := Param.Name + ':';
        PrmLbl.AutoSize:= True;
        Inc(GrpY, PH);

        PE.ParamName:= Param.Name;
        PE.Kind     := Param.Kind;

        if Param.Kind = pkInt then
        begin
          DefVal:= StrToIntDef(Param.DefaultValue, 0);

          { min_identifier_len -> Naming.MinIdentifierLen (NOT thresholds) }
          if IsNamingIntParam(Param.Name) then
            DefVal:= FCfg.Naming.MinIdentifierLen
          else
            DefVal:= FCfg.ThresholdFor(Rule.Id, DefVal); { key by rule id, not param name }

          SpnEdt:= TSpinEdit.Create(Self);
          SpnEdt.Parent  := Grp;
          SpnEdt.Left    := LM + IND;
          SpnEdt.Top     := GrpY;
          SpnEdt.Width   := FitWidth(SpnEdt, ['9999'], SPIN_W, SPIN_EXTRA);
          SpnEdt.Height  := EH;
          SpnEdt.MinValue:= 0;
          SpnEdt.MaxValue:= 9999;
          SpnEdt.Value   := DefVal;
          SpnEdt.OnChange:= ControlChanged;
          Inc(GrpY, PEH);

          PE.Ctrl:= SpnEdt;
        end
        else
        begin
          { string / stringlist / bool params -> TEdit, loaded from correct location }
          StrEdt:= TEdit.Create(Self);
          StrEdt.Parent  := Grp;
          StrEdt.Left    := LM + IND;
          StrEdt.Top     := GrpY;
          StrEdt.Width   := GrpW - IND;
          StrEdt.Height  := EH;
          StrEdt.Text    := LoadParamInitText(FCfg, Param);
          StrEdt.Anchors := [akLeft, akTop, akRight];
          StrEdt.OnChange:= ControlChanged;
          Inc(GrpY, PEH);

          { One of the 8 preset-bundle params (Task 7): register for
            ApplyPreset/DetectAndSetPreset and wire the "manual edit flips
            the combo to Custom" handler. }
          if MatchStr(Param.Name, NAMING_PRESET_PARAMS) then
          begin
            FNamingEditors.AddOrSetValue(Param.Name, StrEdt);
            StrEdt.OnChange:= NamingFieldChanged;
          end;

          PE.Ctrl:= StrEdt;
        end;

        RuleTag.Editors:= RuleTag.Editors + [PE];
      end;

      CatYMap[CatName]:= GrpY;

      { Register this rule checkbox with the category tag }
      CatTagMap[CatName].RuleBoxes.Add(RuleCB);
      RuleMap.AddOrSetValue(Rule.Id, RuleCB);
    end;

    { Recompute all cat header states }
    for CatName in CatNames do
    begin
      CatCB:= CatCBMap[CatName];
      RecomputeCatTriState(CatCB);
      { re-attach click handler after state set (RecomputeCatTriState detaches) }
      CatCB.OnClick:= CatHeaderClick;
    end;

    if FScroll.HandleAllocated then LayOutContainers(FScroll);

    { Initial preset detection -- runs after all 8 naming editors exist
      (search filtering may hide the naming category entirely, in which
      case FCboPreset is nil and DetectAndSetPreset is a no-op). }
    DetectAndSetPreset;
    UpdatePresetButtons;

    FHasData:= True;
    FDirty  := FPending.Count > 0;  { B36: a refill keeps the unsaved marker }
    UpdateCountsLabel;

  finally
    CatNames.Free;
    GrpMap.Free;
    RuleMap.Free;
    CatCBMap.Free;
    CatTagMap.Free;
    CatYMap.Free;
  end;
end;

procedure TLintOptionsFrame.UpdateCountsLabel;
var
  Rules       : TCatalogRules;
  Cats        : TList<string> ;
  Rule        : TCatalogRule  ;
  TotalRules  : Integer       ;
  EnabledCount: Integer       ;
  C           : TControl      ;
  CB          : TCheckBox     ;
  i           : Integer       ;
begin
  if not FHasData or (FCatalogJSON = '') then
  begin
    FLblCounts.Caption:= 'Not loaded';
    FBtnSave.Caption:= 'Save';
    FBtnSave.Font.Style:= [];
    Exit;
  end;
  Rules:= ParseCatalog(FCatalogJSON);
  TotalRules:= Length(Rules);

  { Count categories }
  Cats:= TList<string>.Create;
  try
    for Rule in Rules do
      if not Cats.Contains(Rule.Category) then Cats.Add(Rule.Category);

    { Count enabled from rendered checkboxes }
    EnabledCount:= 0;
    for i:= 0 to FScroll.ControlCount - 1 do
    begin
      C:= FScroll.Controls[i];
      if C is TGroupBox then
      begin
        var GB: TGroupBox:= TGroupBox(C);
        var j: Integer;
        for j:= 0 to GB.ControlCount - 1 do
        begin
          if GB.Controls[j] is TCheckBox then
          begin
            CB:= TCheckBox(GB.Controls[j]);
            { Only rule checkboxes (not cat headers) carry a TRuleTag }
            if (CB.Tag <> 0) and (TObject(CB.Tag) is TRuleTag) then
              if CB.Checked then Inc(EnabledCount);
          end;
        end;
      end;
    end;

    FLblCounts.Caption:= Format(
      '%d rules across %d categories, %d enabled',
      [TotalRules, Cats.Count, EnabledCount]);
    if FDirty then FLblCounts.Caption:= FLblCounts.Caption + ' (unsaved)';
    FLblCounts.Hint:= FLblCounts.Caption;
    FBtnSave.Caption:= if FDirty then 'Save *' else 'Save';
    FBtnSave.Font.Style:= if FDirty then [fsBold] else [];
  finally
    Cats.Free;
  end;
end;

{ ============================================================
  Public: ReloadCatalogAndConfig
  ============================================================ }

procedure TLintOptionsFrame.ReloadCatalogAndConfig;
begin
  { The file is read NOW, so that a file which cannot be read ends the load here. Until the catalog arrives the page still
    shows the rules it had, and FCfg / FStamp stay the ones of those rules: a Save in between is about them. }
  ShowReadState(if FHasData then TSettingsStamp.Take(CfgPath, PAGE_KEYS).WhyNotShown else ReadConfig(FProfile));
  if FUnread.Why <> '' then Exit;
  FLblCounts.Caption:= 'Loading the rule catalog...';
  FRun.Start('"' + ResolveExe + '" rules --json', RULES_CATALOG_STALL_MS, ShowCatalog);
end;

procedure TLintOptionsFrame.ShowCatalog(AExitCode: Integer; const AOutput: string);
begin
  if AExitCode <> 0 then
  begin
    { Show error label; don't crash }
    ClearBody;
    var ErrLbl: TLabel:= TLabel.Create(Self);
    ErrLbl.Parent  := FScroll;
    ErrLbl.Left    := ScaleValue(ERROR_GAP);
    ErrLbl.Top     := ScaleValue(ERROR_GAP);
    ErrLbl.WordWrap:= True;
    ErrLbl.Width   := Max(ScaleValue(ERROR_MIN_W), FScroll.ClientWidth - 2 * ScaleValue(ERROR_GAP));
    ErrLbl.Caption := Format(
      'drag-lint rules --json failed (exit %d). Ensure the exe path is set in Settings.',
      [AExitCode]);
    FLblCounts.Caption:= 'Load failed.';
    FHasData:= False; { no rules on the page: nothing that Save could write }
    Exit;
  end;
  { Load the active config (base or profile-merged) into the field so
    RenderCatalog can reference it directly: again, as the profile can have changed
    while the catalog was on its way. }
  ShowReadState(ReadConfig(FProfile));
  if FUnread.Why <> '' then Exit;
  FPending.Clear;  { B36: a fresh load from disk discards unsaved toggles, as Reload always did }
  RenderCatalog(AOutput);
  UpdateOverridesButton;
  ReloadProfileList;  { refresh combo after successful load }
end;

{ ============================================================
  Public: Save -- routes every catalog param to the location
  the linter actually reads (naming block or thresholds block).
  Iterates ALL params of ALL rules; no Break after first match.
  ============================================================ }

{ The lists of rules in the file now; empty for a file that cannot be read: MaySave tells the user about it. }
function SeenRuleLists(const pPath: string): TRuleLists;
begin
  try
    Result:= TLintConfigWriter.ReadRuleLists(pPath);
  except
    on ESettingsUnreadable do Result:= Default(TRuleLists);
    on EFileNotJson do Result:= Default(TRuleLists);
  end;
end;

procedure TLintOptionsFrame.Save;
var
  CP   : string       ;
  Cfg  : TLintConfig  ;
  i, j : Integer      ;
  GB   : TGroupBox    ;
  CB   : TCheckBox    ;
  RT   : TRuleTag     ;
  Rule : TCatalogRule ;
  PE   : TParamEditor ;
  SpnEdt: TSpinEdit   ;
  StrEdt: TEdit       ;
  Shown : string      ;
  Problems: TArray<string>;
begin
  if not FHasData and (FUnread.Why = '') then
  begin
    TellUser(NotSavedText('The rules are not loaded.', PRESS_RELOAD));
    Exit;
  end;
  CP:= CfgPath;
  var Seen: TRuleLists:= Default(TRuleLists);
  { before the question: a rule that another program disables from here on keeps its entry }
  if FUnread.Why = '' then Seen:= SeenRuleLists(CP);
  if not MaySave then Exit;

  { Baseline from the currently-displayed config so a search filter or loaded
    profile does not overwrite unrendered rules with stale on-disk values.
    FCfg holds the base-or-profile-merged config set in ReloadCatalogAndConfig.
    Rendered rules will override their values below; unrendered rules keep FCfg. }
  Cfg:= FCfg;

  { B36: unsaved toggles of rules a search filter hides (their checkboxes do not exist
    right now). The rendered rules are written by the walk below. }
  if FCatalogJSON <> '' then
    for var PRule: TCatalogRule in ParseCatalog(FCatalogJSON) do
    begin
      var PChecked: Boolean;
      if not FPending.TryGetValue(PRule.Id, PChecked) then Continue;
      if PRule.DefaultEnabled then TLintConfigWriter.SetRuleDisabled(Cfg, PRule.Id, not PChecked)
      else TLintConfigWriter.SetRuleEnabled(Cfg, PRule.Id, PChecked);
    end;

  { Walk group boxes then their child checkboxes }
  for i:= 0 to FScroll.ControlCount - 1 do
  begin
    if not (FScroll.Controls[i] is TGroupBox) then Continue;
    GB:= TGroupBox(FScroll.Controls[i]);
    for j:= 0 to GB.ControlCount - 1 do
    begin
      if not (GB.Controls[j] is TCheckBox) then Continue;
      CB:= TCheckBox(GB.Controls[j]);
      { Skip category headers (they have TCatTag, not TRuleTag) }
      if (CB.Tag = 0) or not (TObject(CB.Tag) is TRuleTag) then Continue;
      RT  := TRuleTag(TObject(CB.Tag));
      Rule:= RT.Rule;

      { Toggle enabled/disabled via ConfigWriter }
      if Rule.DefaultEnabled then
        TLintConfigWriter.SetRuleDisabled(Cfg, Rule.Id, not CB.Checked)
      else
        TLintConfigWriter.SetRuleEnabled(Cfg, Rule.Id, CB.Checked);

      { Persist ALL param editors -- no Break; route each to the correct location }
      for PE in RT.Editors do
      begin
        if PE.Ctrl = nil then Continue;

        if PE.Kind = pkInt then
        begin
          SpnEdt:= TSpinEdit(PE.Ctrl);
          { min_identifier_len -> Naming.MinIdentifierLen (naming block, NOT thresholds) }
          if IsNamingIntParam(PE.ParamName) then
            Cfg.Naming.MinIdentifierLen:= SpnEdt.Value
          else
            TLintConfigWriter.SetThreshold(Cfg, Rule.Id, SpnEdt.Value); { key by rule id, not param name }
        end
        else
        begin
          StrEdt:= TEdit(PE.Ctrl);
          if TLintConfigWriter.TryParamText(FCfg, PE.ParamName, Shown) then
          begin
            { routed by the writer; an edit box left as loaded changes nothing }
            var Problem: string:= TLintConfigWriter.ParamTextError(PE.ParamName, StrEdt.Text);
            if Problem <> '' then Problems:= Problems + [Problem]
            else if StrEdt.Text <> Shown then TLintConfigWriter.SetParamText(Cfg, PE.ParamName, StrEdt.Text);
          end
          else if IsNamingStringParam(PE.ParamName) then
            SetNamingString(Cfg, PE.ParamName, StrEdt.Text)
          else if SameText(PE.ParamName, 'const_case') then
            Cfg.Naming.ConstCase:= SplitCommaTrimmed(StrEdt.Text)
          else if SameText(PE.ParamName, 'hungarian_prefixes') then
            Cfg.Naming.HungarianPrefixes:= SplitCommaTrimmed(StrEdt.Text)
          else if SameText(PE.ParamName, 'short_identifier_check') then
            Cfg.Naming.ShortIdentifierCheck:= SameText(Trim(StrEdt.Text), 'true')
          else
            TLintConfigWriter.SetParamText(Cfg, PE.ParamName, StrEdt.Text);
          { unrecognised params are silently skipped; Task 5 human gate validates }
        end;
      end;
    end;
  end;

  { An invalid value (exception_class) is reported and nothing is written: never dropped silently. }
  if Length(Problems) > 0 then
  begin
    IdeMessageDlg(string.Join(sLineBreak, Problems), mtError, [mbOK], 0);
    Exit;
  end;

  { Collect the brake from the per-rule 'auto-fix' checkboxes: every fix is ON by
    default (1.37.0), so an UNCHECKED box is what is saved, as "autofix_off". SetAutoFixOff
    REPLACES the whole array. Only fixable rules ever get a box. }
  var AFOffIds: TArray<string>:= nil;
  for var OffId: string in FCfg.AutoFixOffIds do
    if not FAutoFixCBs.ContainsKey(OffId) then AFOffIds:= AFOffIds + [OffId]; { OPTSAVE27: a rule the search filter hides has no box }
  if FAutoFixCBs <> nil then
    for var Pair in FAutoFixCBs do
      if not Pair.Value.Checked then
        AFOffIds:= AFOffIds + [Pair.Key];
  Cfg.SetAutoFixOff(AFOffIds);

  { Branch destination: base config or named profile }
  var Target: string:= Trim(FCboProfile.Text);
  if SameText(Target, BASE_NAME) then Target:= '';
  if not MayReplace(Target) then Exit;
  if Target = '' then
    TLintConfigWriter.SaveToFile(CP, Cfg, Seen)
  else
  begin
    TLintConfigWriter.SaveToProfile(CP, Target, Cfg);
    FProfile:= Target;
  end;
  { B44: re-enabling a rule that a project override switches off must also drop that
    override, or the rule stays off behind a checked box. }
  for var Pair: TPair<string, Boolean> in FPending do
  begin
    var Ov: TRuleOverride;
    if Pair.Value and FCfg.FindRuleOverride(Pair.Key, Ov) and Ov.HasEnabled and not Ov.Enabled then
      TLintConfigWriter.RevertRuleOverride(CP, Pair.Key);
  end;
  FPending.Clear;
  FDirty:= False;
  UpdateCountsLabel;
  FCfg:= Cfg;
  FStamp:= TSettingsStamp.Take(CP, PAGE_KEYS); { if the next line cannot read the file, this stamp says why }
  ShowReadState(ReadConfig(FProfile));  { the saved file is the new baseline for the next Save }
  if FUnread.Why <> '' then Exit;
  UpdateOverridesButton;
  if FProfile <> '' then ReloadProfileList; { include a newly-typed name }
  if Assigned(FOnSaved) then FOnSaved();
end;

{ ============================================================
  CfgPath: returns the active project's drag-lint-lint.json path,
  or '' when no project is open.
  ============================================================ }

function TLintOptionsFrame.CfgPath: string;
var
  ProjDir: string;
begin
  ProjDir:= GetActiveProjDir;
  if ProjDir = '' then
    Result:= ''
  else
    Result:= IncludeTrailingPathDelimiter(ProjDir) + 'drag-lint-lint.json';
end;

{ ============================================================
  Naming-convention preset persistence (Task 6).

  Presets live under a new top-level "naming" object in CfgPath
  (drag-lint-lint.json), as a sibling of "rules"/"profiles". Shape (JSON,
  not Pascal comment braces -- see the round-trip test for a literal
  example): top-level "naming" object holding a "presets" array; each
  entry has a "name" string and a "values" object keyed by the 8
  NAMING_PRESET_PARAMS names (param_prefix, field_prefix, class_prefix,
  exception_prefix, interface_prefix, pointer_prefix, method_case,
  local_case).

  Every RMW below re-parses the WHOLE file into a TJSONObject, mutates only
  the "naming" sub-object in place (or creates it), and re-serializes the
  full Root -- so "rules", "profiles", and any other top-level key survive
  untouched. This mirrors WriteMaxReturnCases's RMW shape in
  DragLint.Plugin.OptionsFrames.pas (reuse-or-create nested object,
  RemovePair before re-adding, TFile.WriteAllText(..., TEncoding.UTF8)).
  ============================================================ }

function TLintOptionsFrame.ReadNamingPresets: TArray<TNamingPreset>;
var
  Path  : string;
  Parsed: TJSONValue;
  Root  : TJSONObject;
  NamingVal, ObjVal, ValsVal: TJSONValue;
  Naming: TJSONObject;
  Arr   : TJSONArray;
  i, k  : Integer;
  Obj, Vals: TJSONObject;
  P     : TNamingPreset;
  Res   : TList<TNamingPreset>;
  NameVal: TJSONValue;
begin
  SetLength(Result, 0);
  Path:= CfgPath;
  if (Path = '') or not TFile.Exists(Path) then Exit;

  Parsed:= nil;
  try
    Parsed:= TJSONObject.ParseJSONValue(TSourceFile.ReadSettings(Path));
  except
    { 2.9 W3-6: held or damaged since the page read it: the strip says so and offers "Try again"; an empty list alone looked
      like "no presets saved" }
    on E: ESettingsUnreadable do
    begin
      ShowReadState(E.Message);
      Exit;
    end;
  end; // try
  if not (Parsed is TJSONObject) then
  begin
    Parsed.Free;
    ShowReadState(TSettingsStamp.Take(Path, PAGE_KEYS).WhyNotShown); { '' for a file with nothing in it }
    Exit;
  end;
  Root:= TJSONObject(Parsed);

  Res:= TList<TNamingPreset>.Create;
  try
    NamingVal:= Root.GetValue('naming');
    if NamingVal is TJSONObject then
    begin
      Naming:= TJSONObject(NamingVal);
      ObjVal:= Naming.GetValue('presets');
      if ObjVal is TJSONArray then
      begin
        Arr:= TJSONArray(ObjVal);
        for i:= 0 to Arr.Count - 1 do
          if Arr.Items[i] is TJSONObject then
          begin
            Obj:= TJSONObject(Arr.Items[i]);
            NameVal:= Obj.GetValue('name');
            if NameVal is TJSONString then
              P.Name:= NameVal.Value
            else
              P.Name:= '';
            for k:= 0 to 7 do P.Values[k]:= '';
            ValsVal:= Obj.GetValue('values');
            if ValsVal is TJSONObject then
            begin
              Vals:= TJSONObject(ValsVal);
              for k:= 0 to 7 do
              begin
                NameVal:= Vals.GetValue(NAMING_PRESET_PARAMS[k]);
                if NameVal is TJSONString then
                  P.Values[k]:= NameVal.Value;
              end;
            end;
            if P.Name <> '' then Res.Add(P);
          end;
      end;
    end;
    Result:= Res.ToArray;
  finally
    Res.Free;
    Root.Free;
  end; // try
end;

procedure TLintOptionsFrame.WriteNamingPreset(const APreset: TNamingPreset);
var
  Path      : string;
  Text      : string;
  Root      : TJSONObject;
  NamingVal : TJSONValue;
  Naming    : TJSONObject;
  PresetsVal: TJSONValue;
  Arr, NewArr: TJSONArray;
  i, k      : Integer;
  ExistingObj, NewObj, ValsObj: TJSONObject;
  Nm        : string;
  NameVal   : TJSONValue;
  OldPair   : TJSONPair;
begin
  if APreset.Name = '' then Exit;
  Path:= CfgPath;
  if Path = '' then Exit;

  var Held: IInterface:= LockForUpdate(Path);  // dl:ok write-only-local@1d35 -- REVIEWED 2026-12-26 W5-7: scope guard -- releasing it at the end of the routine is its use
  { a file that cannot be read or holds no JSON object raises: it is never written over }
  Root:= if ReadSettled(Path, TSourceFile.ReadSettings, Text) then ParseForUpdate(Path, Text) else TJSONObject.Create;
  try
    { Reuse or create the top-level "naming" object so every OTHER top-level
      key (rules, profiles, ...) survives untouched. }
    NamingVal:= Root.GetValue('naming');
    if NamingVal is TJSONObject then
      Naming:= TJSONObject(NamingVal)
    else
    begin
      Naming:= TJSONObject.Create;
      Root.AddPair('naming', Naming);
    end; // if

    { Rebuild "presets" minus any same-named entry (SameText), then append
      the new/updated one. }
    NewArr:= TJSONArray.Create;
    PresetsVal:= Naming.GetValue('presets');
    if PresetsVal is TJSONArray then
    begin
      Arr:= TJSONArray(PresetsVal);
      for i:= 0 to Arr.Count - 1 do
        if Arr.Items[i] is TJSONObject then
        begin
          ExistingObj:= TJSONObject(Arr.Items[i]);
          NameVal:= ExistingObj.GetValue('name');
          if NameVal is TJSONString then Nm:= NameVal.Value else Nm:= '';
          if not SameText(Nm, APreset.Name) then
            NewArr.AddElement(ExistingObj.Clone as TJSONObject);
        end;
    end;

    ValsObj:= TJSONObject.Create;
    for k:= 0 to 7 do ValsObj.AddPair(NAMING_PRESET_PARAMS[k], APreset.Values[k]);
    NewObj:= TJSONObject.Create;
    NewObj.AddPair('name', APreset.Name);
    NewObj.AddPair('values', ValsObj);
    NewArr.AddElement(NewObj);

    { TJSONObject has no in-place "set" -- remove any existing pair first so
      a repeated save never leaves two "presets" pairs behind. }
    OldPair:= Naming.RemovePair('presets');
    OldPair.Free; { RemovePair returns nil if absent; TObject(nil).Free is a no-op }
    Naming.AddPair('presets', NewArr);

    { Pretty + no BOM + atomic swap, via the one implementation that gets it
      right -- see DRagLint.Core.JsonFile.WriteJsonFileAtomic. }
    WriteJsonFileAtomic(Path, Root);
  finally
    Root.Free;
  end; // try
end;

procedure TLintOptionsFrame.DeleteNamingPreset(const AName: string);
var
  Path      : string;
  Parsed    : TJSONValue;
  Root      : TJSONObject;
  NamingVal : TJSONValue;
  Naming    : TJSONObject;
  PresetsVal: TJSONValue;
  Arr, NewArr: TJSONArray;
  i         : Integer;
  ExistingObj: TJSONObject;
  Nm        : string;
  NameVal   : TJSONValue;
  OldPair   : TJSONPair;
begin
  if AName = '' then Exit;
  Path:= CfgPath;
  if Path = '' then Exit;
  var Held: IInterface:= LockForUpdate(Path);  // dl:ok write-only-local@1d35 -- REVIEWED 2026-12-26 W5-7: scope guard -- releasing it at the end of the routine is its use
  if not SettledFileExists(Path) then Exit; { nothing saved yet: nothing to delete }

  Root:= nil;
  try
    var Text: string:= TSourceFile.ReadSettings(Path); { 2.9 W3-6: a held file raises, as in WriteNamingPreset: the user hears that nothing was deleted }
    Parsed:= TJSONObject.ParseJSONValue(Text);
    if not (Parsed is TJSONObject) then
    begin
      Parsed.Free;
      Exit;
    end;
    Root:= TJSONObject(Parsed);

    NamingVal:= Root.GetValue('naming');
    if not (NamingVal is TJSONObject) then Exit; { no "naming" object: nothing to delete }
    Naming:= TJSONObject(NamingVal);

    PresetsVal:= Naming.GetValue('presets');
    if not (PresetsVal is TJSONArray) then Exit; { no presets array: nothing to delete }
    Arr:= TJSONArray(PresetsVal);

    { Rebuild "presets" minus the named entry; do NOT append. }
    NewArr:= TJSONArray.Create;
    for i:= 0 to Arr.Count - 1 do
      if Arr.Items[i] is TJSONObject then
      begin
        ExistingObj:= TJSONObject(Arr.Items[i]);
        NameVal:= ExistingObj.GetValue('name');
        if NameVal is TJSONString then Nm:= NameVal.Value else Nm:= '';
        if not SameText(Nm, AName) then
          NewArr.AddElement(ExistingObj.Clone as TJSONObject);
      end;

    OldPair:= Naming.RemovePair('presets');
    OldPair.Free; { RemovePair returns nil if absent; TObject(nil).Free is a no-op }
    Naming.AddPair('presets', NewArr);

    { Pretty + no BOM + atomic swap, via the one implementation that gets it
      right -- see DRagLint.Core.JsonFile.WriteJsonFileAtomic. }
    WriteJsonFileAtomic(Path, Root);
  finally
    Root.Free;
  end; // try
end;

{ ============================================================
  ReloadProfileList: fills FCboProfile with '(base)' plus any
  named profiles found in the on-disk config file.
  ============================================================ }

function TLintOptionsFrame.ReadConfig(const pProfile: string): string;
begin
  var Stamp: TSettingsStamp:= TSettingsStamp.Take(CfgPath, PAGE_KEYS); { first: a change between the two reads must count as a change }
  Result:= Stamp.WhyNotShown;
  if Result <> '' then Exit;
  try
    FCfg:= TLintConfig.Load(CfgPath, pProfile);
    if (pProfile <> '') and not FCfg.UserProfileFound then FCfg.ApplyHouseProfile(HouseProfilesFile, pProfile);
    FStamp:= Stamp;
    ShowUse;
  except
    on E: ESettingsUnreadable do Result:= E.Message; { held since the line above }
    on E: ELintConfigError do Result:= CfgPath + ' has a value that is not allowed: ' + E.Message + '.';
  end;
end;

procedure TLintOptionsFrame.ShowReadState(const pWhy: string);
begin
  FUnread.Tell(pWhy);
  FScroll.Enabled:= pWhy = '';
  FBtnSave.Enabled:= pWhy = '';
  FCboProfile.Enabled:= pWhy = '';
  FChkUse.Enabled:= pWhy = '';
  FBtnOverrides.Enabled:= pWhy = '';
  if (pWhy <> '') and not FHasData then FLblCounts.Caption:= 'Settings not read';
end;

procedure TLintOptionsFrame.TryAgainClick(Sender: TObject);
begin
  ReloadCatalogAndConfig;
end;

function TLintOptionsFrame.MayReplace(const pTarget: string): Boolean;
begin
  if pTarget = FProfile then Exit(True);
  var There: Boolean:= pTarget = '';
  for var Name: string in TLintConfigWriter.ListProfileNames(CfgPath) do There:= There or SameText(Name, pTarget);
  Result:= not There or AskUser(Format('This page shows the rules of %s. Save them as %s, which is there already? Yes replaces its rules by the ones shown.',
    [if FProfile = '' then BASE_NAME else FProfile, if pTarget = '' then BASE_NAME else pTarget]));
end;

procedure TLintOptionsFrame.ShowProfileName(const pProfile: string);
begin
  FCboProfile.ItemIndex:= if pProfile = '' then 0 else FCboProfile.Items.IndexOf(pProfile);
  if FCboProfile.ItemIndex < 0 then FCboProfile.Text:= pProfile; { typed name not yet on disk }
end;

function TLintOptionsFrame.BuiltInProfiles: TArray<string>;
begin
  Result:= nil;
  var Own: TArray<string>:= TLintConfigWriter.ListProfileNames(CfgPath);
  for var Name: string in TLintConfig.HouseProfileNames(HouseProfilesFile) do
    if not MatchText(Name, Own) then Result:= Result + [Name];
end;

procedure TLintOptionsFrame.ShowUse;
begin
  FShowingUse:= True;
  try
    FChkUse.Checked:= SameText(FCfg.ActiveProfile, FCfg.LoadedProfile);
  finally
    FShowingUse:= False;
  end;
end;

procedure TLintOptionsFrame.UseClick(Sender: TObject);
begin
  if FShowingUse then Exit;
  { A cleared box at (base) means nothing: there is no other profile to name. }
  var Name: string:= if FChkUse.Checked then FProfile else '';
  { A name typed into the box is no profile before Save writes it, and a run refuses a name that does not exist. }
  if (Name <> '') and not FCfg.UserProfileFound and not MatchText(Name, BuiltInProfiles) then
  begin
    TellUser(Format('There is no profile "%s" yet. Press Save first, then tick the box.', [Name]));
    ShowUse;
    Exit;
  end;
  if (CfgPath <> '') and (FChkUse.Checked or (FProfile <> '')) and MaySave then
    try
      TLintConfigWriter.SetActiveProfile(CfgPath, Name);
      FCfg.ActiveProfile:= Name;
      FStamp:= TSettingsStamp.Take(CfgPath, PAGE_KEYS);
      if Assigned(FOnSaved) then FOnSaved();
    except
      on E: ESettingsUnreadable do TellUser(NotSavedText(E.Message, PRESS_RELOAD));
      on E: EInOutError do TellUser(NotSavedText(E.Message, PRESS_RELOAD));
      on E: EStreamError do TellUser(NotSavedText(E.Message, PRESS_RELOAD));
    end;
  ShowUse;
end;

function TLintOptionsFrame.MaySave: Boolean;
begin
  var Why: string:= FUnread.Why;
  var Verdict: TSaveVerdict:= if Why = '' then FStamp.Judge(CfgPath, Why) else svRefuse;
  Result:= (Verdict = svWrite) or (Verdict = svAsk) and AskUser(ReplaceQuestion(Why));
  if Verdict = svRefuse then TellUser(NotSavedText(Why, PRESS_RELOAD));
end;

function TLintOptionsFrame.AskUser(const pText: string): Boolean;
begin
  Result:= IdeMessageDlg(pText, mtWarning, [mbYes, mbNo], 0, mbNo) = mrYes;
end;

procedure TLintOptionsFrame.TellUser(const pText: string);
begin
  IdeMessageDlg(pText, mtWarning, [mbOK], 0);
end;

procedure TLintOptionsFrame.ReloadProfileList;
var
  CP    : string;
  Names : TArray<string>;
  N     : string;
begin
  CP:= CfgPath;
  FCboProfile.Items.BeginUpdate;
  try
    FCboProfile.Items.Clear;
    FCboProfile.Items.Add('(base)');
    if CP <> '' then
    begin
      Names:= TLintConfigWriter.ListProfileNames(CP);
      for N in Names do
        FCboProfile.Items.Add(N);
      for N in BuiltInProfiles do
        FCboProfile.Items.Add(N);
    end;
    { Restore selection to the active profile }
    ShowProfileName(FProfile);
  finally
    FCboProfile.Items.EndUpdate;
  end;
end;

{ ============================================================
  ProfileSelected: fires when the user picks or edits the combo.
  Updates FProfile and reloads catalog + config.
  ============================================================ }

procedure TLintOptionsFrame.ProfileSelected(Sender: TObject);
var
  Sel: string;
begin
  Sel:= Trim(FCboProfile.Text);
  if SameText(Sel, '(base)') then Sel:= '';
  { Fast path: the rule catalog is static and does not change between profiles --
    only the config overlay does. When the catalog JSON is already cached, just
    reload the config and re-render from that cache; skip the (slow) re-spawn of
    "drag-lint rules --json". The Reload button still forces the full CLI path. }
  if FHasData and (FCatalogJSON <> '') then
  begin
    { OPTSAVE27: Save writes under the name in the box, so the box names the shown profile until the new one is read }
    ShowProfileName(FProfile);
    var Why: string:= ReadConfig(Sel);
    if Why <> '' then
    begin
      TellUser('The profile "' + Sel + '" cannot be shown now; the page stays as it was.' + sLineBreak + sLineBreak + Why);
      Exit;
    end;
    FProfile:= Sel;
    ShowProfileName(Sel);
    FPending.Clear;
    RenderCatalog(FCatalogJSON);
    UpdateOverridesButton;
  end
  else
  begin
    FProfile:= Sel;
    ReloadCatalogAndConfig;
  end;
end;

{ ============================================================
  Naming-convention preset combo (Task 7)
  ============================================================ }

/// <summary>Index of the 'Custom' sentinel item, always the LAST combo item.
/// Custom's numeric index is NOT fixed -- it shifts as saved presets are
/// added/removed by RebuildPresetCombo -- so every comparison against
/// "is this Custom?" must call this function rather than use a literal.
/// Returns -1 if FCboPreset is nil (naming group not rendered, e.g. filtered
/// out by search) or has no items yet.</summary>
function TLintOptionsFrame.CustomIndex: Integer;
begin
  if FCboPreset = nil then
    Result:= -1
  else
    Result:= FCboPreset.Items.Count - 1;
end;

/// <summary>True when the combo's current selection is a SAVED preset --
/// i.e. neither a built-in (Embarcadero/House, index &lt;= PRESET_HOUSE) nor
/// the Custom sentinel. Shared predicate for UpdatePresetButtons (enables
/// FBtnDeletePreset) and DeletePresetClick (guards the delete action), so
/// the two stay in sync by construction. False if FCboPreset is nil or
/// nothing is selected.</summary>
function TLintOptionsFrame.IsSavedPresetSelected: Boolean;
begin
  if FCboPreset = nil then Exit(False);
  Result:= (FCboPreset.ItemIndex > PRESET_HOUSE) and (FCboPreset.ItemIndex <> CustomIndex);
end;

/// <summary>Clears and repopulates FCboPreset: built-in bundles first
/// (Embarcadero, House), then every user-saved preset (name order as
/// returned by ReadNamingPresets, cached into FSavedPresets), then 'Custom'
/// last. Combo index 2+i maps to FSavedPresets[i]. Called once at combo
/// creation (RenderCatalog) and again after every Save/Delete so the list
/// stays in sync with disk. No-op if FCboPreset is nil.</summary>
procedure TLintOptionsFrame.RebuildPresetCombo;
var
  i: Integer;
begin
  if FCboPreset = nil then Exit;

  FSavedPresets:= ReadNamingPresets;
  FCboPreset.Items.BeginUpdate;
  try
    FCboPreset.Items.Clear;
    FCboPreset.Items.Add(PRESET_LABEL_EMBARCADERO); { PRESET_EMBARCADERO = 0 }
    FCboPreset.Items.Add(PRESET_LABEL_HOUSE);       { PRESET_HOUSE = 1 }
    for i:= 0 to High(FSavedPresets) do
      FCboPreset.Items.Add(FSavedPresets[i].Name); { saved presets start at 2 }
    FCboPreset.Items.Add(PRESET_LABEL_CUSTOM);      { always LAST -- see CustomIndex }
  finally
    FCboPreset.Items.EndUpdate;
  end;
end;

/// <summary>Enables FBtnDeletePreset only when the combo's current selection
/// is a SAVED preset (built-ins Embarcadero/House and the Custom sentinel
/// are not deletable). No-op if the buttons/combo were not rendered (naming
/// group filtered out by search).</summary>
procedure TLintOptionsFrame.UpdatePresetButtons;
begin
  if (FBtnDeletePreset = nil) or (FCboPreset = nil) then Exit;
  FBtnDeletePreset.Enabled:= IsSavedPresetSelected;
end;

/// <summary>Bulk-sets the 8 naming.* editor controls in FNamingEditors to
/// the values for AKind: a built-in bundle (PRESET_EMBARCADERO/PRESET_HOUSE)
/// or a saved preset (any combo index from 2 up to, but excluding,
/// CustomIndex -- mapped to FSavedPresets[AKind - 2]). The existing Save
/// button walk persists the new values exactly as if the user had typed
/// them by hand -- no extra "dirty" flag is needed. Sets FApplyingPreset
/// around the writes so the editors' own OnChange handler (NamingFieldChanged)
/// does not immediately flip the combo back to Custom. CustomIndex is
/// intentionally not handled here (Custom is never applied; callers must
/// not invoke ApplyPreset for it).</summary>
procedure TLintOptionsFrame.ApplyPreset(AKind: Integer);
var
  i , si: Integer;
  Ed    : TEdit;
  Vals  : array[0..7] of string;
begin
  if AKind = CustomIndex then Exit; { Custom: detection-only sentinel }
  if FNamingEditors = nil then Exit;

  if AKind <= PRESET_HOUSE then
  begin
    if AKind < PRESET_EMBARCADERO then Exit;
    for i:= 0 to High(NAMING_PRESET_PARAMS) do
      Vals[i]:= NAMING_PRESET_BUNDLES[AKind][i];
  end
  else
  begin
    si:= AKind - 2; { saved-preset index, parallel to the combo's [2..CustomIndex-1] range }
    if si > High(FSavedPresets) then Exit; { si >= 0 guaranteed: AKind > PRESET_HOUSE here }
    for i:= 0 to High(NAMING_PRESET_PARAMS) do
      Vals[i]:= FSavedPresets[si].Values[i];
  end;

  FApplyingPreset:= True;
  try
    for i:= 0 to High(NAMING_PRESET_PARAMS) do
      if FNamingEditors.TryGetValue(NAMING_PRESET_PARAMS[i], Ed) then
        Ed.Text:= Vals[i];
  finally
    FApplyingPreset:= False;
  end;
end;

/// <summary>Reads the 8 naming.* editor controls back and selects the combo
/// item whose values match exactly -- a built-in bundle first, then every
/// saved preset in FSavedPresets order -- or 'Custom' when none match. A
/// missing editor (e.g. hidden by the search filter) counts as a mismatch,
/// so a partially-rendered naming section safely falls back to Custom
/// rather than mis-detecting a preset. No-op when the naming group was not
/// rendered (FCboPreset = nil, e.g. filtered out entirely by search).</summary>
procedure TLintOptionsFrame.DetectAndSetPreset;
var
  Kind   : Integer;
  si     : Integer;
  i      : Integer;
  Ed     : TEdit;
  Matches: Boolean;
  Found  : Boolean;
begin
  if FCboPreset = nil then Exit;
  if FNamingEditors = nil then Exit;

  Found:= False;
  for Kind:= PRESET_EMBARCADERO to PRESET_HOUSE do
  begin
    Matches:= True;
    for i:= 0 to High(NAMING_PRESET_PARAMS) do
    begin
      if not FNamingEditors.TryGetValue(NAMING_PRESET_PARAMS[i], Ed) then
      begin
        Matches:= False;
        Break;
      end;
      if Ed.Text <> NAMING_PRESET_BUNDLES[Kind][i] then
      begin
        Matches:= False;
        Break;
      end;
    end;
    if Matches then
    begin
      FCboPreset.ItemIndex:= Kind;
      Found:= True;
      Break;
    end;
  end;

  if not Found then
    for si:= 0 to High(FSavedPresets) do
    begin
      Matches:= True;
      for i:= 0 to High(NAMING_PRESET_PARAMS) do
      begin
        if not FNamingEditors.TryGetValue(NAMING_PRESET_PARAMS[i], Ed) then
        begin
          Matches:= False;
          Break;
        end;
        if Ed.Text <> FSavedPresets[si].Values[i] then
        begin
          Matches:= False;
          Break;
        end;
      end;
      if Matches then
      begin
        FCboPreset.ItemIndex:= 2 + si;
        Found:= True;
        Break;
      end;
    end;

  if not Found then
    FCboPreset.ItemIndex:= CustomIndex;
end;

/// <summary>OnSelect handler for the naming preset combo. Applies the chosen
/// bundle or saved preset; picking Custom leaves the current values
/// untouched, matching the brief's "selecting it does nothing" contract.
/// Also refreshes the Delete button's enabled state for the new selection.</summary>
procedure TLintOptionsFrame.PresetSelected(Sender: TObject);
begin
  if FCboPreset = nil then Exit;
  if FCboPreset.ItemIndex <> CustomIndex then
    ApplyPreset(FCboPreset.ItemIndex); { Custom: no-op by design }
  MarkDirty;
  UpdatePresetButtons;
end;

/// <summary>OnChange handler wired to every naming.* editor. A manual edit
/// flips the combo to Custom (or re-detects a saved-preset match) without
/// reapplying a bundle. Guarded by FApplyingPreset so ApplyPreset's own
/// bulk-set does not immediately re-detect and fight itself -- ApplyPreset
/// already set the exact values for its bundle, so re-running detection
/// there would be redundant, not wrong, but the guard keeps the two code
/// paths cleanly separated and avoids the two firing recursively into each
/// other.</summary>
procedure TLintOptionsFrame.NamingFieldChanged(Sender: TObject);
begin
  MarkDirty;
  if FApplyingPreset then Exit;
  DetectAndSetPreset;
  UpdatePresetButtons;
end;

/// <summary>OnClick handler for "Save as...". Prompts for a name, rejects an
/// empty name or one colliding with a built-in/Custom label, then writes the
/// current 8 editor values as a named preset (WriteNamingPreset), refreshes
/// the combo (RebuildPresetCombo, which also re-reads FSavedPresets from
/// disk), and selects the newly-saved entry.</summary>
procedure TLintOptionsFrame.SavePresetClick(Sender: TObject);
var
  Nm: string;
  P : TNamingPreset;
  k : Integer;
  Ed: TEdit;
begin
  if (FCboPreset = nil) or (FNamingEditors = nil) or not MaySave then Exit;

  Nm:= '';
  if not IdeInputQuery('Save naming preset', 'Preset name:', Nm) then Exit;
  Nm:= Trim(Nm);
  if Nm = '' then Exit;

  if SameText(Nm, PRESET_LABEL_CUSTOM) or SameText(Nm, PRESET_LABEL_EMBARCADERO)
    or SameText(Nm, PRESET_LABEL_HOUSE) then
  begin
    IdeShowMessage('That name is reserved for a built-in preset.');
    Exit;
  end;

  P.Name:= Nm;
  for k:= 0 to 7 do
  begin
    if FNamingEditors.TryGetValue(NAMING_PRESET_PARAMS[k], Ed) then
      P.Values[k]:= Ed.Text
    else
      P.Values[k]:= '';
  end;
  if not MaySave then Exit; { again: the name box can have been open for long }
  WriteNamingPreset(P);
  FStamp:= TSettingsStamp.Take(CfgPath, PAGE_KEYS);

  RebuildPresetCombo;
  FCboPreset.ItemIndex:= FCboPreset.Items.IndexOf(Nm);
  UpdatePresetButtons;
end;

/// <summary>OnClick handler for "Delete". A no-op unless the combo's current
/// selection is a saved preset (built-ins and Custom are excluded, mirroring
/// FBtnDeletePreset.Enabled). Confirms via MessageDlg, then deletes
/// (DeleteNamingPreset), refreshes the combo, and falls back to Custom since
/// the just-deleted selection no longer exists.</summary>
procedure TLintOptionsFrame.DeletePresetClick(Sender: TObject);
var
  Nm: string;
begin
  if FCboPreset = nil then Exit;
  if FCboPreset.ItemIndex < 0 then Exit;
  if not IsSavedPresetSelected then Exit; { built-ins + Custom are not deletable }

  Nm:= FCboPreset.Items[FCboPreset.ItemIndex];
  if IdeMessageDlg(Format('Delete saved preset "%s"?', [Nm]), mtConfirmation,
    [mbYes, mbNo], 0) <> mrYes then Exit;

  if not MaySave then Exit;
  DeleteNamingPreset(Nm);
  FStamp:= TSettingsStamp.Take(CfgPath, PAGE_KEYS);
  RebuildPresetCombo;
  FCboPreset.ItemIndex:= CustomIndex;
  UpdatePresetButtons;
end;

{ ============================================================
  Button handlers
  ============================================================ }

procedure TLintOptionsFrame.BtnReloadClick(Sender: TObject);
begin
  if (DecideUnsaved(FDirty, FHasData, upInteractive) = uaAsk) and (IdeMessageDlg('Discard the unsaved changes and reload?',
       mtConfirmation, [mbYes, mbNo], 0) <> mrYes) then Exit;
  ReloadCatalogAndConfig;
end;

procedure TLintOptionsFrame.MarkDirty;
begin
  if not FHasData then Exit;
  FDirty:= True;
  UpdateCountsLabel;
end;

procedure TLintOptionsFrame.ControlChanged(Sender: TObject);
begin
  MarkDirty;
end;

procedure TLintOptionsFrame.BtnSaveClick(Sender: TObject);
begin
  Save;
end;

{ ============================================================
  CreateEmbeddedLintOptions -- dock-tab factory (Task 3 calls this)
  ============================================================ }

/// <summary>Creates TLintOptionsFrame owned by AOwner and parented into
/// AParent. Mirrors the CreateEmbeddedXxx pattern used by other dock tabs.</summary>
procedure CreateEmbeddedLintOptions(AOwner: TComponent; AParent: TWinControl; const AOnSaved: TProc);
var
  Frame: TLintOptionsFrame;
begin
  Frame:= TLintOptionsFrame.CreatePage(AOwner, AParent, HostPPI(AParent));
  EmbedForm(Frame, AParent);
  Frame.OnSaved:= AOnSaved;
  Frame.ReloadCatalogAndConfig;    { load the catalog on open (graceful on failure) }
end;

end.
