unit DragLint.Plugin.LintOptionsFrame;

{ TLintOptionsFrame: the Lint rules page (dock tab of the IDE, settings page of DL Console): the rules of the active project, their
  auto-fix and their parameters, from "drag-lint rules --json" and the project's drag-lint-lint.json.

  - All controls are built in the constructor (no .dfm). No ToolsAPI: GetActiveProjDir asks DLHostContext (R18).
  - OPTIONS311 (2.11): ONE list. TRuleListModel holds rules, search and unsaved changes, TRuleListBox shows them (virtual, owner
    drawn), TRuleDetails shows and edits the picked rule. Before, each rule was a check box of its own (about 1500 controls).
  - Save writes the difference to the settings that were read; without a difference it writes nothing, so the file keeps its bytes.
  - The naming preset row (Embarcadero (A...) / House (p...) / saved ones / Custom) sets the 8 prefix / casing values of
    NAMING_PRESET_PARAMS in the model. Custom is shown when the values match no preset; picking it changes nothing. }

interface

uses
  System.Classes
  , System.SysUtils { TProc }
  , Winapi.Messages
  , Vcl.Controls
  , Vcl.Forms
  , Vcl.ExtCtrls
  , Vcl.StdCtrls
  , Vcl.Buttons
  , DRagLint.Lint.Config
  , DragLint.Plugin.CliAsync
  , DragLint.Plugin.SettingsStamp
  , DragLint.Plugin.UnreadStrip
  , DragLint.Plugin.RuleListModel
  , DragLint.Plugin.RuleList
  , DragLint.Plugin.RuleDetails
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
  TLintOptionsFrame = class(TForm)
  private
    FOnSaved: TProc;
    { row 1: the profile and the buttons }
    FPanelTop    : TPanel;
    FCboProfile  : TComboBox;
    FChkUse      : TCheckBox;     { the shown profile is the one every run of the project uses }
    FShowingUse  : Boolean;       { FChkUse is being set by the page, not by the user }
    FBtnOverrides: TButton;       { B44: opens the rule_overrides list }
    FBtnReload   : TButton;  // dl:ok field-written-never-read@ceee -- the page tests press it by this name
    FBtnCancel   : TButton;
    FBtnSave     : TButton;
    { row 2: the search }
    FPanelSearch   : TPanel;
    FLblSearchIcon : TLabel;      { magnifier glyph (Segoe MDL2 Assets) }
    FEdtSearch     : TEdit;
    FBtnSearchClear: TSpeedButton;
    FLblHits       : TLabel;
    { row 3: the buttons that act on the shown rules, and the counts }
    FPanelRules : TPanel;
    FBtnAll     : TButton;
    FBtnDefault : TButton;
    FBtnNone    : TButton;
    FChkChanged : TCheckBox;
    FLblCounts  : TLabel;
    { the list and the picked rule }
    FBody    : TPanel;
    FList    : TRuleListBox;
    FSplitter: TSplitter;
    FDetails : TRuleDetails;
    FLblError: TLabel;            { instead of them when the catalog did not load }
    FModel   : TRuleListModel;
    { catalog + config state }
    FCatalogJSON: string;         { last successful raw JSON from "rules --json" }
    FRun        : TCliRunSlot;    { the "rules --json" in flight }
    FHasData    : Boolean;        { True while the rules are on the page }
    FProfile    : string;         { active profile name; '' = base config }
    FCfg        : TLintConfig;    { active config (base or profile-merged) }
    FStamp      : TSettingsStamp; { OPTSAVE27: the file FCfg and the shown rules came from; Save asks it }
    FUnread     : TUnreadStrip;   { LOCK28: visible while the settings file could not be read }
    { naming presets }
    FCboPreset      : TComboBox;
    FBtnDeletePreset: TButton;
    FSavedPresets   : TArray<TNamingPreset>; { the combo's range [2..CustomIndex-1]; refreshed by RebuildPresetCombo }
    procedure BuildControls;
    procedure BuildTopRow;
    procedure BuildSearchRow;
    procedure BuildRulesRow;
    procedure BuildBody;
    procedure BuildPresetRow;
    function  NewRow(pRows: TWinControl): TPanel;
    function  NewButton(pRow: TWinControl; const pTexts: array of string; pClick: TNotifyEvent): TButton;
    procedure CMFontChanged(var pMessage: TMessage); message CM_FONTCHANGED;
    procedure RowResize(Sender: TObject);
    procedure SearchResize(Sender: TObject);
    procedure BodyResize(Sender: TObject);
    procedure BtnReloadClick(Sender: TObject);
    procedure BtnCancelClick(Sender: TObject);
    procedure BtnSaveClick  (Sender: TObject);
    procedure AllClick      (Sender: TObject);
    procedure DefaultClick  (Sender: TObject);
    procedure NoneClick     (Sender: TObject);
    procedure OpenAllClick  (Sender: TObject);
    procedure CloseAllClick (Sender: TObject);
    procedure ProfileSelected(Sender: TObject);
    procedure SearchChanged (Sender: TObject);
    procedure SearchKeyDown (Sender: TObject; var pKey: Word; pShift: TShiftState);
    procedure SearchKeyPress(Sender: TObject; var pKey: Char);
    procedure SearchClearClick(Sender: TObject);
    procedure ListTyped     (Sender: TObject; var pKey: Char);
    procedure ListPicked    (Sender: TObject);
    procedure ListEdited    (Sender: TObject);
    procedure FieldEdited   (Sender: TObject);
    procedure OverridesClick(Sender: TObject);
    procedure UpdateOverridesButton;
    procedure ShowOverridesDialog;
    procedure ShowCatalog(AExitCode: Integer; const AOutput: string);
    { FCfg is new: its states into the list }
    procedure ShowConfig(pKeepEdits: Boolean);
    { the rules that fit the search and the "changed" box }
    procedure ShowRules(pToFirst: Boolean);
    { counts, captions and the unsaved mark }
    procedure ShowCounts;
    { naming preset helpers }
    procedure PresetSelected   (Sender: TObject);
    procedure ApplyPreset      (AKind: Integer);
    procedure DetectAndSetPreset;
    procedure RebuildPresetCombo;
    procedure UpdatePresetButtons;
    procedure SavePresetClick  (Sender: TObject);
    procedure DeletePresetClick(Sender: TObject);
    function  PresetOnPage: TNamingPreset;
    function  CustomIndex: Integer;
    function  IsSavedPresetSelected: Boolean;
    { helpers }
    function  CfgPath: string;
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
    constructor Create(AOwner: TComponent); override;
    /// <summary>As Create, for a host and a resolution.</summary>
    /// <param name="AOwner">The owner; may be nil.</param>
    /// <param name="pHost">The control it will be embedded in; nil for a window of its own.</param>
    /// <param name="pPPI">Pixels per inch to lay out for; 0 = the screen's.</param>
    constructor CreatePage(AOwner: TComponent; pHost: TWinControl; pPPI: Integer = 0);
    /// <summary>Drops unsaved changes and logs that; never asks or saves, as the IDE frees the page while it closes.</summary>
    destructor Destroy; override;
    /// <summary>Loads the active project's drag-lint-lint.json, then runs "drag-lint rules --json" off the main thread; the rules
    /// are shown when the answer arrives.</summary>
    /// <remarks>
    /// Returns at once (IDE-MAINTHREAD-CLI). A newer call supersedes the
    /// run; freeing the frame abandons it. Unsaved changes are dropped when the answer arrives.
    /// </remarks>
    procedure ReloadCatalogAndConfig;
    /// <summary>Writes the unsaved changes to the active project's drag-lint-lint.json, into the profile the box names.</summary>
    /// <remarks>Without a change and with the shown profile in the box nothing is written: the file keeps its bytes. A change of the
    /// file by another program is asked about or refused (TSettingsStamp).</remarks>
    procedure Save;
    /// <summary>Is there a change that is not saved?</summary>
    function Dirty: Boolean;
    /// <summary>Back to the saved settings, as the Cancel button.</summary>
    procedure DropEdits;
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
  , System.Generics.Collections
  , Winapi.Windows
  , Vcl.Menus
  , Vcl.Dialogs
  , Vcl.Graphics
  , DragLint.Plugin.HostContext { R18: GetActiveProjDir }
  , DragLint.Plugin.Settings
  , DragLint.Plugin.UnsavedPolicy
  , DRagLint.Lint.ConfigWriter
  , DragLint.Plugin.ExeResolver
  , DragLint.Plugin.PlugUiCore  { OverridesButtonCaption, RuleOverrideCaption }
  , DRagLint.Core.JsonFile    { WriteJsonFileAtomic -- pretty, no BOM, atomic }
  , DragLint.Plugin.ThemeHook
  , DragLint.Plugin.WindowFit // dl:unit DragLint.Plugin.WindowFit accepted -- the measures of every window built in code
  , DragLint.Plugin.Dialogs
  ;

const
  { the Windows icon font the search box draws its magnifier and clear glyphs with (not text) }
  ICON_GLYPH_FONT = 'Segoe MDL2 Assets';
  RULES_CATALOG_STALL_MS = 15000;
  { pixels at 96 dpi }
  ROW_H   = 24;   { a button, box or edit of the rows above the list }
  ROW_PAD = 8;    { room above and below its text }
  EDGE    = 4;    { around and between them }
  BTN_W   = 60;
  { Combo of the naming presets: these two, the saved ones by name, Custom always last (CustomIndex). }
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

  { Param names in the same order as the bundle columns above. }
  NAMING_PRESET_PARAMS: array[0..7] of string = (
    'param_prefix', 'field_prefix', 'class_prefix', 'exception_prefix',
    'interface_prefix', 'pointer_prefix', 'method_case', 'local_case'
  );

function ResolveExe: string;
begin
  Result:= EngineExeOrEmpty;
end;

{ The folder "rules" of that engine; '' without an engine. }
function RulesDir: string;
begin
  Result:= if ResolveExe = '' then '' else ExtractFilePath(ResolveExe) + 'rules';
end;

{ The built-in profiles of that engine; '' without an engine. }
function HouseProfilesFile: string;
begin
  Result:= if RulesDir = '' then '' else TPath.Combine(RulesDir, HOUSE_PROFILES_FILE);
end;

{ The active project's folder, from the host: IDE or DL Console. }
function GetActiveProjDir: string;
begin
  Result:= DLHostContext.ActiveProjectDir;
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
    if FFrame.FHasData then FFrame.ShowConfig(True);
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

{ ---- search ---- }

procedure TLintOptionsFrame.SearchChanged(Sender: TObject);
begin
  FBtnSearchClear.Visible:= FEdtSearch.Text <> '';
  ShowRules(FEdtSearch.Text <> '');
end;

procedure TLintOptionsFrame.SearchClearClick(Sender: TObject);
begin
  FEdtSearch.Clear;
  if FEdtSearch.CanFocus then FEdtSearch.SetFocus;
end;

procedure TLintOptionsFrame.SearchKeyDown(Sender: TObject; var pKey: Word; pShift: TShiftState);
begin
  case pKey of
    VK_ESCAPE: FEdtSearch.Clear;
    VK_DOWN, VK_RETURN: if FList.CanFocus then FList.SetFocus;
  else Exit;
  end;
  pKey:= 0;
end;

{ Escape and Enter are done in SearchKeyDown; the edit box would beep for them. }
procedure TLintOptionsFrame.SearchKeyPress(Sender: TObject; var pKey: Char);
begin
  if (pKey = #13) or (pKey = #27) then pKey:= #0;
end;

{ A letter typed in the list goes on in the search field. }
procedure TLintOptionsFrame.ListTyped(Sender: TObject; var pKey: Char);
begin
  if pKey = #27 then
  begin
    FEdtSearch.Clear;
    Exit;
  end;
  if not FEdtSearch.CanFocus then Exit;
  FEdtSearch.SetFocus;
  var Text: string:= FEdtSearch.Text;
  FEdtSearch.Text:= if pKey = #8 then Copy(Text, 1, Length(Text) - 1) else Text + pKey;
  FEdtSearch.SelStart:= Length(Text) + 1;
end;

{ ---- the list ---- }

procedure TLintOptionsFrame.ShowRules(pToFirst: Boolean);
begin
  if not FHasData then Exit;
  FModel.Filter(FEdtSearch.Text, FChkChanged.Checked);
  FList.ShowRows(pToFirst);
  ShowCounts;
end;

procedure TLintOptionsFrame.ShowConfig(pKeepEdits: Boolean);
begin
  FModel.ShowConfig(FCfg, pKeepEdits);
  DetectAndSetPreset;
  ShowRules(False);
  FDetails.RefreshFields;
end;

procedure TLintOptionsFrame.ShowCounts;
begin
  if not FHasData then Exit;
  var Shown: string:= if FModel.Filtered then FModel.ShownCount.ToString + ' shown' else 'all';
  FBtnAll.Caption    := 'Check ' + Shown;
  FBtnNone.Caption   := 'Clear ' + Shown;
  FBtnDefault.Caption:= if FModel.Filtered then 'Default for ' + Shown else 'Default only';
  FLblHits.Caption:= if FModel.ShownCount = 0 then 'nothing found'
    else if not FModel.Filtered then ''
    else if FModel.ExactCount = FModel.ShownCount then Format('%d found', [FModel.ShownCount])
    else Format('%d found, %d of them exact', [FModel.ShownCount, FModel.ExactCount]);
  FLblCounts.Caption:= Format(if FProfile = '' then '%d of %d on, %d changed by you' else '%d of %d on, %d differ from the default',
    [FModel.OnCount, Length(FModel.Rules), FModel.ChangedCount]) + (if Dirty then ' (unsaved)' else '');
  FBtnSave.Caption   := if Dirty then 'Save *' else 'Save';
  FBtnSave.Font.Style:= if Dirty then [fsBold] else [];
  FBtnCancel.Enabled := Dirty;
end;

procedure TLintOptionsFrame.ListPicked(Sender: TObject);
begin
  FDetails.ShowRow(FList.Picked);
end;

procedure TLintOptionsFrame.ListEdited(Sender: TObject);
begin
  if FList.Picked.Rule < 0 then FDetails.ShowRow(FList.Picked); { the count of the group }
  ShowCounts;
end;

procedure TLintOptionsFrame.FieldEdited(Sender: TObject);
begin
  DetectAndSetPreset;
  FList.Invalidate;
  ShowCounts;
end;

procedure TLintOptionsFrame.AllClick(Sender: TObject);
begin
  FModel.SetShown(True);
  FList.Invalidate;
  ListEdited(Sender);
end;

procedure TLintOptionsFrame.NoneClick(Sender: TObject);
begin
  FModel.SetShown(False);
  FList.Invalidate;
  ListEdited(Sender);
end;

procedure TLintOptionsFrame.DefaultClick(Sender: TObject);
begin
  FModel.DefaultShown;
  FList.Invalidate;
  ListEdited(Sender);
end;

procedure TLintOptionsFrame.OpenAllClick(Sender: TObject);
begin
  FList.FoldAll(False);
end;

procedure TLintOptionsFrame.CloseAllClick(Sender: TObject);
begin
  FList.FoldAll(True);
end;

function TLintOptionsFrame.Dirty: Boolean;
begin
  Result:= FHasData and FModel.Dirty;
end;

{ ---- controls ---- }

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
  FRun  := TCliRunSlot.Create;
  FModel:= TRuleListModel.Create;
  FCfg  := TLintConfig.Load('', '');  { default no-op config }
  BuildControls;
  ThemeForm(Self, TLintOptionsFrame);
end;

destructor TLintOptionsFrame.Destroy;
begin
  { N5 (1.51.2): the dock frame is destroyed while the IDE tears down. 1.51.1 asked
    and saved here; the dialog came late and Save hit freed IDE services (5-6 error
    boxes). At teardown: no UI, no save -- discard and log one line. }
  if (FModel <> nil) and (DecideUnsaved(Dirty, FHasData, upTeardown) = uaDiscard) then
    OutputDebugString(PChar(UnsavedDiscardLogLine('Lint Options')));  // dl:ok outputdebugstring@7c48 -- teardown cannot prompt or write files; the debugger channel is the only safe sink
  FRun.Free;  { abandons the run in flight: its answer never reaches a dead frame }
  inherited;
  FModel.Free; { after the list and the details, which show it }
end;

procedure TLintOptionsFrame.BuildControls;
const
  FRAME_W = 500;
  FRAME_H = 600;
begin
  Width := ScaleValue(FRAME_W);
  Height:= ScaleValue(FRAME_H);
  { alTop stacks by Top: each new row goes below the ones that are there }
  BuildTopRow;
  FUnread:= TUnreadStrip.CreateIn(Self, TryAgainClick);
  BuildSearchRow;
  BuildRulesRow;
  BuildBody;
  FLblCounts.Caption:= 'Not loaded';
end;

function TLintOptionsFrame.NewRow(pRows: TWinControl): TPanel;
begin
  Result:= TPanel.Create(Self);
  Result.BevelOuter := bvNone;
  Result.ShowCaption:= False;
  Result.Width      := pRows.ClientWidth;
  Result.Height     := FitHeight(Self, ROW_H, ROW_PAD) + 2 * ScaleValue(EDGE);
  Result.Top        := pRows.Height;
  Result.Align      := alTop;
  Result.Parent     := pRows;
end;

{ A button as wide as its widest text. }
function TLintOptionsFrame.NewButton(pRow: TWinControl; const pTexts: array of string; pClick: TNotifyEvent): TButton;
begin
  Result:= TButton.Create(Self);
  Result.Parent := pRow;
  Result.Caption:= pTexts[0];
  Result.SetBounds(0, 0, FitWidth(Result, pTexts, BTN_W, BUTTON_EXTRA), FitHeight(Self, ROW_H, ROW_PAD));
  Result.OnClick:= pClick;
end;

{ A label that was built at another resolution keeps a size that was scaled twice. }
procedure FitLabel(pLabel: TLabel);
begin
  pLabel.SetBounds(pLabel.Left, pLabel.Top, WidestText(pLabel.Font, [pLabel.Caption]), LineHeight(pLabel.Font));
end;

{ The controls of a row one after the other; what does not fit goes into the next line, and the row grows. }
procedure TLintOptionsFrame.RowResize(Sender: TObject);
begin
  var Row: TPanel:= TPanel(Sender);
  var Gap: Integer:= ScaleValue(EDGE);
  var LineH: Integer:= FitHeight(Self, ROW_H, ROW_PAD);
  var X: Integer:= Gap;
  var Y: Integer:= Gap;
  for var I: Integer:= 0 to Row.ControlCount - 1 do
  begin
    var Item: TControl:= Row.Controls[I];
    { the font can have changed since the last time }
    if Item is TCheckBox then
      Item.SetBounds(X, Y, FitWidth(Item, [TCheckBox(Item).Caption], 0, CHECK_EXTRA), LineH)
    else if Item is TLabel then FitLabel(TLabel(Item));
    if (X > Gap) and (X + Item.Width + Gap > Row.ClientWidth) then
    begin
      X:= Gap;
      Inc(Y, LineH + Gap);
    end;
    { a combo box takes the height of its new font only later: never above the row }
    Item.SetBounds(X, Y + Max(0, LineH - Item.Height) div 2, Item.Width, Item.Height);
    Inc(X, Item.Width + 2 * Gap);
  end;
  if Row.Height <> Y + LineH + Gap then Row.Height:= Y + LineH + Gap;
end;

procedure TLintOptionsFrame.BuildTopRow;
const
  COMBO_W = 110;
  MANY    = 999;  { overrides: the button is measured with it }
begin
  FPanelTop:= NewRow(Self);
  var LblProfile: TLabel:= TLabel.Create(Self);
  LblProfile.Caption:= 'Profile:';
  LblProfile.Layout := tlCenter;
  { controls without a window come first in Controls, whatever the order: a label only at the start of a row }
  LblProfile.Parent := FPanelTop;
  FCboProfile:= TComboBox.Create(Self);
  FCboProfile.Parent  := FPanelTop;
  FCboProfile.Style   := csDropDown;   { editable: Save writes under a new name }
  FCboProfile.Width   := ScaleValue(COMBO_W);
  FCboProfile.OnSelect:= ProfileSelected;
  FCboProfile.Items.Add(BASE_NAME);
  FCboProfile.ItemIndex:= 0;
  FChkUse:= TCheckBox.Create(Self);
  FChkUse.Parent  := FPanelTop;
  FChkUse.Caption := 'Use';
  FChkUse.Width   := FitWidth(FChkUse, [FChkUse.Caption], 0, CHECK_EXTRA);
  FChkUse.Hint    := 'Every lint run of this project, the marks in the editor included, uses the profile shown. Written at once.';
  FChkUse.ShowHint:= True;
  FChkUse.OnClick := UseClick;
  FBtnOverrides:= NewButton(FPanelTop, [OverridesButtonCaption(0), OverridesButtonCaption(MANY)], OverridesClick);
  FBtnOverrides.Hint    := 'Rules switched off by Disable Rule... in the project config; revert one to run it again';
  FBtnOverrides.ShowHint:= True;
  FBtnReload:= NewButton(FPanelTop, ['Reload'], BtnReloadClick);
  FBtnCancel:= NewButton(FPanelTop, ['Cancel'], BtnCancelClick);
  FBtnCancel.Hint    := 'Back to the saved settings: drops every change that is not saved';
  FBtnCancel.ShowHint:= True;
  FBtnCancel.Enabled := False;
  FBtnSave:= NewButton(FPanelTop, ['Save', 'Save *  '], BtnSaveClick);
  FPanelTop.OnResize:= RowResize;
  RowResize(FPanelTop);
end;

procedure TLintOptionsFrame.BuildSearchRow;
const
  DESIGN_PPI      = 96;
  POINTS_PER_INCH = 72;
  GLYPH_SEARCH = $E721;  { Segoe MDL2 Assets, as numbers: the source stays 7-bit ASCII }
  GLYPH_CANCEL = $E711;
  ICON_PT      = 10;
  CLEAR_PT     = 9;
begin
  FPanelSearch:= NewRow(Self);
  FLblSearchIcon:= TLabel.Create(Self);
  FLblSearchIcon.Parent     := FPanelSearch;
  FLblSearchIcon.Font.Name  := ICON_GLYPH_FONT;  // theme-ok: an icon glyph font, not text -- REVIEWED 2026-12-23 IDETHEME25
  FLblSearchIcon.Font.Height:= -MulDiv(ICON_PT, ScaleValue(DESIGN_PPI), POINTS_PER_INCH);  // theme-ok: size of the icon font above -- REVIEWED 2026-12-23 IDETHEME25
  FLblSearchIcon.Caption    := WideChar(GLYPH_SEARCH);
  FLblHits:= TLabel.Create(Self);
  FLblHits.Parent:= FPanelSearch;
  FLblHits.Layout:= tlCenter;
  FEdtSearch:= TEdit.Create(Self);
  FEdtSearch.Parent    := FPanelSearch;
  FEdtSearch.TextHint  := 'Search a rule by name or title, for example: string free';
  FEdtSearch.Hint      := 'Parts between blanks are found in this order; Down goes to the list, Esc clears';
  FEdtSearch.ShowHint  := True;
  FEdtSearch.OnChange  := SearchChanged;
  FEdtSearch.OnKeyDown := SearchKeyDown;
  FEdtSearch.OnKeyPress:= SearchKeyPress;
  FBtnSearchClear:= TSpeedButton.Create(Self);
  FBtnSearchClear.Parent     := FPanelSearch;
  FBtnSearchClear.Flat       := True;
  FBtnSearchClear.Font.Name  := ICON_GLYPH_FONT;  // theme-ok: an icon glyph font, not text -- REVIEWED 2026-12-23 IDETHEME25
  FBtnSearchClear.Font.Height:= -MulDiv(CLEAR_PT, ScaleValue(DESIGN_PPI), POINTS_PER_INCH);  // theme-ok: size of the icon font above -- REVIEWED 2026-12-23 IDETHEME25
  FBtnSearchClear.Caption    := WideChar(GLYPH_CANCEL);
  FBtnSearchClear.Hint       := 'Clear the search';
  FBtnSearchClear.ShowHint   := True;
  FBtnSearchClear.Visible    := False;
  FBtnSearchClear.OnClick    := SearchClearClick;
  FPanelSearch.OnResize:= SearchResize;
  SearchResize(FPanelSearch);
end;

procedure TLintOptionsFrame.SearchResize(Sender: TObject);
const
  MANY = '999 found, 999 of them exact';
  GAPS = 4; { between the icon, the field, its button and the number of hits }
begin
  var Gap: Integer:= ScaleValue(EDGE);
  var H: Integer:= FitHeight(Self, ROW_H, ROW_PAD);
  var HitsW: Integer:= WidestText(Font, [MANY]);
  FitLabel(FLblSearchIcon);
  FitLabel(FLblHits);
  FLblSearchIcon.SetBounds(2 * Gap, Gap + (H - FLblSearchIcon.Height) div 2, FLblSearchIcon.Width, FLblSearchIcon.Height);
  var Left: Integer:= FLblSearchIcon.Left + FLblSearchIcon.Width + 2 * Gap;
  FEdtSearch.SetBounds(Left, Gap, Max(H, FPanelSearch.ClientWidth - Left - H - HitsW - GAPS * Gap), H);
  FBtnSearchClear.SetBounds(FEdtSearch.Left + FEdtSearch.Width + Gap div 2, Gap, H, H);
  FLblHits.SetBounds(FBtnSearchClear.Left + H + Gap, Gap + (H - FLblHits.Height) div 2, FLblHits.Width, FLblHits.Height);
  if FPanelSearch.Height <> H + 2 * Gap then FPanelSearch.Height:= H + 2 * Gap;
end;

{ The font of the window comes after the rows were placed. }
procedure TLintOptionsFrame.CMFontChanged(var pMessage: TMessage);
begin
  inherited;
  if FList = nil then Exit;
  RowResize(FPanelTop);
  SearchResize(FPanelSearch);
  RowResize(FPanelRules);
end;

procedure TLintOptionsFrame.BuildRulesRow;
begin
  FPanelRules:= NewRow(Self);
  FBtnAll    := NewButton(FPanelRules, ['Check all', 'Check 999 shown'], AllClick);
  FBtnDefault:= NewButton(FPanelRules, ['Default only', 'Default for 999 shown'], DefaultClick);
  FBtnNone   := NewButton(FPanelRules, ['Clear all', 'Clear 999 shown'], NoneClick);
  FChkChanged:= TCheckBox.Create(Self);
  FChkChanged.Parent  := FPanelRules;
  FChkChanged.Caption := 'Only changed ones';
  FChkChanged.Width   := FitWidth(FChkChanged, [FChkChanged.Caption], 0, CHECK_EXTRA);
  FChkChanged.Hint    := 'Shows the rules that differ from the default';
  FChkChanged.ShowHint:= True;
  FChkChanged.OnClick := SearchChanged;
  FPanelRules.OnResize:= RowResize;
  RowResize(FPanelRules);

  var Counts: TPanel:= NewRow(Self);
  Counts.Height:= LineHeight(Font) + 2 * ScaleValue(EDGE);
  FLblCounts:= TLabel.Create(Self);
  FLblCounts.Parent  := Counts;
  FLblCounts.AutoSize:= False;  { as wide as the row: never cut after a change of the resolution }
  FLblCounts.Layout  := tlCenter;
  FLblCounts.AlignWithMargins:= True;
  FLblCounts.Margins.SetBounds(2 * ScaleValue(EDGE), 0, 0, 0);
  FLblCounts.Align   := alClient;
end;

procedure TLintOptionsFrame.BuildBody;
begin
  FBody:= TPanel.Create(Self);
  FBody.Parent     := Self;
  FBody.Align      := alClient;
  FBody.BevelOuter := bvNone;
  FBody.ShowCaption:= False;
  FDetails:= TRuleDetails.CreateFor(Self, FModel);
  FDetails.Parent  := FBody;
  FDetails.OnEdited:= FieldEdited;
  FSplitter:= TSplitter.Create(Self);
  FSplitter.Parent:= FBody;
  FList:= TRuleListBox.CreateFor(Self, FModel);
  FList.Parent  := FBody;
  FList.Align   := alClient;
  FList.OnPicked:= ListPicked;
  FList.OnEdited:= ListEdited;
  FList.OnTyped := ListTyped;
  FList.PopupMenu:= TPopupMenu.Create(Self);
  FList.PopupMenu.Items.Add(NewItem('&Open all groups', 0, False, True, OpenAllClick, 0, ''));
  FList.PopupMenu.Items.Add(NewItem('&Close all groups', 0, False, True, CloseAllClick, 0, ''));
  FLblError:= TLabel.Create(Self);
  FLblError.Parent  := FBody;
  FLblError.Align   := alClient;
  FLblError.WordWrap:= True;
  FLblError.Visible := False;
  FLblError.AlignWithMargins:= True;
  FDetails.ShowRow(FList.Picked); { builds its controls, for the theme }
  BuildPresetRow;
  FBody.OnResize:= BodyResize;
end;

{ A wide page has the picked rule beside the list, a narrow one below it. }
procedure TLintOptionsFrame.BodyResize(Sender: TObject);
const
  WIDE_96 = 760;
  SIDE_PERCENT  = 42;
  BELOW_PERCENT = 45;
  WHOLE = 100;
begin
  var Wide: Boolean:= FBody.ClientWidth >= ScaleValue(WIDE_96);
  var Place: TAlign:= if Wide then alRight else alBottom;
  if FDetails.Align = Place then Exit; { the user may have moved the splitter }
  FBody.DisableAlign;
  try
    FDetails.Align := Place;
    FSplitter.Align:= Place;
    if Wide then
    begin
      FDetails.Width:= FBody.ClientWidth * SIDE_PERCENT div WHOLE;
      FDetails.Left := FBody.ClientWidth;
      FSplitter.Width:= ScaleValue(EDGE);
      FSplitter.Left := FDetails.Left - 1;
    end
    else
    begin
      FDetails.Height:= FBody.ClientHeight * BELOW_PERCENT div WHOLE;
      FDetails.Top   := FBody.ClientHeight;
      FSplitter.Height:= ScaleValue(EDGE);
      FSplitter.Top   := FDetails.Top - 1;
    end;
  finally
    FBody.EnableAlign;
  end;
end;

procedure TLintOptionsFrame.BuildPresetRow;
const
  LIST_W = 100;
begin
  var Row: TPanel:= NewRow(FDetails.Fields);
  var Lbl: TLabel:= TLabel.Create(Self);
  Lbl.Caption:= 'Naming preset:';
  Lbl.Parent := Row;
  FCboPreset:= TComboBox.Create(Self);
  FCboPreset.Parent  := Row;
  FCboPreset.Style   := csDropDownList;
  FCboPreset.Width   := FitWidth(FCboPreset, [PRESET_LABEL_EMBARCADERO, PRESET_LABEL_HOUSE, PRESET_LABEL_CUSTOM], LIST_W, COMBO_EXTRA);
  FCboPreset.OnSelect:= PresetSelected;
  NewButton(Row, ['Save as...'], SavePresetClick);
  FBtnDeletePreset:= NewButton(Row, ['Delete'], DeletePresetClick);
  Row.OnResize:= RowResize;
  Row.Visible := False;
  Row.Align   := alBottom;
  FDetails.Extra:= Row;
end;

{ ---- load ---- }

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
  var Problem: string:= '';
  if AExitCode <> 0 then
    Problem:= Format('drag-lint rules --json failed (exit %d). Ensure the exe path is set in Settings.', [AExitCode])
  else if (AOutput <> FCatalogJSON) and (FModel.LoadCatalog(AOutput) = 0) then
    Problem:= 'No rules returned by drag-lint rules --json.';
  FHasData:= Problem = ''; { without rules on the page there is nothing that Save could write }
  FLblError.Caption:= Problem;
  FLblError.Visible:= Problem <> '';
  FList.Visible    := Problem = '';
  FDetails.Visible := Problem = '';
  if Problem <> '' then
  begin
    FCatalogJSON:= '';
    FLblCounts.Caption:= 'Load failed.';
    Exit;
  end;
  FCatalogJSON:= AOutput;
  FDetails.UseRulesDir(RulesDir);
  { Load the active config (base or profile-merged) again: the profile can have changed while the catalog was on its way. }
  ShowReadState(ReadConfig(FProfile));
  if FUnread.Why <> '' then Exit;
  RebuildPresetCombo;
  ShowConfig(False);
  UpdateOverridesButton;
  ReloadProfileList;  { refresh combo after successful load }
end;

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
begin
  if not FHasData and (FUnread.Why = '') then
  begin
    TellUser(NotSavedText('The rules are not loaded.', PRESS_RELOAD));
    Exit;
  end;
  var Target: string:= Trim(FCboProfile.Text);
  if SameText(Target, BASE_NAME) then Target:= '';
  { nothing changed: the file keeps its bytes, and nobody is asked about it }
  if (FUnread.Why = '') and not Dirty and (Target = FProfile) then Exit;

  var CP: string:= CfgPath;
  var Seen: TRuleLists:= Default(TRuleLists);
  { before the question: a rule that another program disables from here on keeps its entry }
  if FUnread.Why = '' then Seen:= SeenRuleLists(CP);
  if not MaySave then Exit;

  { the settings on show plus the changes of the user, nothing else }
  var Cfg: TLintConfig:= FCfg;
  var Problems: TArray<string>:= FModel.ApplyTo(Cfg);
  { An invalid value (exception_class) is reported and nothing is written: never dropped silently. }
  if Length(Problems) > 0 then
  begin
    TellUser(string.Join(sLineBreak, Problems));
    Exit;
  end;
  if not MayReplace(Target) then Exit;
  if Target = '' then
    TLintConfigWriter.SaveToFile(CP, Cfg, Seen)
  else
  begin
    TLintConfigWriter.SaveToProfile(CP, Target, Cfg);
    FProfile:= Target;
  end;
  { B44: an override of the project that says the opposite must go, or the rule keeps its state behind the new check mark }
  for var Id: string in FModel.OverridesInTheWay(FCfg) do TLintConfigWriter.RevertRuleOverride(CP, Id);
  FModel.ShowConfig(Cfg); { saved: no longer a change }
  FCfg:= Cfg;
  FStamp:= TSettingsStamp.Take(CP, PAGE_KEYS); { if the next line cannot read the file, this stamp says why }
  ShowReadState(ReadConfig(FProfile));  { the saved file is the new baseline for the next Save }
  if FUnread.Why <> '' then Exit;
  ShowConfig(False);
  UpdateOverridesButton;
  if FProfile <> '' then ReloadProfileList; { include a newly-typed name }
  if Assigned(FOnSaved) then FOnSaved();
end;

{ The active project's drag-lint-lint.json, '' when no project is open. }
function TLintOptionsFrame.CfgPath: string;
begin
  var Dir: string:= GetActiveProjDir;
  Result:= if Dir = '' then '' else IncludeTrailingPathDelimiter(Dir) + 'drag-lint-lint.json';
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
  FBody.Enabled:= pWhy = '';
  FPanelSearch.Enabled:= pWhy = '';
  FPanelRules.Enabled:= pWhy = '';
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
    ShowConfig(False);
    UpdateOverridesButton;
  end
  else
  begin
    FProfile:= Sel;
    ReloadCatalogAndConfig;
  end;
end;

{ ---- naming presets ---- }

{ The combo's item "Custom", always the last. }
function TLintOptionsFrame.CustomIndex: Integer;
begin
  Result:= FCboPreset.Items.Count - 1;
end;

{ Is a preset of the user picked? The built-in ones and Custom cannot be deleted. }
function TLintOptionsFrame.IsSavedPresetSelected: Boolean;
begin
  Result:= (FCboPreset.ItemIndex > PRESET_HOUSE) and (FCboPreset.ItemIndex <> CustomIndex);
end;

procedure TLintOptionsFrame.RebuildPresetCombo;
begin
  FSavedPresets:= ReadNamingPresets;
  FCboPreset.Items.BeginUpdate;
  try
    FCboPreset.Items.Clear;
    FCboPreset.Items.Add(PRESET_LABEL_EMBARCADERO); { PRESET_EMBARCADERO = 0 }
    FCboPreset.Items.Add(PRESET_LABEL_HOUSE);       { PRESET_HOUSE = 1 }
    for var Saved: TNamingPreset in FSavedPresets do FCboPreset.Items.Add(Saved.Name); { from 2 on }
    FCboPreset.Items.Add(PRESET_LABEL_CUSTOM);      { always LAST -- see CustomIndex }
  finally
    FCboPreset.Items.EndUpdate;
  end;
end;

procedure TLintOptionsFrame.UpdatePresetButtons;
begin
  FBtnDeletePreset.Enabled:= IsSavedPresetSelected;
end;

{ The 8 values on the page; a rule set without one of them gives ''. }
function TLintOptionsFrame.PresetOnPage: TNamingPreset;
begin
  Result:= Default(TNamingPreset);
  for var I: Integer:= 0 to High(NAMING_PRESET_PARAMS) do
  begin
    var Slot: Integer:= FModel.SlotNamed(NAMING_PRESET_PARAMS[I]);
    if Slot >= 0 then Result.Values[I]:= FModel.SlotText[Slot];
  end;
end;

procedure TLintOptionsFrame.ApplyPreset(AKind: Integer);
begin
  if (AKind < 0) or (AKind = CustomIndex) then Exit; { Custom only says that nothing fits }
  for var I: Integer:= 0 to High(NAMING_PRESET_PARAMS) do
  begin
    var Slot: Integer:= FModel.SlotNamed(NAMING_PRESET_PARAMS[I]);
    if Slot >= 0 then
      FModel.SlotText[Slot]:= if AKind <= PRESET_HOUSE then NAMING_PRESET_BUNDLES[AKind][I] else FSavedPresets[AKind - PRESET_HOUSE - 1].Values[I];
  end;
end;

procedure TLintOptionsFrame.DetectAndSetPreset;
begin
  var Now: TNamingPreset:= PresetOnPage;
  var Found: Integer:= CustomIndex;
  for var Kind: Integer:= CustomIndex - 1 downto 0 do { downto: of equal presets the first wins }
  begin
    var Same: Boolean:= True;
    for var I: Integer:= 0 to High(NAMING_PRESET_PARAMS) do
      Same:= Same and (Now.Values[I] = (if Kind <= PRESET_HOUSE then NAMING_PRESET_BUNDLES[Kind][I] else FSavedPresets[Kind - PRESET_HOUSE - 1].Values[I]));
    if Same then Found:= Kind;
  end;
  FCboPreset.ItemIndex:= Found;
  UpdatePresetButtons;
end;

procedure TLintOptionsFrame.PresetSelected(Sender: TObject);
begin
  ApplyPreset(FCboPreset.ItemIndex);
  FDetails.RefreshFields;
  FList.Invalidate;
  UpdatePresetButtons;
  ShowCounts;
end;

procedure TLintOptionsFrame.SavePresetClick(Sender: TObject);
begin
  if not FHasData or not MaySave then Exit;
  var Nm: string:= '';
  if not IdeInputQuery('Save naming preset', 'Preset name:', Nm) then Exit;
  Nm:= Trim(Nm);
  if Nm = '' then Exit;
  if MatchText(Nm, [PRESET_LABEL_CUSTOM, PRESET_LABEL_EMBARCADERO, PRESET_LABEL_HOUSE]) then
  begin
    IdeShowMessage('That name is reserved for a built-in preset.');
    Exit;
  end;
  var Preset: TNamingPreset:= PresetOnPage;
  Preset.Name:= Nm;
  if not MaySave then Exit; { again: the name box can have been open for long }
  WriteNamingPreset(Preset);
  FStamp:= TSettingsStamp.Take(CfgPath, PAGE_KEYS);
  RebuildPresetCombo;
  FCboPreset.ItemIndex:= FCboPreset.Items.IndexOf(Nm);
  UpdatePresetButtons;
end;

procedure TLintOptionsFrame.DeletePresetClick(Sender: TObject);
begin
  if not IsSavedPresetSelected then Exit; { built-ins + Custom are not deletable }
  var Nm: string:= FCboPreset.Items[FCboPreset.ItemIndex];
  if IdeMessageDlg(Format('Delete saved preset "%s"?', [Nm]), mtConfirmation, [mbYes, mbNo], 0) <> mrYes then Exit;
  if not MaySave then Exit;
  DeleteNamingPreset(Nm);
  FStamp:= TSettingsStamp.Take(CfgPath, PAGE_KEYS);
  RebuildPresetCombo;
  FCboPreset.ItemIndex:= CustomIndex;
  UpdatePresetButtons;
end;

{ ---- buttons ---- }

procedure TLintOptionsFrame.BtnReloadClick(Sender: TObject);
begin
  if (DecideUnsaved(Dirty, FHasData, upInteractive) = uaAsk) and (IdeMessageDlg('Discard the unsaved changes and reload?',
       mtConfirmation, [mbYes, mbNo], 0) <> mrYes) then Exit;
  ReloadCatalogAndConfig;
end;

procedure TLintOptionsFrame.BtnCancelClick(Sender: TObject);
begin
  DropEdits;
end;

procedure TLintOptionsFrame.DropEdits;
begin
  FModel.DropEdits;
  ShowProfileName(FProfile);
  DetectAndSetPreset;
  FDetails.RefreshFields;
  FList.Invalidate;
  ShowCounts;
end;

procedure TLintOptionsFrame.BtnSaveClick(Sender: TObject);
begin
  Save;
end;

procedure CreateEmbeddedLintOptions(AOwner: TComponent; AParent: TWinControl; const AOnSaved: TProc);
begin
  var Frame: TLintOptionsFrame:= TLintOptionsFrame.CreatePage(AOwner, AParent, HostPPI(AParent));
  EmbedForm(Frame, AParent);
  Frame.OnSaved:= AOnSaved;
  Frame.ReloadCatalogAndConfig;    { load the catalog on open (graceful on failure) }
end;

end.
