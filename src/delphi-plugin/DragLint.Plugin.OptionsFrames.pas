unit DragLint.Plugin.OptionsFrames;

{ Four Tools->Options page frames that together replace the single
  TDragLintOptionsFrame (DragLint.Plugin.OptionsFrame.pas) with a
  General / Indexer / Linter / Editor split (Batch B, Task 1).

  Each page shows a SUBSET of TDragLintSettings. TDLPageFrame.Save
  re-reads the whole record via LoadSettings before applying this
  page's controls, so saving one page never clobbers fields owned
  by another page -- that read-modify-write contract is the entire
  point of the split.

  Controls are code-built (no .dfm), matching the idiom in
  DragLint.Plugin.OptionsFrame.pas. Registration as IDE Options
  sub-pages happens in Task 2; this unit only establishes the frames
  and proves they compile. }

interface

uses
  System.Classes
  , System.SysUtils
  , System.IOUtils
  , System.JSON
  , Vcl.Forms
  , Vcl.Controls
  , Vcl.Graphics
  , Vcl.StdCtrls
  , Vcl.ExtCtrls
  , Vcl.Dialogs
  , Vcl.Samples.Spin
  , DragLint.Plugin.Settings
  , DragLint.Plugin.SettingsStamp
  , DragLint.Plugin.UnreadStrip
  ;

type
  /// <summary>Base for the four drag-lint Tools->Options page frames. Each page
  /// shows a SUBSET of TDragLintSettings; Load/Save re-read the whole record so a
  /// page only writes its own fields and never clobbers another page's.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DragLint.Plugin.Options.pas), declaration (DragLint.Plugin.OptionsFrames.pas), DragLint.Plugin.Options.TDragLintOptionsPage.FrameCreated (DragLint.Plugin.Options.pas)</para>
  /// <para>Used in units: DragLint.Plugin.Options, DragLint.Plugin.OptionsFrames</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDLPageFrame = class(TFrame)
  private
    FFilePartDeclined: Boolean; { the user closes the dialog without saving the values of the file }
    FFilePartAgreed  : Boolean; { the user has said that the values another program changed may be replaced }
    FUnread          : TUnreadStrip;
    procedure TryAgainClick(Sender: TObject);
    { FStamp of the file as it is now. }
    procedure TakeStamp;
  protected
    FSettings: TDragLintSettings;
    /// <summary>The settings file as it was when Load read it. Only for a page that keeps values in a file.</summary>
    FStamp: TSettingsStamp;
    /// <summary>The settings file this page writes now.</summary>
    /// <returns>Its path; '' here: the page keeps everything in the registry.</returns>
    function FilePartPath: string; virtual;
    /// <summary>Has the user changed a value that belongs into the settings file?</summary>
    /// <returns>False here.</returns>
    function FilePartEdited: Boolean; virtual;
    /// <summary>The top-level members of that file that this page shows and writes.</summary>
    /// <returns>Their names; nil here.</returns>
    function FilePartKeys: TArray<string>; virtual;
    /// <summary>Reads the values of the settings file into the controls and switches those controls on or off.</summary>
    /// <param name="pReadable">False = the file could not be read: show the defaults, let nobody edit them.</param>
    /// <remarks>Called by ReadFilePart, which has taken FStamp before.</remarks>
    procedure ShowFilePart(pReadable: Boolean); virtual;
    /// <summary>Loads the part of the page that lives in a file: stamp, values, and the strip when it could not be read.</summary>
    /// <remarks>Load calls it, and so does the button "Try again". Nothing happens on a page without a file.</remarks>
    procedure ReadFilePart;
    /// <summary>After a save: the file as it is now is the one the page shows.</summary>
    procedure FilePartSaved;
    /// <summary>For Save: is there something to write into the settings file, and may it be written?</summary>
    /// <returns>True = write. False when nothing was changed, when the user closed without saving, or after a message
    /// that says why the file is not written.</returns>
    function MayWriteFile: Boolean;
    /// <summary>Shows one message to the user.</summary>
    /// <param name="pText">The message.</param>
    /// <remarks>Virtual so that a test without a window can keep the text. UI thread only.</remarks>
    procedure TellUser(const pText: string); virtual;
    /// <summary>Asks the user one yes / no question.</summary>
    /// <param name="pText">The question.</param>
    /// <returns>True for Yes.</returns>
    /// <remarks>Virtual as TellUser.</remarks>
    function AskUser(const pText: string): Boolean; virtual;
    /// <summary>Create this page's controls (code-built, no .dfm). Called once.</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DragLint.Plugin.OptionsFrames.TDLPageFrame.Create (DragLint.Plugin.OptionsFrames.pas)</para>
    /// <para>Overridden by: DragLint.Plugin.OptionsFrames.TDLEditorOptionsFrame.BuildControls, DragLint.Plugin.OptionsFrames.TDLGeneralOptionsFrame.BuildControls, DragLint.Plugin.OptionsFrames.TDLIndexerOptionsFrame.BuildControls, DragLint.Plugin.OptionsFrames.TDLLinterOptionsFrame.BuildControls</para>
    /// <para>abstract</para>
    /// <para>virtual</para>
    /// <para>Directives: virtual; abstract</para>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLPageFrame.Create"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLPageFrame.Load"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLPageFrame.LoadControls"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLPageFrame.Save"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLPageFrame.SaveControls"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure BuildControls; virtual; abstract;
    /// <summary>Copy FSettings -> this page's controls.</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DragLint.Plugin.OptionsFrames.TDLPageFrame.Load (DragLint.Plugin.OptionsFrames.pas)</para>
    /// <para>Overridden by: DragLint.Plugin.OptionsFrames.TDLEditorOptionsFrame.LoadControls, DragLint.Plugin.OptionsFrames.TDLGeneralOptionsFrame.LoadControls, DragLint.Plugin.OptionsFrames.TDLIndexerOptionsFrame.LoadControls, DragLint.Plugin.OptionsFrames.TDLLinterOptionsFrame.LoadControls</para>
    /// <para>abstract</para>
    /// <para>virtual</para>
    /// <para>Directives: virtual; abstract</para>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLPageFrame.BuildControls"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLPageFrame.Create"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLPageFrame.Load"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLPageFrame.Save"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLPageFrame.SaveControls"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure LoadControls; virtual; abstract;
    /// <summary>Copy this page's controls -> ASettings (only this page's fields).</summary>
    /// <param name="ASettings"><!-- drag-lint:auto type -->var TDragLintSettings</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DragLint.Plugin.OptionsFrames.TDLPageFrame.Save (DragLint.Plugin.OptionsFrames.pas)</para>
    /// <para>Overridden by: DragLint.Plugin.OptionsFrames.TDLEditorOptionsFrame.SaveControls, DragLint.Plugin.OptionsFrames.TDLGeneralOptionsFrame.SaveControls, DragLint.Plugin.OptionsFrames.TDLIndexerOptionsFrame.SaveControls, DragLint.Plugin.OptionsFrames.TDLLinterOptionsFrame.SaveControls</para>
    /// <para>abstract</para>
    /// <para>virtual</para>
    /// <para>Directives: virtual; abstract</para>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLPageFrame.BuildControls"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLPageFrame.Create"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLPageFrame.Load"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLPageFrame.LoadControls"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLPageFrame.Save"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure SaveControls(var ASettings: TDragLintSettings); virtual; abstract;
  public
    /// <param name="AOwner"><!-- drag-lint:auto type -->TComponent</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Calls: DragLint.Plugin.OptionsFrames.TDLPageFrame.BuildControls</para>
    /// <para>constructor</para>
    /// <para>Directives: override</para>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLPageFrame.BuildControls"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLPageFrame.Load"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLPageFrame.LoadControls"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLPageFrame.Save"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLPageFrame.SaveControls"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    constructor Create(AOwner: TComponent); override;
    /// <summary>Read the registry into FSettings and populate this page.</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DragLint.Plugin.Options.TDragLintOptionsPage.FrameCreated (DragLint.Plugin.Options.pas), DragLint.Plugin.OptionsFrames.TDLLinterOptionsFrame.Load (DragLint.Plugin.OptionsFrames.pas)</para>
    /// <para>Calls: DragLint.Plugin.OptionsFrames.TDLPageFrame.LoadControls, DragLint.Plugin.Settings.LoadSettings</para>
    /// <para>Overridden by: DragLint.Plugin.OptionsFrames.TDLLinterOptionsFrame.Load</para>
    /// <para>virtual</para>
    /// <para>Writes: FSettings</para>
    /// <para>Directives: virtual</para>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLPageFrame.LoadControls"/>
    /// <seealso cref="DragLint.Plugin.Settings.LoadSettings"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLPageFrame.BuildControls"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLPageFrame.Create"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLPageFrame.Save"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure Load; virtual;
    /// <summary>Re-read the registry, apply this page's controls, write back.</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DragLint.Plugin.Options.TDragLintOptionsPage.DialogClosed (DragLint.Plugin.Options.pas), DragLint.Plugin.OptionsFrames.TDLLinterOptionsFrame.Save (DragLint.Plugin.OptionsFrames.pas)</para>
    /// <para>Calls: DragLint.Plugin.OptionsFrames.TDLPageFrame.SaveControls, DragLint.Plugin.Settings.LoadSettings, DragLint.Plugin.Settings.SaveSettings</para>
    /// <para>Overridden by: DragLint.Plugin.OptionsFrames.TDLLinterOptionsFrame.Save</para>
    /// <para>virtual</para>
    /// <para>Directives: virtual</para>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLPageFrame.SaveControls"/>
    /// <seealso cref="DragLint.Plugin.Settings.LoadSettings"/>
    /// <seealso cref="DragLint.Plugin.Settings.SaveSettings"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLPageFrame.BuildControls"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLPageFrame.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure Save; virtual;
    /// <summary>For the OK button of the options dialog: may it close?</summary>
    /// <returns>False when a changed value cannot be written into its file and the user wants to stay on the page.</returns>
    /// <remarks>Asks only when something would be lost; after "close anyway" the next Save leaves the file alone.</remarks>
    function MayClose: Boolean;
  end;

  /// <summary>Tools->Options "General" page: exe/db paths, workspace mode, and the
  /// auto-compile family of toggles, and the help root (9 fields: ExePath,
  /// DbPathTemplate, EnableWorkspaceMode, AutoCompileOnSave, AutoCompileBuffer,
  /// AutoCompileOnStartup, AutoCompileOnSwitch, AutoJumpToDiagnostics, HelpRoot).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DragLint.Plugin.Options.RegisterDragLintOptions (DragLint.Plugin.Options.pas)</para>
  /// <para>Used in units: DragLint.Plugin.Options</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDLGeneralOptionsFrame = class(TDLPageFrame)
  private
    FGrpPaths    : TGroupBox;
    FEdExe       : TEdit    ;
    FBtnBrowse   : TButton  ;
    FEdDb        : TEdit    ;
    FOpenDlg     : TOpenDialog;
    FGrpWorkspace: TGroupBox;
    FCbWorkspace : TCheckBox;
    FGrpCompile  : TGroupBox;
    FCbCompileOnSave    : TCheckBox;
    FCbCompileBuffer    : TCheckBox;
    FCbCompileOnStartup : TCheckBox;
    FCbCompileOnSwitch  : TCheckBox;
    FCbJumpToDiagnostics: TCheckBox;
    FGrpHelp     : TGroupBox;
    FGrpRepo     : TGroupBox;
    FEdHelpRoot  : TEdit    ;
    FBtnHelpTest : TButton  ;
    /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DragLint.Plugin.OptionsFrames.TDLGeneralOptionsFrame.BuildControls (DragLint.Plugin.OptionsFrames.pas)</para>
    /// <para>Reads: FOpenDlg, FEdExe</para>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLGeneralOptionsFrame.BtnHelpTestClick"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLGeneralOptionsFrame.BuildControls"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLGeneralOptionsFrame.LoadControls"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLGeneralOptionsFrame.SaveControls"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure BtnBrowseClick(Sender: TObject);
    /// <summary><!-- drag-lint:auto sum -->Opens the all-features page of the root AS
    /// TYPED (not yet saved), so the user can check a folder before pressing OK.</summary>
    /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DragLint.Plugin.OptionsFrames.TDLGeneralOptionsFrame.BuildControls (DragLint.Plugin.OptionsFrames.pas)</para>
    /// <para>Calls: DragLint.Plugin.Help.DLOpenHelpUrl, DragLint.Plugin.HelpIndex.DLHelpAllUrl, DragLint.Plugin.HelpIndex.DLNormaliseHelpRoot</para>
    /// <para>Reads: FEdHelpRoot</para>
    /// <seealso cref="DragLint.Plugin.Help.DLOpenHelpUrl"/>
    /// <seealso cref="DragLint.Plugin.HelpIndex.DLHelpAllUrl"/>
    /// <seealso cref="DragLint.Plugin.HelpIndex.DLNormaliseHelpRoot"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLGeneralOptionsFrame.BtnBrowseClick"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLGeneralOptionsFrame.BuildControls"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure BtnHelpTestClick(Sender: TObject);
  protected
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Calls: DragLint.Plugin.OptionsFrames.DLNewCheck, DragLint.Plugin.OptionsFrames.DLNewEdit, DragLint.Plugin.OptionsFrames.DLNewGroup, DragLint.Plugin.OptionsFrames.DLNewLabel</para>
    /// <para>Overrides: DragLint.Plugin.OptionsFrames.TDLPageFrame.BuildControls</para>
    /// <para>Reads: FGrpPaths, FBtnBrowse, FEdExe, FOpenDlg, FGrpWorkspace, FGrpCompile, FGrpHelp, FBtnHelpTest (+1 more)   Writes: FGrpPaths, FEdExe, FBtnBrowse, FEdDb, FOpenDlg, FGrpWorkspace, FCbWorkspace, FGrpCompile (+8 more)</para>
    /// <para>Directives: override</para>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.DLNewCheck"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.DLNewEdit"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.DLNewGroup"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.DLNewLabel"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLGeneralOptionsFrame.BtnBrowseClick"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure BuildControls; override;
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Calls: DragLint.Plugin.HelpIndex.DLNormaliseHelpRoot</para>
    /// <para>Overrides: DragLint.Plugin.OptionsFrames.TDLPageFrame.LoadControls</para>
    /// <para>Reads: FEdExe, FEdDb, FCbWorkspace, FCbCompileOnSave, FCbCompileBuffer, FCbCompileOnStartup, FCbCompileOnSwitch, FCbJumpToDiagnostics (+2 more)</para>
    /// <para>Directives: override</para>
    /// <seealso cref="DragLint.Plugin.HelpIndex.DLNormaliseHelpRoot"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLGeneralOptionsFrame.BtnBrowseClick"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLGeneralOptionsFrame.BtnHelpTestClick"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLGeneralOptionsFrame.BuildControls"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLGeneralOptionsFrame.SaveControls"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure LoadControls; override;
    /// <param name="ASettings"><!-- drag-lint:auto type -->var TDragLintSettings</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Calls: DragLint.Plugin.HelpIndex.DLNormaliseHelpRoot</para>
    /// <para>Overrides: DragLint.Plugin.OptionsFrames.TDLPageFrame.SaveControls</para>
    /// <para>Reads: FEdExe, FEdDb, FCbWorkspace, FCbCompileOnSave, FCbCompileBuffer, FCbCompileOnStartup, FCbCompileOnSwitch, FCbJumpToDiagnostics (+1 more)</para>
    /// <para>Directives: override</para>
    /// <seealso cref="DragLint.Plugin.HelpIndex.DLNormaliseHelpRoot"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLGeneralOptionsFrame.BtnBrowseClick"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLGeneralOptionsFrame.BtnHelpTestClick"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLGeneralOptionsFrame.BuildControls"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLGeneralOptionsFrame.LoadControls"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure SaveControls(var ASettings: TDragLintSettings); override;
  end;

  /// <summary>Tools->Options "Indexer" page: what/when/where to index (5 fields:
  /// AutoIndex, AutoReindexOnSave, ScanLibraries, IndexDbs,
  /// IncludeLibraryDb).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DragLint.Plugin.Options.RegisterDragLintOptions (DragLint.Plugin.Options.pas)</para>
  /// <para>Used in units: DragLint.Plugin.Options</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDLIndexerOptionsFrame = class(TDLPageFrame)
  private
    FGrpAutoIndex   : TGroupBox;
    FCbAutoIndex    : TCheckBox;
    FCbAutoReindex  : TCheckBox;
    FCbScanLibraries: TCheckBox;
    FGrpDbs         : TGroupBox;
    FCbIncludeLib   : TCheckBox;
    FMemoIndexDbs   : TMemo;
    FGrpLibIndex    : TGroupBox;
    FCbLibScope     : TComboBox;
    FMemoLibPaths   : TMemo;
    FLblLibWarning  : TLabel;
    /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DragLint.Plugin.OptionsFrames.TDLIndexerOptionsFrame.BuildControls (DragLint.Plugin.OptionsFrames.pas)</para>
    /// <para>Calls: DragLint.Plugin.OptionsFrames.TDLIndexerOptionsFrame.PopulateLibPaths</para>
    /// <para>Reads: FCbLibScope</para>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLIndexerOptionsFrame.PopulateLibPaths"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLIndexerOptionsFrame.BuildControls"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLIndexerOptionsFrame.LoadControls"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLIndexerOptionsFrame.SaveControls"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure CbLibScopeChange(Sender: TObject);
    /// <summary>Resolves and displays the Library + Browsing folders for the
    /// selected scope (Win32+Win64 vs all platforms), reusing
    /// TProjectResolver.ResolveLibraryPaths against the live RAD Studio
    /// registry (HKCU/HKLM BDS 37.0 Library keys). Display-only: the scope
    /// choice is NOT persisted to TDragLintSettings in this task -- it only
    /// drives which list is shown. Never raises into the Options UI; an
    /// empty or missing registry result renders a single friendly placeholder
    /// line instead of an empty memo.</summary>
    /// <param name="AAllPlatforms">False = Win32+Win64 only (the IDE's native
    /// targets); True = every platform subkey under BDS\37.0\Library.</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DragLint.Plugin.OptionsFrames.TDLIndexerOptionsFrame.CbLibScopeChange (DragLint.Plugin.OptionsFrames.pas), DragLint.Plugin.OptionsFrames.TDLIndexerOptionsFrame.LoadControls (DragLint.Plugin.OptionsFrames.pas)</para>
    /// <para>Calls: DRagLint.Project.Resolver.TProjectResolver.Create, DRagLint.Project.Resolver.TProjectResolver.ResolveLibraryPaths</para>
    /// <para>Reads: FMemoLibPaths</para>
    /// <para>Catches: Exception (swallowed)</para>
    /// <seealso cref="DRagLint.Project.Resolver.TProjectResolver.Create"/>
    /// <seealso cref="DRagLint.Project.Resolver.TProjectResolver.ResolveLibraryPaths"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLIndexerOptionsFrame.BuildControls"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLIndexerOptionsFrame.CbLibScopeChange"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLIndexerOptionsFrame.LoadControls"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure PopulateLibPaths(AAllPlatforms: Boolean);
  protected
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Calls: DragLint.Plugin.OptionsFrames.DLNewCheck, DragLint.Plugin.OptionsFrames.DLNewGroup, DragLint.Plugin.OptionsFrames.DLNewLabel</para>
    /// <para>Overrides: DragLint.Plugin.OptionsFrames.TDLPageFrame.BuildControls</para>
    /// <para>Reads: FGrpAutoIndex, FGrpDbs, FMemoIndexDbs, FGrpLibIndex, FCbLibScope, FMemoLibPaths, FLblLibWarning   Writes: FGrpAutoIndex, FCbAutoIndex, FCbAutoReindex, FCbScanLibraries, FGrpDbs, FCbIncludeLib, FMemoIndexDbs (+4 more)</para>
    /// <para>Directives: override</para>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.DLNewCheck"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.DLNewGroup"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.DLNewLabel"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLIndexerOptionsFrame.CbLibScopeChange"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLIndexerOptionsFrame.LoadControls"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure BuildControls; override;
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Calls: DragLint.Plugin.OptionsFrames.TDLIndexerOptionsFrame.PopulateLibPaths</para>
    /// <para>Overrides: DragLint.Plugin.OptionsFrames.TDLPageFrame.LoadControls</para>
    /// <para>Reads: FCbAutoIndex, FCbAutoReindex, FCbScanLibraries, FCbIncludeLib, FMemoIndexDbs, FCbLibScope, FSettings</para>
    /// <para>Directives: override</para>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLIndexerOptionsFrame.PopulateLibPaths"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLIndexerOptionsFrame.BuildControls"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLIndexerOptionsFrame.CbLibScopeChange"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLIndexerOptionsFrame.SaveControls"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure LoadControls; override;
    /// <param name="ASettings"><!-- drag-lint:auto type -->var TDragLintSettings</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Calls: Trim</para>
    /// <para>Overrides: DragLint.Plugin.OptionsFrames.TDLPageFrame.SaveControls</para>
    /// <para>Reads: FCbAutoIndex, FCbAutoReindex, FCbScanLibraries, FCbIncludeLib, FMemoIndexDbs</para>
    /// <para>Directives: override</para>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLIndexerOptionsFrame.BuildControls"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLIndexerOptionsFrame.CbLibScopeChange"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLIndexerOptionsFrame.LoadControls"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLIndexerOptionsFrame.PopulateLibPaths"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure SaveControls(var ASettings: TDragLintSettings); override;
  end;

  /// <summary>Tools->Options "Linter" page: diagnostics + inline-marker toggles
  /// (7 fields: EnableDiagnostics, AutoDiagnosticsOnSave, EnableInlineMarkers,
  /// ShowErrorsInline, ShowWarningsInline, ShowHintsInline, ShowInfoInline),
  /// plus one manifest-backed field: max_return_cases (docs.max_return_cases in
  /// drag-lint.json -- NOT a registry setting; see ManifestPathForWrite).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DragLint.Plugin.Options.RegisterDragLintOptions (DragLint.Plugin.Options.pas)</para>
  /// <para>Used in units: DragLint.Plugin.Options</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDLLinterOptionsFrame = class(TDLPageFrame)
  private
    FGrpDiag     : TGroupBox;
    FCbDiag      : TCheckBox;
    FCbAutoDiag  : TCheckBox;
    FGrpMarkers  : TGroupBox;
    FCbInline    : TCheckBox;
    FCbErrInline : TCheckBox;
    FCbWarnInline: TCheckBox;
    FCbHintInline: TCheckBox;
    FCbInfoInline: TCheckBox;
    FGrpDocs     : TGroupBox;
    FEdMaxReturnCases: TSpinEdit;
    FReadMaxReturnCases: Integer; { the value Load showed }
    FGrpRules    : TGroupBox;
    FBtnEditRules: TButton;
    /// <summary>Asks the host (DLHostContext.ShowRuleCatalog) for the rule catalog; in the IDE that opens the drag-lint dock focused on the "Lint Options" tab, where
    /// the full rule catalog (enable/disable, severity, auto-fix) is edited
    /// per project. The catalog is too large/dynamic for the Options dialog, so
    /// this button routes users to the dock surface (same target as the Project
    /// Manager "drag-lint: Project Rules..." right-click).</summary>
    /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DragLint.Plugin.OptionsFrames.TDLLinterOptionsFrame.BuildControls (DragLint.Plugin.OptionsFrames.pas)</para>
    /// <para>Calls: DragLint.Plugin.HostContext.DLHostContext, DragLint.Plugin.HostContext.IDLHostContext.ShowRuleCatalog</para>
    /// <seealso cref="DragLint.Plugin.HostContext.DLHostContext"/>
    /// <seealso cref="DragLint.Plugin.HostContext.IDLHostContext.ShowRuleCatalog"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLLinterOptionsFrame.BuildControls"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLLinterOptionsFrame.Load"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLLinterOptionsFrame.LoadControls"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure BtnEditRulesClick(Sender: TObject);
    /// <summary>Resolves the manifest file to read/write for max_return_cases.
    /// The field is PROJECT-scoped: if the host (DLHostContext) has a project open, targets that
    /// project's directory + ".drag-lint.json" (DOTTED -- matching the LOCAL
    /// override the CLI/AutoDoc walk up from the start dir to find);
    /// otherwise the GLOBAL manifest the engine reads (UNDOTTED drag-lint.json):
    /// TInstalledLayout.WriteTarget of the engine folder -- beside drag-lint.exe, or under
    /// DRAGLINT_LAYOUT=v2 the roaming %APPDATA%\drag-lint file (layout v2 phase 3). This is
    /// deliberately NOT the merged-effective-manifest path used by
    /// TManifestIO.Load -- writes here only ever touch ONE file in place.</summary>
    /// <returns>The project's .drag-lint.json, else PluginManifestWriteTarget(engine folder).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DragLint.Plugin.OptionsFrames.TDLLinterOptionsFrame.ReadMaxReturnCases (DragLint.Plugin.OptionsFrames.pas), DragLint.Plugin.OptionsFrames.TDLLinterOptionsFrame.WriteMaxReturnCases (DragLint.Plugin.OptionsFrames.pas)</para>
    /// <para>Calls: DragLint.Plugin.ExeResolver.ResolveEngine, DragLint.Plugin.ManifestPaths.PluginManifestWriteTarget, ExtractFilePath, Supports</para>
    /// <para>Returns: PluginManifestWriteTarget(ExeDir)</para>
    /// <para>Reads: FSettings</para>
    /// <para>Catches: Exception (swallowed)</para>
    /// <seealso cref="DragLint.Plugin.ExeResolver.ResolveEngine"/>
    /// <seealso cref="DragLint.Plugin.ManifestPaths.PluginManifestWriteTarget"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLLinterOptionsFrame.BtnEditRulesClick"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLLinterOptionsFrame.BuildControls"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLLinterOptionsFrame.Load"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ManifestPathForWrite: string;
    /// <summary>Reads docs.max_return_cases from ManifestPathForWrite via a
    /// direct System.JSON parse (not TManifestIO, to avoid a merge-then-emit
    /// round-trip clobbering unrelated keys). Returns 20 (the documented
    /// default) if the file or key is absent.</summary>
    /// <returns><!-- drag-lint:auto -->Integer -- Observed: DEFAULT_MAX_RETURN_CASES;
    /// TJSONNumber(Num).AsInt.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DragLint.Plugin.OptionsFrames.TDLLinterOptionsFrame.Load (DragLint.Plugin.OptionsFrames.pas)</para>
    /// <para>Calls: DragLint.Plugin.OptionsFrames.TDLLinterOptionsFrame.ManifestPathForWrite, TJSONNumber, TJSONObject</para>
    /// <para>Catches: Exception (swallowed)</para>
    /// <para>Touches: file system</para>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLLinterOptionsFrame.ManifestPathForWrite"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLLinterOptionsFrame.BtnEditRulesClick"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLLinterOptionsFrame.BuildControls"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLLinterOptionsFrame.Load"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLLinterOptionsFrame.LoadControls"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ReadMaxReturnCases: Integer;
    /// <summary>Read-modify-writes ONLY docs.max_return_cases into
    /// ManifestPathForWrite, preserving every other key already in the file
    /// (including an existing "docs" object's other fields, and top-level
    /// keys like "settings"). Never emits a fresh minimal manifest.</summary>
    /// <param name="AValue"><!-- drag-lint:auto type -->Integer</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DragLint.Plugin.OptionsFrames.TDLLinterOptionsFrame.Save (DragLint.Plugin.OptionsFrames.pas)</para>
    /// <para>Calls: DRagLint.Core.JsonFile.WriteJsonFileAtomic, DragLint.Plugin.OptionsFrames.TDLLinterOptionsFrame.ManifestPathForWrite, TJSONObject</para>
    /// <para>Catches: Exception (swallowed)</para>
    /// <para>Touches: file system</para>
    /// <seealso cref="DRagLint.Core.JsonFile.WriteJsonFileAtomic"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLLinterOptionsFrame.ManifestPathForWrite"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLLinterOptionsFrame.BtnEditRulesClick"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLLinterOptionsFrame.BuildControls"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLLinterOptionsFrame.Load"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure WriteMaxReturnCases(AValue: Integer);
    { Save's half for the manifest; the other half is the registry. }
    procedure WriteFilePart;
  protected
    /// <summary>The manifest that holds docs.max_return_cases.</summary>
    /// <returns>ManifestPathForWrite.</returns>
    function FilePartPath: string; override;
    /// <summary>Is the number another one than Load showed?</summary>
    /// <returns>True when it was changed.</returns>
    function FilePartEdited: Boolean; override;
    /// <summary>The member the number is in.</summary>
    /// <returns>docs.</returns>
    function FilePartKeys: TArray<string>; override;
    /// <summary>Shows docs.max_return_cases.</summary>
    /// <param name="pReadable">False switches the field off.</param>
    procedure ShowFilePart(pReadable: Boolean); override;
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Calls: DragLint.Plugin.OptionsFrames.DLNewCheck, DragLint.Plugin.OptionsFrames.DLNewGroup, DragLint.Plugin.OptionsFrames.DLNewLabel</para>
    /// <para>Overrides: DragLint.Plugin.OptionsFrames.TDLPageFrame.BuildControls</para>
    /// <para>Reads: FGrpDiag, FGrpMarkers, FGrpDocs, FEdMaxReturnCases, FGrpRules, FBtnEditRules   Writes: FGrpDiag, FCbDiag, FCbAutoDiag, FGrpMarkers, FCbInline, FCbErrInline, FCbWarnInline, FCbHintInline (+5 more)</para>
    /// <para>Directives: override</para>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.DLNewCheck"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.DLNewGroup"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.DLNewLabel"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLLinterOptionsFrame.BtnEditRulesClick"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLLinterOptionsFrame.Load"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure BuildControls; override;
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Overrides: DragLint.Plugin.OptionsFrames.TDLPageFrame.LoadControls</para>
    /// <para>Reads: FCbDiag, FCbAutoDiag, FCbInline, FCbErrInline, FCbWarnInline, FCbHintInline, FCbInfoInline, FSettings</para>
    /// <para>Directives: override</para>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLLinterOptionsFrame.BtnEditRulesClick"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLLinterOptionsFrame.BuildControls"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLLinterOptionsFrame.Load"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLLinterOptionsFrame.ManifestPathForWrite"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLLinterOptionsFrame.ReadMaxReturnCases"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure LoadControls; override;
    /// <param name="ASettings"><!-- drag-lint:auto type -->var TDragLintSettings</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Overrides: DragLint.Plugin.OptionsFrames.TDLPageFrame.SaveControls</para>
    /// <para>Reads: FCbDiag, FCbAutoDiag, FCbInline, FCbErrInline, FCbWarnInline, FCbHintInline, FCbInfoInline</para>
    /// <para>Directives: override</para>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLLinterOptionsFrame.BtnEditRulesClick"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLLinterOptionsFrame.BuildControls"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLLinterOptionsFrame.Load"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLLinterOptionsFrame.LoadControls"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLLinterOptionsFrame.ManifestPathForWrite"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure SaveControls(var ASettings: TDragLintSettings); override;
  public
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Calls: DragLint.Plugin.OptionsFrames.TDLLinterOptionsFrame.ReadMaxReturnCases, DragLint.Plugin.OptionsFrames.TDLPageFrame.Load</para>
    /// <para>Overrides: DragLint.Plugin.OptionsFrames.TDLPageFrame.Load</para>
    /// <para>Reads: FEdMaxReturnCases</para>
    /// <para>Directives: override</para>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLLinterOptionsFrame.ReadMaxReturnCases"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLPageFrame.Load"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLLinterOptionsFrame.BtnEditRulesClick"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLLinterOptionsFrame.BuildControls"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLLinterOptionsFrame.LoadControls"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure Load; override;
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Calls: DragLint.Plugin.OptionsFrames.TDLLinterOptionsFrame.WriteMaxReturnCases, DragLint.Plugin.OptionsFrames.TDLPageFrame.Save</para>
    /// <para>Overrides: DragLint.Plugin.OptionsFrames.TDLPageFrame.Save</para>
    /// <para>Reads: FEdMaxReturnCases</para>
    /// <para>Directives: override</para>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLLinterOptionsFrame.WriteMaxReturnCases"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLPageFrame.Save"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLLinterOptionsFrame.BtnEditRulesClick"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLLinterOptionsFrame.BuildControls"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLLinterOptionsFrame.Load"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure Save; override;
  end;

  /// <summary>Tools->Options "Editor" page: hover/completion/signature/code-lens
  /// feature toggles (6 fields: GuardEditorStatusBar, EnableHover, EnableHoverTooltip, EnableCompletion,
  /// EnableSignature, EnableCodeLens).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DragLint.Plugin.Options.RegisterDragLintOptions (DragLint.Plugin.Options.pas)</para>
  /// <para>Used in units: DragLint.Plugin.Options</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDLEditorOptionsFrame = class(TDLPageFrame)
  private
    FGrpFeatures   : TGroupBox;
    FCbHover       : TCheckBox;
    FCbHoverTooltip: TCheckBox;
    FCbCompletion  : TCheckBox;
    FCbSignature   : TCheckBox;
    FCbCodeLens    : TCheckBox;
    FCbBarGuard    : TCheckBox;
  protected
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Calls: DragLint.Plugin.OptionsFrames.DLNewCheck, DragLint.Plugin.OptionsFrames.DLNewGroup</para>
    /// <para>Overrides: DragLint.Plugin.OptionsFrames.TDLPageFrame.BuildControls</para>
    /// <para>Reads: FGrpFeatures   Writes: FGrpFeatures, FCbHover, FCbHoverTooltip, FCbCompletion, FCbSignature, FCbCodeLens</para>
    /// <para>Directives: override</para>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.DLNewCheck"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.DLNewGroup"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLEditorOptionsFrame.LoadControls"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLEditorOptionsFrame.SaveControls"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure BuildControls; override;
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Overrides: DragLint.Plugin.OptionsFrames.TDLPageFrame.LoadControls</para>
    /// <para>Reads: FCbHover, FCbHoverTooltip, FCbCompletion, FCbSignature, FCbCodeLens, FSettings</para>
    /// <para>Directives: override</para>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLEditorOptionsFrame.BuildControls"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLEditorOptionsFrame.SaveControls"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure LoadControls; override;
    /// <param name="ASettings"><!-- drag-lint:auto type -->var TDragLintSettings</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Overrides: DragLint.Plugin.OptionsFrames.TDLPageFrame.SaveControls</para>
    /// <para>Reads: FCbHover, FCbHoverTooltip, FCbCompletion, FCbSignature, FCbCodeLens</para>
    /// <para>Directives: override</para>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLEditorOptionsFrame.BuildControls"/>
    /// <seealso cref="DragLint.Plugin.OptionsFrames.TDLEditorOptionsFrame.LoadControls"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure SaveControls(var ASettings: TDragLintSettings); override;
  end;

implementation

uses
  DRagLint.Core.Encoding,
  DragLint.Plugin.ExeResolver
  , DRagLint.Project.Resolver
  , DragLint.Plugin.HostContext { R18: active project + rule catalog come from the host (IDE or DL Console), not ToolsAPI }
  , DragLint.Plugin.HelpIndex  // dl:unit DragLint.Plugin.HelpIndex accepted -- the Help group shows the default root and normalises through the same rules
  , DragLint.Plugin.Help       { DLOpenHelpUrl }
  , DRagLint.Core.JsonFile    { WriteJsonFileAtomic -- pretty, no BOM, atomic }
  , DragLint.Plugin.ManifestPaths { PluginManifestWriteTarget -- layout v2 phase 3 }
  , DragLint.Plugin.ThemeHook
  ;

const
  LABEL_ROW_H = 16; { height of one text row of the Lint rules group's blurb }
  DOC_GROUP_CAPTION = 'Doc generation (drag-lint.json, not the registry)';

{ Minimal .dfm resource for the BASE frame class (TDLPageFrame). TCustomFrame.Create
  streams a per-class resource via InitInheritedComponent(Self, TFrame) and raises
  EResNotFound when none exists (frames, unlike forms, have no CreateNew to skip
  streaming). The ancestor walk succeeds as soon as ANY class in the chain has a
  resource, so a single TDLPageFrame resource covers all four concrete subclasses
  (TDLGeneralOptionsFrame etc.). Mirrors the working code-built TDragLintDockFrame,
  which ships the same minimal .dfm. The frame's real controls are still code-built
  in BuildControls; the .dfm only supplies the streamable root object. }
{$R *.dfm}

{ ==================== TDLPageFrame ==================== }

constructor TDLPageFrame.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  BuildControls;
  FUnread:= TUnreadStrip.CreateIn(Self, TryAgainClick);
end;

procedure TDLPageFrame.TryAgainClick(Sender: TObject);
begin
  ReadFilePart;
end;

procedure TDLPageFrame.TakeStamp;
begin
  FStamp:= TSettingsStamp.Take(FilePartPath, FilePartKeys);
  FUnread.Tell(FStamp.WhyNotShown);
end;

procedure TDLPageFrame.ReadFilePart;
begin
  if FilePartPath = '' then Exit;
  TakeStamp; { before the values, see TSettingsStamp }
  ShowFilePart(FStamp.ShowsTheFile);
end;

procedure TDLPageFrame.FilePartSaved;
begin
  FFilePartAgreed:= False;
  TakeStamp;
end;

procedure TDLPageFrame.ShowFilePart(pReadable: Boolean);
begin
  { no file here }
end;

function TDLPageFrame.FilePartKeys: TArray<string>;
begin
  Result:= nil;
end;

function TDLPageFrame.FilePartPath: string;
begin
  Result:= '';
end;

function TDLPageFrame.FilePartEdited: Boolean;
begin
  Result:= False;
end;

procedure TDLPageFrame.TellUser(const pText: string);
begin
  IdeMessageDlg(pText, mtWarning, [mbOK], 0);  // dl:ok function-result-ignored -- OPTSAVE27: an OK-only box has no answer to read
end;

function TDLPageFrame.AskUser(const pText: string): Boolean;
begin
  Result:= IdeMessageDlg(pText, mtWarning, [mbYes, mbNo], 0) = mrYes;
end;

function TDLPageFrame.MayClose: Boolean;
begin
  FFilePartDeclined:= False;
  FFilePartAgreed:= False;
  if not FilePartEdited then Exit(True);
  var Why: string;
  var Verdict: TSaveVerdict:= FStamp.Judge(FilePartPath, Why);
  if Verdict = svAsk then
  begin
    FFilePartAgreed:= AskUser('drag-lint: ' + ReplaceQuestion(Why));
    Exit(FFilePartAgreed);
  end;
  Result:= (Verdict = svWrite) or AskUser('drag-lint: a changed value cannot be saved.' + sLineBreak + sLineBreak + Why + sLineBreak + sLineBreak +
    'Close without saving the values of this file? All other settings are saved. Open the page again to see the present state of the file.');
  FFilePartDeclined:= Result and (Verdict = svRefuse);
end;

function TDLPageFrame.MayWriteFile: Boolean;
begin
  if FFilePartDeclined or not FilePartEdited then
  begin
    FFilePartDeclined:= False;
    Exit(False);
  end;
  var Why: string;
  var Verdict: TSaveVerdict:= FStamp.Judge(FilePartPath, Why);
  Result:= (Verdict = svWrite) or (Verdict = svAsk) and (FFilePartAgreed or AskUser(ReplaceQuestion(Why)));
  if Verdict = svRefuse then TellUser(NotSavedText(Why, 'What you typed stays on this page. Open the page again (DL Console: Reload) to see the present state.'));
end;

procedure TDLPageFrame.Load;
begin
  FSettings:= LoadSettings;
  LoadControls;
  ReadFilePart;
end;

procedure TDLPageFrame.Save;
var
  S: TDragLintSettings;
begin
  S:= LoadSettings; { re-read: do not clobber other pages' fields }
  SaveControls(S);
  SaveSettings(S);
end;

{ ==================== shared control-building helpers ==================== }

function DLNewGroup(AOwner: TWinControl; const ACaption: string; var Y: Integer; AHeight: Integer): TGroupBox;
const
  GM = 8;
begin
  Result:= TGroupBox.Create(AOwner);
  Result.Parent := AOwner;
  Result.Left   := GM;
  Result.Top    := Y;
  Result.Width  := AOwner.Width - GM * 2;
  Result.Height := AHeight;
  Result.Caption:= ACaption;
  Result.Anchors:= [akLeft, akTop, akRight];
  Inc(Y, AHeight + GM);
end;

function DLNewLabel(AParent: TWinControl; const ACap: string; AX, AY: Integer): TLabel;
begin
  Result:= TLabel.Create(AParent);
  Result.Parent  := AParent;
  Result.Caption := ACap;
  Result.Left    := AX;
  Result.Top     := AY;
  Result.AutoSize:= True;
end;

function DLNewEdit(AParent: TWinControl; AX, AY, AW: Integer; const ATxt: string): TEdit;
begin
  Result:= TEdit.Create(AParent);
  Result.Parent:= AParent;
  Result.Left  := AX;
  Result.Top   := AY;
  Result.Width := AW;
  Result.Text  := ATxt;
  Result.Anchors:= [akLeft, akTop, akRight];
end;

function DLNewCheck(AParent: TWinControl; AX, AY: Integer; const ACap: string; AChecked: Boolean): TCheckBox;
begin
  Result:= TCheckBox.Create(AParent);
  Result.Parent  := AParent;
  Result.Left    := AX;
  Result.Top     := AY;
  Result.Width   := AParent.Width - AX - 4;
  Result.Caption := ACap;
  Result.Checked := AChecked;
  Result.Anchors := [akLeft, akTop, akRight];
end;

{ ==================== TDLGeneralOptionsFrame ==================== }

procedure TDLGeneralOptionsFrame.BuildControls;
const
  LM = 8;
  GM = 8;
  GH = 28;
  CH = 22;
  EH = 24;
  FRAME_HEIGHT = 610; { room for the Help and Field Repository groups }
  LABEL_H      = 16;
  ROW_GAP      = 6;
  BTN_W        = 68;
  BTN_GAP      = 4;
  CAPTION_INSET= 4; { first row sits this far above the group's caption height }
var
  Y : Integer;
  GY: Integer;
  GW: Integer;
begin
  Width := 460;
  Height:= FRAME_HEIGHT;
  Y     := GM;

  { --- Paths --- }
  FGrpPaths:= DLNewGroup(Self, 'Paths', Y, GH + EH + 8 + EH + 28);
  GW:= FGrpPaths.Width - LM * 2;
  GY:= GH - 4;

  DLNewLabel(FGrpPaths, 'drag-lint.exe:', LM, GY);
  Inc(GY, 16);
  FEdExe:= DLNewEdit(FGrpPaths, LM, GY, GW - 72, '');

  FBtnBrowse:= TButton.Create(FGrpPaths);
  FBtnBrowse.Parent := FGrpPaths;
  FBtnBrowse.Caption:= 'Browse...';
  FBtnBrowse.Left   := FEdExe.Left + FEdExe.Width + 4;
  FBtnBrowse.Top    := GY;
  FBtnBrowse.Width  := 68;
  FBtnBrowse.Height := EH;
  FBtnBrowse.Anchors:= [akTop, akRight];
  FBtnBrowse.OnClick:= BtnBrowseClick;
  Inc(GY, EH + 6);

  DLNewLabel(FGrpPaths, 'Database template (use <projdir>):', LM, GY);
  Inc(GY, 16);
  FEdDb:= DLNewEdit(FGrpPaths, LM, GY, GW, '');

  FOpenDlg:= TOpenDialog.Create(Self);
  FOpenDlg.Filter:= 'drag-lint.exe|drag-lint.exe|All files|*.*';

  { --- Workspace --- }
  FGrpWorkspace:= DLNewGroup(Self, 'Workspace', Y, GH + CH + 4);
  GY:= GH - 4;
  FCbWorkspace:= DLNewCheck(FGrpWorkspace, LM, GY, 'Enable workspace mode (auto-detect .drag-lint-workspace.json)', False);

  { --- Auto-compile --- }
  FGrpCompile:= DLNewGroup(Self, 'Auto-compile', Y, GH + CH * 5 + 4);
  GY:= GH - 4;
  FCbCompileOnSave    := DLNewCheck(FGrpCompile, LM, GY, 'Compile-check on save (out-of-process)'      , False); Inc(GY, CH);
  FCbCompileBuffer    := DLNewCheck(FGrpCompile, LM, GY, 'Compile the unsaved buffer on idle (ghost-check)', False); Inc(GY, CH);
  FCbCompileOnStartup := DLNewCheck(FGrpCompile, LM, GY, 'Compile once when the project opens'          , False); Inc(GY, CH);
  FCbCompileOnSwitch  := DLNewCheck(FGrpCompile, LM, GY, 'Compile when switching to a .pas file'        , False); Inc(GY, CH);
  FCbJumpToDiagnostics:= DLNewCheck(FGrpCompile, LM, GY, 'Jump to Diagnostics in Structure tree after compile', False);

  { --- Help (spec 2026-10-23 ide-help-line 3.1): a group on this page, not a
    fifth page -- no new frame class, so no HOWTO trap is re-entered. --- }
  FGrpHelp:= DLNewGroup(Self, 'Help', Y, GH + LABEL_H + EH + ROW_GAP + LABEL_H + GM);
  GW:= FGrpHelp.Width - LM * 2;
  GY:= GH - CAPTION_INSET;
  DLNewLabel(FGrpHelp, 'Help root (URL or folder):', LM, GY);
  Inc(GY, LABEL_H);
  FEdHelpRoot:= DLNewEdit(FGrpHelp, LM, GY, GW - BTN_W - BTN_GAP, '');
  FBtnHelpTest:= TButton.Create(FGrpHelp);
  FBtnHelpTest.Parent := FGrpHelp;
  FBtnHelpTest.Caption:= 'Test';
  FBtnHelpTest.Left   := FEdHelpRoot.Left + FEdHelpRoot.Width + BTN_GAP;
  FBtnHelpTest.Top    := GY;
  FBtnHelpTest.Width  := BTN_W;
  FBtnHelpTest.Height := EH;
  FBtnHelpTest.Anchors:= [akTop, akRight];
  FBtnHelpTest.OnClick:= BtnHelpTestClick;
  Inc(GY, EH + ROW_GAP);
  DLNewLabel(FGrpHelp, 'Default ' + DL_DEFAULT_HELP_ROOT + ' -- or a folder holding an offline copy of help\dl', LM, GY);
  { --- Field Repository (1.63 LK-MENU K7): a read-only line, the tier itself is a project setting. --- }
  FGrpRepo:= DLNewGroup(Self, 'Field Repository', Y, GH + LABEL_H + LABEL_H + GM);
  GY:= GH - CAPTION_INSET;
  DLNewLabel(FGrpRepo, 'Lookup tier: key fieldrepo.lookup.tier of drag-lint-project.json', LM, GY);
  Inc(GY, LABEL_H);
  DLNewLabel(FGrpRepo, '1 = TFDTable, 2 = TFDQuery, 3 = lookup layer; shown in the field dialog', LM, GY);
end; // procedure

procedure TDLGeneralOptionsFrame.LoadControls;
begin
  FEdExe              .Text   := FSettings.ExePath;
  FEdDb               .Text   := FSettings.DbPathTemplate;
  FCbWorkspace        .Checked:= FSettings.EnableWorkspaceMode;
  FCbCompileOnSave    .Checked:= FSettings.AutoCompileOnSave;
  FCbCompileBuffer    .Checked:= FSettings.AutoCompileBuffer;
  FCbCompileOnStartup .Checked:= FSettings.AutoCompileOnStartup;
  FCbCompileOnSwitch  .Checked:= FSettings.AutoCompileOnSwitch;
  FCbJumpToDiagnostics.Checked:= FSettings.AutoJumpToDiagnostics;
  FEdHelpRoot         .Text   := DLNormaliseHelpRoot(FSettings.HelpRoot);
end; // procedure

procedure TDLGeneralOptionsFrame.SaveControls(var ASettings: TDragLintSettings);
begin
  ASettings.ExePath              := FEdExe              .Text;
  ASettings.DbPathTemplate       := FEdDb               .Text;
  ASettings.EnableWorkspaceMode  := FCbWorkspace         .Checked;
  ASettings.AutoCompileOnSave    := FCbCompileOnSave     .Checked;
  ASettings.AutoCompileBuffer    := FCbCompileBuffer     .Checked;
  ASettings.AutoCompileOnStartup := FCbCompileOnStartup  .Checked;
  ASettings.AutoCompileOnSwitch  := FCbCompileOnSwitch   .Checked;
  ASettings.AutoJumpToDiagnostics:= FCbJumpToDiagnostics .Checked;
  ASettings.HelpRoot             := DLNormaliseHelpRoot(FEdHelpRoot.Text);
end; // procedure

procedure TDLGeneralOptionsFrame.BtnBrowseClick(Sender: TObject);
begin
  if FOpenDlg.Execute then FEdExe.Text:= FOpenDlg.FileName;
end;

{ Opens the all-features page of the root AS TYPED (not yet saved), so the
  user can check a folder before pressing OK. }
procedure TDLGeneralOptionsFrame.BtnHelpTestClick(Sender: TObject);
begin
  DLOpenHelpUrl(DLHelpAllUrl(DLNormaliseHelpRoot(FEdHelpRoot.Text)));
end;

{ ==================== TDLIndexerOptionsFrame ==================== }

procedure TDLIndexerOptionsFrame.BuildControls;
const
  LM = 8;
  GM = 8;
  GH = 28;
  CH = 22;
  EH = 24;
  MH = 90;  { IndexDbs memo height }
  LH = 320; { library-paths memo height: ~20 lines at the default font (grows with the window via akBottom) }
var
  Y : Integer;
  GY: Integer;
begin
  Width := 460;
  Height:= 320;
  Y     := GM;

  { --- Auto-index --- }
  FGrpAutoIndex:= DLNewGroup(Self, 'Auto-index', Y, GH + CH * 3 + 4);
  GY:= GH - 4;
  FCbAutoIndex    := DLNewCheck(FGrpAutoIndex, LM, GY, 'Auto-index project when .dproj opens', False); Inc(GY, CH);
  FCbAutoReindex  := DLNewCheck(FGrpAutoIndex, LM, GY, 'Auto-reindex on file save (.pas, .dpr, .dfm)', False); Inc(GY, CH);
  FCbScanLibraries:= DLNewCheck(FGrpAutoIndex, LM, GY, 'Scan libraries (RTL + DevExpress + browsing paths) on index', False);

  { --- Index databases --- }
  FGrpDbs:= DLNewGroup(Self, 'Index Databases', Y, GH + CH + MH + 12);  // dl:ok magic-literal@af1b -- REVIEWED 2026-12-18 LSPMANIFEST: bottom padding in pixels, as on every group of this page
  GY:= GH - 4;
  FCbIncludeLib  := DLNewCheck(FGrpDbs, LM, GY, 'Include exe-relative library database', False); Inc(GY, CH);

  DLNewLabel(FGrpDbs, 'Additional index databases (one path per line):', LM, GY);
  Inc(GY, 16);
  FMemoIndexDbs:= TMemo.Create(FGrpDbs);
  FMemoIndexDbs.Parent    := FGrpDbs;
  FMemoIndexDbs.Left      := LM;
  FMemoIndexDbs.Top       := GY;
  FMemoIndexDbs.Width     := FGrpDbs.Width - LM * 2;
  FMemoIndexDbs.Height    := MH;
  FMemoIndexDbs.ScrollBars:= ssVertical;
  FMemoIndexDbs.WordWrap  := False;
  FMemoIndexDbs.Anchors   := [akLeft, akTop, akRight];

  { --- Library indexing (read-only folders + scope + time warning) --- }
  Height:= Height + GH + EH + 16 + LH + 40 + GM;
  FGrpLibIndex:= DLNewGroup(Self, 'Library indexing', Y, GH + EH + 16 + LH + 40 + 4);
  { The IDE Options dialog hosts the frame with Align=alClient, so the frame
    grows with the window. Anchor this LAST group to the frame's bottom edge and
    give the folder memo akBottom so it stretches; the warning label pins to the
    group bottom. Net effect: the resolved-folders list resizes with the window. }
  FGrpLibIndex.Anchors:= [akLeft, akTop, akRight, akBottom];
  { Regression fix (Batch E): without a floor, the IDE Options dialog (a short
    ~450px client area) can shrink this LAST group below its design height,
    crushing the akTop+akBottom folder memo inside it to ~0 height. Floor the
    group at its own design height (GH + EH + 16 + LH + 40 + 4, same expression
    used to size it above) so it can grow but never collapse. }
  FGrpLibIndex.Constraints.MinHeight := GH + EH + 16 + LH + 40 + 4;
  GY:= GH - 4;

  DLNewLabel(FGrpLibIndex, 'Scope:', LM, GY + 4);
  FCbLibScope:= TComboBox.Create(FGrpLibIndex);
  FCbLibScope.Parent    := FGrpLibIndex;
  FCbLibScope.Left      := LM + 48;
  FCbLibScope.Top       := GY;
  FCbLibScope.Width     := FGrpLibIndex.Width - LM * 2 - 48;
  FCbLibScope.Style     := csDropDownList;
  FCbLibScope.Anchors   := [akLeft, akTop, akRight];
  FCbLibScope.Items.Add('Win32 + Win64 (Library + Browsing)');
  FCbLibScope.Items.Add('All platforms');
  FCbLibScope.ItemIndex := 0; { default: Win only }
  FCbLibScope.OnChange  := CbLibScopeChange;
  Inc(GY, EH);

  DLNewLabel(FGrpLibIndex, 'Resolved folders for the selected scope (read-only):', LM, GY);
  Inc(GY, 16);
  FMemoLibPaths:= TMemo.Create(FGrpLibIndex);
  FMemoLibPaths.Parent    := FGrpLibIndex;
  FMemoLibPaths.Left      := LM;
  FMemoLibPaths.Top       := GY;
  FMemoLibPaths.Width     := FGrpLibIndex.Width - LM * 2;
  FMemoLibPaths.Height    := LH;
  FMemoLibPaths.ReadOnly  := True;
  FMemoLibPaths.ScrollBars:= ssBoth;
  FMemoLibPaths.WordWrap  := False;
  { akBottom makes the folder list stretch vertically as the group (and the
    frame) grow with the Options window. }
  FMemoLibPaths.Anchors   := [akLeft, akTop, akRight, akBottom];
  { Regression fix (Batch E): the IDE hosts this frame Align=alClient and shrinks
    it to the (short) Options client area; with akBottom and no floor the memo's
    height collapsed to ~0 and the folder list rendered empty. A MinHeight floor
    keeps >= ~20 lines visible while still growing when the Options window is taller. }
  FMemoLibPaths.Constraints.MinHeight := LH;
  Inc(GY, LH + 4);

  FLblLibWarning:= DLNewLabel(FGrpLibIndex, 'Indexing the full library (RTL + DevExpress + browsing paths) can take several minutes.', LM, GY);
  FLblLibWarning.AutoSize  := False; { must be off for WordWrap to honor the fixed Width below }
  FLblLibWarning.Font.Style:= [fsBold];
  FLblLibWarning.Font.Color:= ThemeStatusColor(clMaroon);
  FLblLibWarning.WordWrap  := True;
  FLblLibWarning.Width     := FGrpLibIndex.Width - LM * 2;
  FLblLibWarning.Height    := 32;
  { Pinned to the group bottom (no akTop) so it stays just below the memo as the
    memo grows. }
  FLblLibWarning.Anchors   := [akLeft, akRight, akBottom];
end; // procedure

procedure TDLIndexerOptionsFrame.LoadControls;
var
  I: Integer;
begin
  FCbAutoIndex    .Checked:= FSettings.AutoIndex;
  FCbAutoReindex  .Checked:= FSettings.AutoReindexOnSave;
  FCbScanLibraries.Checked:= FSettings.ScanLibraries;
  FCbIncludeLib   .Checked:= FSettings.IncludeLibraryDb;
  FMemoIndexDbs.Lines.BeginUpdate;
  try
    FMemoIndexDbs.Lines.Clear;
    for I:= 0 to High(FSettings.IndexDbs) do FMemoIndexDbs.Lines.Add(FSettings.IndexDbs[I]);
  finally
    FMemoIndexDbs.Lines.EndUpdate;
  end; // try

  FCbLibScope.ItemIndex:= 0; { scope is display-only: always opens on the Win32+Win64 default }
  PopulateLibPaths(False);
end; // procedure

procedure TDLIndexerOptionsFrame.SaveControls(var ASettings: TDragLintSettings);
var
  I  : Integer;
  Line: string;
  N  : Integer;
begin
  ASettings.AutoIndex        := FCbAutoIndex    .Checked;
  ASettings.AutoReindexOnSave:= FCbAutoReindex  .Checked;
  ASettings.ScanLibraries    := FCbScanLibraries.Checked;
  ASettings.IncludeLibraryDb := FCbIncludeLib   .Checked;

  SetLength(ASettings.IndexDbs, 0);
  N:= 0;
  for I:= 0 to FMemoIndexDbs.Lines.Count - 1 do
  begin
    Line:= Trim(FMemoIndexDbs.Lines[I]);
    if Line = '' then Continue;
    SetLength(ASettings.IndexDbs, N + 1);
    ASettings.IndexDbs[N]:= Line;
    Inc(N);
  end;
end; // procedure

procedure TDLIndexerOptionsFrame.CbLibScopeChange(Sender: TObject);
begin
  PopulateLibPaths(FCbLibScope.ItemIndex = 1); { index 1 = "All platforms" }
end;

procedure TDLIndexerOptionsFrame.PopulateLibPaths(AAllPlatforms: Boolean);
var
  Resolver: TProjectResolver;
  Paths   : TArray<string>;
  P       : string;
begin
  FMemoLibPaths.Lines.BeginUpdate;
  try
    FMemoLibPaths.Lines.Clear;
    try
      Resolver:= TProjectResolver.Create;
      try
        Paths:= Resolver.ResolveLibraryPaths(AAllPlatforms);
      finally
        Resolver.Free;
      end; // try
      if Length(Paths) = 0 then
        FMemoLibPaths.Lines.Add('(no Library/Browsing paths found in the RAD Studio registry)')
      else
        for P in Paths do FMemoLibPaths.Lines.Add(P);
    except
      { Never raise into the Options UI: show a friendly placeholder instead
        of letting a registry/read failure blank the page or crash the IDE. }
      FMemoLibPaths.Lines.Clear;
      FMemoLibPaths.Lines.Add('(unable to resolve Library/Browsing paths)');
    end; // try
  finally
    FMemoLibPaths.Lines.EndUpdate;
  end; // try
end;

{ ==================== TDLLinterOptionsFrame ==================== }

procedure TDLLinterOptionsFrame.BuildControls;
const
  LM = 8;
  GM = 8;
  GH = 28;
  CH = 22;
  EH = 24;
var
  Y : Integer;
  GY: Integer;
begin
  Width := 460;
  Height:= 320;
  Y     := GM;

  { --- Diagnostics --- }
  FGrpDiag:= DLNewGroup(Self, 'Diagnostics', Y, GH + CH * 2 + 4);
  GY:= GH - 4;
  FCbDiag    := DLNewCheck(FGrpDiag, LM, GY, 'Enable Run Diagnostics', False); Inc(GY, CH);
  FCbAutoDiag:= DLNewCheck(FGrpDiag, LM, GY, 'Run diagnostics automatically on save', False);

  { --- Inline Markers --- }
  FGrpMarkers:= DLNewGroup(Self, 'Inline Markers', Y, GH + CH * 5 + 4);
  GY:= GH - 4;
  FCbInline    := DLNewCheck(FGrpMarkers, LM, GY, 'Enable inline markers (gutter + underline)', False); Inc(GY, CH);
  FCbErrInline := DLNewCheck(FGrpMarkers, LM + 16, GY, 'Show errors inline'  , False); Inc(GY, CH);
  FCbWarnInline:= DLNewCheck(FGrpMarkers, LM + 16, GY, 'Show warnings inline', False); Inc(GY, CH);
  FCbHintInline:= DLNewCheck(FGrpMarkers, LM + 16, GY, 'Show hints inline'   , False); Inc(GY, CH);
  FCbInfoInline:= DLNewCheck(FGrpMarkers, LM + 16, GY, 'Show info inline'    , False);

  { --- Doc generation (drag-lint.json) --- }
  Height:= Height + GH + EH + GM;
  FGrpDocs:= DLNewGroup(Self, DOC_GROUP_CAPTION, Y, GH + EH + 4);  // dl:ok magic-literal@386a -- REVIEWED 2026-12-18 v170b PLUGIN: the group's bottom inset, as on every DLNewGroup line of this frame; only the caption changed
  GY:= GH - 4;
  DLNewLabel(FGrpDocs, 'Max return cases (docs.max_return_cases):', LM, GY);
  FEdMaxReturnCases:= TSpinEdit.Create(FGrpDocs);
  FEdMaxReturnCases.Parent  := FGrpDocs;
  FEdMaxReturnCases.Left    := FGrpDocs.Width - LM - 80;
  FEdMaxReturnCases.Top     := GY - 2;
  FEdMaxReturnCases.Width   := 80;
  FEdMaxReturnCases.MinValue:= 0;
  FEdMaxReturnCases.MaxValue:= 9999;
  FEdMaxReturnCases.Value   := 20;
  FEdMaxReturnCases.Anchors := [akTop, akRight];

  { --- Lint rules (routes to the dock; the rule catalog is per-project) --- }
  FGrpRules:= DLNewGroup(Self, 'Lint rules', Y, GH + 34 + EH + 4);
  GY:= GH - 4;
  DLNewLabel(FGrpRules,
    'The full list of lint rules -- enable/disable, severity, and auto-fix --', LM, GY); Inc(GY, LABEL_ROW_H);
  DLNewLabel(FGrpRules,
    'is edited per project on the drag-lint dock''s Lint Options tab.', LM, GY); Inc(GY, 22);
  FBtnEditRules:= TButton.Create(FGrpRules);
  FBtnEditRules.Parent := FGrpRules;
  FBtnEditRules.Left   := LM;
  FBtnEditRules.Top    := GY;
  FBtnEditRules.Width  := 180;
  FBtnEditRules.Height := EH;
  FBtnEditRules.Caption:= 'Edit lint rules...';
  FBtnEditRules.OnClick:= BtnEditRulesClick;
end; // procedure

procedure TDLLinterOptionsFrame.LoadControls;
begin
  FCbDiag      .Checked:= FSettings.EnableDiagnostics;
  FCbAutoDiag  .Checked:= FSettings.AutoDiagnosticsOnSave;
  FCbInline    .Checked:= FSettings.EnableInlineMarkers;
  FCbErrInline .Checked:= FSettings.ShowErrorsInline;
  FCbWarnInline.Checked:= FSettings.ShowWarningsInline;
  FCbHintInline.Checked:= FSettings.ShowHintsInline;
  FCbInfoInline.Checked:= FSettings.ShowInfoInline;
end; // procedure

procedure TDLLinterOptionsFrame.SaveControls(var ASettings: TDragLintSettings);
begin
  ASettings.EnableDiagnostics    := FCbDiag      .Checked;
  ASettings.AutoDiagnosticsOnSave:= FCbAutoDiag  .Checked;
  ASettings.EnableInlineMarkers  := FCbInline    .Checked;
  ASettings.ShowErrorsInline     := FCbErrInline .Checked;
  ASettings.ShowWarningsInline   := FCbWarnInline.Checked;
  ASettings.ShowHintsInline      := FCbHintInline.Checked;
  ASettings.ShowInfoInline       := FCbInfoInline.Checked;
end; // procedure

{ ---- manifest-backed max_return_cases (docs.max_return_cases, NOT registry) ---- }

function TDLLinterOptionsFrame.ManifestPathForWrite: string;
var
  ProjDir   : string            ;
  ExeDir    : string            ;
  Exe       : string            ;
begin
  { Project-scoped first: if a project is open, the manifest we read/write
    lives beside its .dproj as the DOTTED ".drag-lint.json" -- this matches
    the LOCAL override the CLI/AutoDoc walk up from the start dir to find
    (see TManifestIO.Load), and keeps the edit scoped to that project. The
    UNDOTTED "drag-lint.json" is read by the CLI ONLY as the global config
    beside drag-lint.exe (see the no-project branch below), so it must never
    be used for the per-project case. }
  ProjDir:= DLHostContext.ActiveProjectDir; { R18: IDE -> active project's folder; DL Console -> its open project }

  if ProjDir <> '' then Exit(ProjDir + '.drag-lint.json');

  { No project open: write the GLOBAL manifest beside the REAL drag-lint.exe --
    resolved via DragLintExe (the same resolver every plugin spawn site uses),
    NOT ParamStr(0) (which is the IDE's bds.exe dir and is not where the CLI
    reads its global config). FSettings.ExePath is blank by default. }
  ExeDir:= ExtractFilePath(FSettings.ExePath);
  if ExeDir = '' then
  begin
    ResolveEngine(Exe); { path only -- the manifest is written beside the exe, nothing is spawned }
    ExeDir:= ExtractFilePath(Exe);
  end;
  Result:= PluginManifestWriteTarget(ExeDir); { layout v2 phase 3: the file the engine reads }
end;

function TDLLinterOptionsFrame.ReadMaxReturnCases: Integer;
const
  DEFAULT_MAX_RETURN_CASES = 20;
var
  Path : string;
  Root : TJSONValue ;
  Docs : TJSONValue ;
  Num  : TJSONValue ;
begin
  Result:= DEFAULT_MAX_RETURN_CASES;
  Path:= ManifestPathForWrite;
  if (Path = '') or not TFile.Exists(Path) then Exit;
  Root:= nil;
  try
    try
      Root:= TJSONObject.ParseJSONValue(TSourceFile.ReadSettings(Path));
    except
      Exit; { malformed manifest: show the default rather than raising in Options UI }
    end; // try
    if not (Root is TJSONObject) then Exit;
    { Both casts are LOAD-BEARING -- see the note in LintOptionsFrame.ParseCatalog.
      Root and Docs are statically TJSONValue, whose GetValue is GENERIC; the
      `is TJSONObject` guards narrow the value, not the static type. An autofix
      removed all three of these in 41134be and left the package unbuildable. }
    Docs:= TJSONObject(Root).GetValue('docs');
    if not (Docs is TJSONObject) then Exit;
    Num:= TJSONObject(Docs).GetValue('max_return_cases');
    if Num is TJSONNumber then Result:= TJSONNumber(Num).AsInt;
  finally
    Root.Free;
  end; // try
end;

procedure TDLLinterOptionsFrame.WriteMaxReturnCases(AValue: Integer);
var
  Path    : string;
  Parsed  : TJSONValue ;
  Root    : TJSONObject;
  DocsVal : TJSONValue ;
  Docs    : TJSONObject;
  OldPair : TJSONPair  ;
begin
  Path:= ManifestPathForWrite;
  if Path = '' then Exit;

  Root:= nil;
  try
    if TFile.Exists(Path) then
    begin
      Parsed:= nil;
      var Text: string:= TSourceFile.ReadSettings(Path); { 2.7 LOCK27: outside the try -- a file that cannot be read is never overwritten }
      try
        Parsed:= TJSONObject.ParseJSONValue(Text);
      except
        Parsed:= nil; { malformed manifest text: fall through to a fresh object }
      end; // try
      if Parsed is TJSONObject then
        Root:= TJSONObject(Parsed)
      else
        Parsed.Free; { either nil (no-op) or a non-object JSON value we cannot use }
    end; // if
    if Root = nil then Root:= TJSONObject.Create; { no file yet, or unparsable: start fresh }

    { Ensure a "docs" object exists, reusing it if present so every OTHER
      docs.* key (and every other top-level key) survives untouched. }
    DocsVal:= Root.GetValue('docs');
    if DocsVal is TJSONObject then
      Docs:= TJSONObject(DocsVal)
    else
    begin
      Docs:= TJSONObject.Create;
      Root.AddPair('docs', Docs);
    end; // if

    { TJSONObject has no in-place "set" -- remove any existing pair first so a
      repeated Save never leaves two max_return_cases pairs behind. }
    OldPair:= Docs.RemovePair('max_return_cases');
    OldPair.Free; { RemovePair returns nil if absent; TObject(nil).Free is a no-op }
    Docs.AddPair('max_return_cases', TJSONNumber.Create(AValue));

    { THAT COMMENT USED TO SAY THIS MATCHED TManifestIO.Save BYTE-FOR-BYTE.
      It was the reverse of the truth: Save uses Format(2) and GetBytes
      SPECIFICALLY to avoid a BOM, and says so at length. This wrote
      Root.ToJSON through TEncoding.UTF8 -- minified onto one line, BOM at
      byte 0. Opening Tools > Options and pressing OK was enough: on
      2026-08-27 it collapsed the 313-line manifest to a single 5 KB line.
      No data was lost, which is exactly why nobody noticed sooner.
      One writer now, in the unit that documents why. }
    WriteJsonFileAtomic(Path, Root);
  finally
    Root.Free;
  end; // try
end;

procedure TDLLinterOptionsFrame.Load;
begin
  inherited Load; { registry checkboxes via LoadControls, then ShowFilePart }
end;

procedure TDLLinterOptionsFrame.ShowFilePart(pReadable: Boolean);
begin
  FReadMaxReturnCases:= ReadMaxReturnCases;
  FEdMaxReturnCases.Value:= FReadMaxReturnCases;
  FEdMaxReturnCases.Enabled:= pReadable;
end;

function TDLLinterOptionsFrame.FilePartKeys: TArray<string>;
begin
  Result:= ['docs'];
end;

function TDLLinterOptionsFrame.FilePartPath: string;
begin
  Result:= ManifestPathForWrite;
end;

function TDLLinterOptionsFrame.FilePartEdited: Boolean;
begin
  Result:= FEdMaxReturnCases.Value <> FReadMaxReturnCases;
end;

procedure TDLLinterOptionsFrame.WriteFilePart;
begin
  if not MayWriteFile then Exit;
  WriteMaxReturnCases(FEdMaxReturnCases.Value);
  FReadMaxReturnCases:= FEdMaxReturnCases.Value;
  FilePartSaved;
end;

procedure TDLLinterOptionsFrame.Save;
begin
  inherited Save; { registry checkboxes via SaveControls }
  WriteFilePart;
end;

procedure TDLLinterOptionsFrame.BtnEditRulesClick(Sender: TObject);
begin
  { The rule catalog is per-project and lives on the dock's Lint Options
    tab -- open it there (same surface as the Project Rules right-click). }
  DLHostContext.ShowRuleCatalog; { R18: IDE -> dock Lint Options tab; a host without a catalog view does nothing }
end;

{ ==================== TDLEditorOptionsFrame ==================== }

procedure TDLEditorOptionsFrame.BuildControls;
const
  LM = 8;
  GM = 8;
  GH = 28;
  CH = 22;
var
  Y : Integer;
  GY: Integer;
begin
  Width := 460;
  Height:= 220;
  Y     := GM;

  FGrpFeatures:= DLNewGroup(Self, 'Feature Toggles', Y, GH + CH * 6 + 4);
  GY:= GH - 4;
  FCbHover       := DLNewCheck(FGrpFeatures, LM, GY, 'Enable Hover at Cursor'                    , False); Inc(GY, CH);
  FCbHoverTooltip:= DLNewCheck(FGrpFeatures, LM, GY, 'Enable hover tooltip (caret-based, 600ms dwell)', False); Inc(GY, CH);
  FCbCompletion  := DLNewCheck(FGrpFeatures, LM, GY, 'Enable Show Completion'                    , False); Inc(GY, CH);
  FCbSignature   := DLNewCheck(FGrpFeatures, LM, GY, 'Enable Show Signature Help'                , False); Inc(GY, CH);
  FCbCodeLens    := DLNewCheck(FGrpFeatures, LM, GY, 'Enable inline code lens ([N callers] next to method declarations)', False); Inc(GY, CH);
  FCbBarGuard    := DLNewCheck(FGrpFeatures, LM, GY, 'Protect the editor''s status bar while it paints (off: after a restart)', False);
end; // procedure

procedure TDLEditorOptionsFrame.LoadControls;
begin
  FCbHover       .Checked:= FSettings.EnableHover;
  FCbHoverTooltip.Checked:= FSettings.EnableHoverTooltip;
  FCbCompletion  .Checked:= FSettings.EnableCompletion;
  FCbSignature   .Checked:= FSettings.EnableSignature;
  FCbCodeLens    .Checked:= FSettings.EnableCodeLens;
  FCbBarGuard    .Checked:= FSettings.GuardEditorStatusBar;
end; // procedure

procedure TDLEditorOptionsFrame.SaveControls(var ASettings: TDragLintSettings);
begin
  ASettings.EnableHover        := FCbHover       .Checked;
  ASettings.EnableHoverTooltip := FCbHoverTooltip.Checked;
  ASettings.EnableCompletion   := FCbCompletion  .Checked;
  ASettings.EnableSignature    := FCbSignature   .Checked;
  ASettings.EnableCodeLens     := FCbCodeLens    .Checked;
  ASettings.GuardEditorStatusBar:= FCbBarGuard   .Checked;
end; // procedure

end.
