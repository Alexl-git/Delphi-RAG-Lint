unit DragLint.Plugin.AboutForm;

{ Session 27 (2026-08-17): the drag-lint About / status window.

  Why a new unit rather than an extension of DragLint.Plugin.About: that unit
  registers the IDE's own Help > About entry through
  IOTAAboutBoxServices.AddPluginInfo, whose only payload is a description
  STRING. It cannot host a button, colour a failing component red, or refresh.
  Those are the whole point here, so this is a real VCL form and the two units
  stay separate -- About.pas keeps owning the IDE splash/About entry.

  Every fact shown here comes from DragLint.Plugin.Diagnose. That separation is
  deliberate and load-bearing: an earlier draft of this window computed its own
  version/connection/index strings, which meant the same questions had two
  answers that could drift apart -- the exact failure DbResolver's own header
  was written about in v0.40.3. One data layer, two renderers (this form and
  the copyable text report).

  Built entirely in code via CreateNew (no .dfm), matching every other form in
  this plugin. A design-time package that ships a form WITH a .dfm must also
  ship the resource or it fails at runtime with EResNotFound -- see
  Delphi_IDE_OptionsPage_HOWTO.md. CreateNew sidesteps that class of failure. }

interface

uses
  System.Classes
  , Vcl.Controls
  , Vcl.Forms
  , Vcl.StdCtrls
  , Vcl.ExtCtrls
  , DragLint.Plugin.CliAsync
  ;

type
  /// <summary>Modeless status window: versions, connection health, indexes in
  /// use, configuration warnings, process footprint, and the diagnostic actions
  /// moved off the main menu.</summary>
  /// <remarks>
  /// Singleton -- use ShowAboutDialog. Freed from this unit's
  /// finalization so nothing survives a package unload.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DragLint.Plugin.AboutForm.pas) ?, DragLint.Plugin.AboutForm.ShowAboutDialog (DragLint.Plugin.AboutForm.pas), DragLint.Plugin.AboutForm.TDragLintAboutForm.Create (DragLint.Plugin.AboutForm.pas)</para>
  /// <para>Used in units: DragLint.Plugin.AboutForm</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDragLintAboutForm = class(TForm)
    strict private
      FScroll   : TScrollBox;
      FButtons  : TPanel    ;
      FStatusBar: TLabel    ;
      FNextTop  : Integer   ;
      { Bottom-bar action wrappers: created once in BuildButtons, live as long as
        the form. }
      FWrappers : TList     ;
      { Fix-button invokers: recreated by every BuildContent, so they are freed
        by ClearContent alongside the controls that point at them. Keeping these
        in FWrappers would accumulate one dead object per row per refresh, and
        the window refreshes after every applied fix. }
      FRowObjs  : TList     ;
      FInfoRun  : TCliRunSlot; { the engine info request in flight }
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.AboutForm.TDragLintAboutForm.Create (DragLint.Plugin.AboutForm.pas), DragLint.Plugin.AboutForm.TDragLintAboutForm.DoAfterFix (DragLint.Plugin.AboutForm.pas), DragLint.Plugin.AboutForm.TDragLintAboutForm.DoRefresh (DragLint.Plugin.AboutForm.pas), DragLint.Plugin.AboutForm.TDragLintAboutForm.Rebuild (DragLint.Plugin.AboutForm.pas)</para>
      /// <para>Calls: DragLint.Plugin.Diagnose.RefreshEngineInfo, DragLint.Plugin.Theme.ThemedColor</para>
      /// <para>Reads: FStatusBar, FInfoRun</para>
      /// <seealso cref="DragLint.Plugin.Diagnose.RefreshEngineInfo"/>
      /// <seealso cref="DragLint.Plugin.Theme.ThemedColor"/>
      /// <seealso cref="DragLint.Plugin.AboutForm.TDragLintAboutForm.AddButton"/>
      /// <seealso cref="DragLint.Plugin.AboutForm.TDragLintAboutForm.AddProcButton"/>
      /// <seealso cref="DragLint.Plugin.AboutForm.TDragLintAboutForm.BuildButtons"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure BuildContent;
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.AboutForm.TDragLintAboutForm.BuildContent (DragLint.Plugin.AboutForm.pas)</para>
      /// <para>Calls: DragLint.Plugin.AboutForm.TDragLintAboutForm.ClearContent, DragLint.Plugin.AboutForm.TDragLintAboutForm.RenderContent.RenderGroup, DragLint.Plugin.Diagnose.DiagConfiguration, DragLint.Plugin.Diagnose.DiagConnections, DragLint.Plugin.Diagnose.DiagIndexes, DragLint.Plugin.Diagnose.DiagProcess, DragLint.Plugin.Diagnose.DiagRelatedTools, DragLint.Plugin.Diagnose.DiagVersions, DragLint.Plugin.Diagnose.HasProblem, DragLint.Plugin.Theme.ThemedStatusColor, ThemedColor</para>
      /// <para>Reads: FScroll, FNextTop, FStatusBar   Writes: FNextTop</para>
      /// <para>UI thread only -- touches Screen</para>
      /// <seealso cref="DragLint.Plugin.AboutForm.TDragLintAboutForm.ClearContent"/>
      /// <seealso cref="DragLint.Plugin.AboutForm.TDragLintAboutForm.RenderContent.RenderGroup"/>
      /// <seealso cref="DragLint.Plugin.Diagnose.DiagConfiguration"/>
      /// <seealso cref="DragLint.Plugin.Diagnose.DiagConnections"/>
      /// <seealso cref="DragLint.Plugin.Diagnose.DiagIndexes"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure RenderContent;
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.AboutForm.TDragLintAboutForm.Destroy (DragLint.Plugin.AboutForm.pas), DragLint.Plugin.AboutForm.TDragLintAboutForm.RenderContent (DragLint.Plugin.AboutForm.pas)</para>
      /// <para>Calls: TObject</para>
      /// <para>Reads: FScroll, FRowObjs   Writes: FNextTop</para>
      /// <seealso cref="DragLint.Plugin.AboutForm.TDragLintAboutForm.AddButton"/>
      /// <seealso cref="DragLint.Plugin.AboutForm.TDragLintAboutForm.AddProcButton"/>
      /// <seealso cref="DragLint.Plugin.AboutForm.TDragLintAboutForm.BuildButtons"/>
      /// <seealso cref="DragLint.Plugin.AboutForm.TDragLintAboutForm.BuildContent"/>
      /// <seealso cref="DragLint.Plugin.AboutForm.TDragLintAboutForm.Create"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure ClearContent;
      /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.AboutForm.TDragLintAboutForm.BuildButtons (DragLint.Plugin.AboutForm.pas)</para>
      /// <para>Calls: DragLint.Plugin.AboutForm.TDragLintAboutForm.BuildContent</para>
      /// <seealso cref="DragLint.Plugin.AboutForm.TDragLintAboutForm.BuildContent"/>
      /// <seealso cref="DragLint.Plugin.AboutForm.TDragLintAboutForm.AddButton"/>
      /// <seealso cref="DragLint.Plugin.AboutForm.TDragLintAboutForm.AddProcButton"/>
      /// <seealso cref="DragLint.Plugin.AboutForm.TDragLintAboutForm.BuildButtons"/>
      /// <seealso cref="DragLint.Plugin.AboutForm.TDragLintAboutForm.ClearContent"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure DoRefresh   (Sender: TObject);
      /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.AboutForm.TDragLintAboutForm.BuildButtons (DragLint.Plugin.AboutForm.pas)</para>
      /// <para>Calls: DragLint.Plugin.AboutForm.ShowTextReport, DragLint.Plugin.Diagnose.BuildDiagnoseReport, DragLint.Plugin.Diagnose.RefreshEngineInfo</para>
      /// <para>Reads: FStatusBar, FInfoRun</para>
      /// <seealso cref="DragLint.Plugin.AboutForm.ShowTextReport"/>
      /// <seealso cref="DragLint.Plugin.Diagnose.BuildDiagnoseReport"/>
      /// <seealso cref="DragLint.Plugin.Diagnose.RefreshEngineInfo"/>
      /// <seealso cref="DragLint.Plugin.AboutForm.TDragLintAboutForm.AddButton"/>
      /// <seealso cref="DragLint.Plugin.AboutForm.TDragLintAboutForm.AddProcButton"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure DoDiagnose  (Sender: TObject);
      /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.AboutForm.TDragLintAboutForm.BuildButtons (DragLint.Plugin.AboutForm.pas)</para>
      /// <para>Calls: DragLint.Plugin.Diagnose.BuildDiagnoseReport, DragLint.Plugin.Diagnose.RefreshEngineInfo, DragLint.Plugin.Theme.ThemedColor</para>
      /// <para>Reads: FStatusBar, FInfoRun</para>
      /// <seealso cref="DragLint.Plugin.Diagnose.BuildDiagnoseReport"/>
      /// <seealso cref="DragLint.Plugin.Diagnose.RefreshEngineInfo"/>
      /// <seealso cref="DragLint.Plugin.Theme.ThemedColor"/>
      /// <seealso cref="DragLint.Plugin.AboutForm.TDragLintAboutForm.AddButton"/>
      /// <seealso cref="DragLint.Plugin.AboutForm.TDragLintAboutForm.AddProcButton"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure DoCopyReport(Sender: TObject);
      /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.AboutForm.TDragLintAboutForm.BuildButtons (DragLint.Plugin.AboutForm.pas)</para>
      /// <seealso cref="DragLint.Plugin.AboutForm.TDragLintAboutForm.AddButton"/>
      /// <seealso cref="DragLint.Plugin.AboutForm.TDragLintAboutForm.AddProcButton"/>
      /// <seealso cref="DragLint.Plugin.AboutForm.TDragLintAboutForm.BuildButtons"/>
      /// <seealso cref="DragLint.Plugin.AboutForm.TDragLintAboutForm.BuildContent"/>
      /// <seealso cref="DragLint.Plugin.AboutForm.TDragLintAboutForm.ClearContent"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure DoCloseClick(Sender: TObject);
      /// <summary><!-- drag-lint:auto sum -->UNKNOWN IS REPORTED AS UNKNOWN. Offline,
      /// rate-limited or renamed repo all render as "unknown", never as "up to date" --
      /// the latter is the one answer a user will not re-check, and it is the answer they
      /// would act on.</summary>
      /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.AboutForm.TDragLintAboutForm.BuildButtons (DragLint.Plugin.AboutForm.pas)</para>
      /// <para>Calls: DragLint.Plugin.AboutForm.ShowTextReport, DragLint.Plugin.Updates.FetchLatestReleaseTag, DragLint.Plugin.Updates.FileVersionOf, DragLint.Plugin.Updates.FindKnownPackagePath, DragLint.Plugin.Updates.FindYadfTool, DragLint.Plugin.Updates.IsUpdateAvailable, Format, SameText</para>
      /// <para>UI thread only -- touches Screen</para>
      /// <seealso cref="DragLint.Plugin.AboutForm.ShowTextReport"/>
      /// <seealso cref="DragLint.Plugin.Updates.FetchLatestReleaseTag"/>
      /// <seealso cref="DragLint.Plugin.Updates.FileVersionOf"/>
      /// <seealso cref="DragLint.Plugin.Updates.FindKnownPackagePath"/>
      /// <seealso cref="DragLint.Plugin.Updates.FindYadfTool"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure DoCheckUpdates(Sender: TObject);
      /// <summary><!-- drag-lint:auto sum -->Opens the website in the default browser.
      /// Explicit click only -- like Check for Updates, nothing here reaches the network
      /// because the window opened.</summary>
      /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.AboutForm.TDragLintAboutForm.BuildButtons (DragLint.Plugin.AboutForm.pas), DragLint.Plugin.AboutForm.TDragLintAboutForm.RenderContent (DragLint.Plugin.AboutForm.pas)</para>
      /// <para>Calls: PChar, ShellExecute</para>
      /// <seealso cref="DragLint.Plugin.AboutForm.TDragLintAboutForm.AddButton"/>
      /// <seealso cref="DragLint.Plugin.AboutForm.TDragLintAboutForm.AddProcButton"/>
      /// <seealso cref="DragLint.Plugin.AboutForm.TDragLintAboutForm.BuildButtons"/>
      /// <seealso cref="DragLint.Plugin.AboutForm.TDragLintAboutForm.BuildContent"/>
      /// <seealso cref="DragLint.Plugin.AboutForm.TDragLintAboutForm.ClearContent"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure DoOpenWebsite (Sender: TObject);
      /// <param name="Sender"><!-- drag-lint:auto type -->TObject</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.AboutForm.TDragLintAboutForm.RenderContent.RenderGroup (DragLint.Plugin.AboutForm.pas)</para>
      /// <para>Calls: DragLint.Plugin.AboutForm.TDragLintAboutForm.BuildContent, DragLint.Plugin.Theme.ThemedStatusColor</para>
      /// <para>Reads: FStatusBar</para>
      /// <seealso cref="DragLint.Plugin.AboutForm.TDragLintAboutForm.BuildContent"/>
      /// <seealso cref="DragLint.Plugin.Theme.ThemedStatusColor"/>
      /// <seealso cref="DragLint.Plugin.AboutForm.TDragLintAboutForm.AddButton"/>
      /// <seealso cref="DragLint.Plugin.AboutForm.TDragLintAboutForm.AddProcButton"/>
      /// <seealso cref="DragLint.Plugin.AboutForm.TDragLintAboutForm.BuildButtons"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure DoAfterFix  (Sender: TObject);
      /// <param name="ACaption"><!-- drag-lint:auto type -->const string</param>
      /// <param name="AHandler"><!-- drag-lint:auto type -->TNotifyEvent</param>
      /// <param name="ALeft"><!-- drag-lint:auto type -->var Integer</param>
      /// <param name="ATop"><!-- drag-lint:auto type -->var Integer</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.AboutForm.TDragLintAboutForm.AddProcButton (DragLint.Plugin.AboutForm.pas), DragLint.Plugin.AboutForm.TDragLintAboutForm.BuildButtons (DragLint.Plugin.AboutForm.pas)</para>
      /// <para>Reads: FButtons</para>
      /// <para>Mutates: ALeft (var), ATop (var)</para>
      /// <seealso cref="DragLint.Plugin.AboutForm.TDragLintAboutForm.AddProcButton"/>
      /// <seealso cref="DragLint.Plugin.AboutForm.TDragLintAboutForm.BuildButtons"/>
      /// <seealso cref="DragLint.Plugin.AboutForm.TDragLintAboutForm.BuildContent"/>
      /// <seealso cref="DragLint.Plugin.AboutForm.TDragLintAboutForm.ClearContent"/>
      /// <seealso cref="DragLint.Plugin.AboutForm.TDragLintAboutForm.Create"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure AddButton(const ACaption: string; AHandler: TNotifyEvent;
                          var ALeft: Integer; var ATop: Integer);
      /// <param name="ACaption"><!-- drag-lint:auto type -->const string</param>
      /// <param name="AProc"><!-- drag-lint:auto type -->Pointer</param>
      /// <param name="ALeft"><!-- drag-lint:auto type -->var Integer</param>
      /// <param name="ATop"><!-- drag-lint:auto type -->var Integer</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.AboutForm.TDragLintAboutForm.BuildButtons (DragLint.Plugin.AboutForm.pas)</para>
      /// <para>Calls: DragLint.Plugin.AboutForm.TDLActionWrapper.Click, DragLint.Plugin.AboutForm.TDLActionWrapper.Create, DragLint.Plugin.AboutForm.TDragLintAboutForm.AddButton, TDLPlainProc</para>
      /// <para>Reads: FWrappers</para>
      /// <seealso cref="DragLint.Plugin.AboutForm.TDLActionWrapper.Click"/>
      /// <seealso cref="DragLint.Plugin.AboutForm.TDLActionWrapper.Create"/>
      /// <seealso cref="DragLint.Plugin.AboutForm.TDragLintAboutForm.AddButton"/>
      /// <seealso cref="DragLint.Plugin.AboutForm.TDragLintAboutForm.BuildButtons"/>
      /// <seealso cref="DragLint.Plugin.AboutForm.TDragLintAboutForm.BuildContent"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure AddProcButton(const ACaption: string; AProc: Pointer;
                              var ALeft: Integer; var ATop: Integer);
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.AboutForm.TDragLintAboutForm.Create (DragLint.Plugin.AboutForm.pas)</para>
      /// <para>Calls: DragLint.Plugin.AboutForm.TDragLintAboutForm.AddButton, DragLint.Plugin.AboutForm.TDragLintAboutForm.AddProcButton</para>
      /// <seealso cref="DragLint.Plugin.AboutForm.TDragLintAboutForm.AddButton"/>
      /// <seealso cref="DragLint.Plugin.AboutForm.TDragLintAboutForm.AddProcButton"/>
      /// <seealso cref="DragLint.Plugin.AboutForm.TDragLintAboutForm.BuildContent"/>
      /// <seealso cref="DragLint.Plugin.AboutForm.TDragLintAboutForm.ClearContent"/>
      /// <seealso cref="DragLint.Plugin.AboutForm.TDragLintAboutForm.Create"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure BuildButtons;
    public
      /// <summary><!-- drag-lint:auto sum -->---- TDragLintAboutForm ----</summary>
      /// <param name="AOwner"><!-- drag-lint:auto type -->TComponent</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.AboutForm.ShowAboutDialog (DragLint.Plugin.AboutForm.pas)</para>
      /// <para>Calls: CreateNew, DragLint.Plugin.AboutForm.TDragLintAboutForm.BuildButtons, DragLint.Plugin.AboutForm.TDragLintAboutForm.BuildContent, DragLint.Plugin.Theme.ApplyIdeTheme, DragLint.Plugin.Theme.ThemedColor</para>
      /// <para>constructor</para>
      /// <para>Reads: FButtons, FStatusBar, FScroll   Writes: FWrappers, FRowObjs, FButtons, FStatusBar, FScroll, FInfoRun</para>
      /// <para>Directives: override</para>
      /// <seealso cref="DragLint.Plugin.AboutForm.TDragLintAboutForm.BuildButtons"/>
      /// <seealso cref="DragLint.Plugin.AboutForm.TDragLintAboutForm.BuildContent"/>
      /// <seealso cref="DragLint.Plugin.Theme.ApplyIdeTheme"/>
      /// <seealso cref="DragLint.Plugin.Theme.ThemedColor"/>
      /// <seealso cref="DragLint.Plugin.AboutForm.TDragLintAboutForm.AddButton"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      constructor Create(AOwner: TComponent); override;
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: DragLint.Plugin.AboutForm.TDragLintAboutForm.ClearContent, FreeAndNil, TObject</para>
      /// <para>Reads: FInfoRun, FRowObjs, FWrappers</para>
      /// <para>Directives: override</para>
      /// <seealso cref="DragLint.Plugin.AboutForm.TDragLintAboutForm.ClearContent"/>
      /// <seealso cref="DragLint.Plugin.AboutForm.TDragLintAboutForm.AddButton"/>
      /// <seealso cref="DragLint.Plugin.AboutForm.TDragLintAboutForm.AddProcButton"/>
      /// <seealso cref="DragLint.Plugin.AboutForm.TDragLintAboutForm.BuildButtons"/>
      /// <seealso cref="DragLint.Plugin.AboutForm.TDragLintAboutForm.BuildContent"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      destructor Destroy; override;
      /// <summary>Re-reads every diagnostic group and repaints.</summary>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.AboutForm.ShowAboutDialog (DragLint.Plugin.AboutForm.pas)</para>
      /// <para>Calls: DragLint.Plugin.AboutForm.TDragLintAboutForm.BuildContent</para>
      /// <seealso cref="DragLint.Plugin.AboutForm.TDragLintAboutForm.BuildContent"/>
      /// <seealso cref="DragLint.Plugin.AboutForm.TDragLintAboutForm.AddButton"/>
      /// <seealso cref="DragLint.Plugin.AboutForm.TDragLintAboutForm.AddProcButton"/>
      /// <seealso cref="DragLint.Plugin.AboutForm.TDragLintAboutForm.BuildButtons"/>
      /// <seealso cref="DragLint.Plugin.AboutForm.TDragLintAboutForm.ClearContent"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure Rebuild;
  end;

/// <summary>Shows (creating if needed) the About / status window.</summary>
/// <remarks>
/// Main thread only. Cheap: no database is opened -- see the
/// performance contract in DragLint.Plugin.Diagnose.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.Editor.InvokeAbout (DragLint.Plugin.Editor.pas)</para>
/// <para>Calls: DragLint.Plugin.AboutForm.TDragLintAboutForm.Create, DragLint.Plugin.AboutForm.TDragLintAboutForm.Rebuild</para>
/// <seealso cref="DragLint.Plugin.AboutForm.TDragLintAboutForm.Create"/>
/// <seealso cref="DragLint.Plugin.AboutForm.TDragLintAboutForm.Rebuild"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure ShowAboutDialog;

/// <summary>Closes and frees the About window if it is open.</summary>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.Editor.UnregisterDragLintMenu (DragLint.Plugin.Editor.pas)</para>
/// <para>Calls: FreeAndNil</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure CloseAboutDialog;

implementation

uses
  DragLint.Plugin.Telemetry,
  System.SysUtils
  , Winapi.Windows
  , Vcl.Graphics
  , Vcl.Clipbrd
  , Vcl.Dialogs
  , DragLint.Plugin.Diagnose
  , DragLint.Plugin.Updates
  , DragLint.Plugin.Theme
  , DragLint.Plugin.Editor
  , Winapi.ShellAPI
  , DragLint.Plugin.ThemeHook
  ;

type
  { Editor.pas's Invoke* actions are UNIT-LEVEL procedures, and TNotifyEvent is a
    method POINTER -- the two are not assignment-compatible, which is why a
    direct assignment fails with E2009 "method pointer and regular procedure".
    Editor.pas solves this for menus with TMenuActionWrapper; this is the same
    trick for buttons. Wrappers are owned by the form and freed with it, so
    nothing is left pointing into an unloaded BPL. }
  TDLPlainProc = procedure(Sender: TObject);

  TDLActionWrapper = class
    strict private
      FProc: TDLPlainProc;
    public
      constructor Create(AProc: TDLPlainProc);
      procedure Click(Sender: TObject);
  end;

  { Same problem for the report dialog's Copy button, which must capture the
    report text: an anonymous method cannot be assigned to OnClick either. }
  TDLTextCopier = class
    strict private
      FText: string;
    public
      constructor Create(const AText: string);
      procedure Click(Sender: TObject);
  end;

  { Carries which configuration fix a "Fix" button applies, and who to tell when
    it succeeds so the window can re-read itself. }
  TDLFixInvoker = class
    strict private
      FFix     : TDiagFix     ;
      FOnFixed : TNotifyEvent ;
    public
      constructor Create(AFix: TDiagFix; AOnFixed: TNotifyEvent);
      procedure Click(Sender: TObject);
  end;

var
  GAboutForm: TDragLintAboutForm = nil;

const
  MARGIN    = 12;
  LABEL_W   = 200;
  ROW_H     = 18;
  GROUP_GAP = 14;
  BTN_W     = 232;
  BTN_H     = 27;
  BTN_GAP   = 6;
  { Help, articles and downloads live on the website; the About box points
    there so a user with a question has one place to start. }
  DL_WEBSITE_URL = 'https://www.delphi-rag-lint.com';

constructor TDLActionWrapper.Create(AProc: TDLPlainProc);
begin
  inherited Create;
  FProc:= AProc;
end;

procedure TDLActionWrapper.Click(Sender: TObject);
begin
  if Assigned(FProc) then FProc(Sender);
end;

constructor TDLTextCopier.Create(const AText: string);
begin
  inherited Create;
  FText:= AText;
end;

procedure TDLTextCopier.Click(Sender: TObject);
begin
  Clipboard.AsText:= FText;
end;

constructor TDLFixInvoker.Create(AFix: TDiagFix; AOnFixed: TNotifyEvent);
begin
  inherited Create;
  FFix    := AFix;
  FOnFixed:= AOnFixed;
end;

procedure TDLFixInvoker.Click(Sender: TObject);
var
  Cur, Prop, Err: string;
begin
  if not DescribeDiagFix(FFix, Cur, Prop) then
  begin
    IdeShowMessage('drag-lint: nothing to change -- this setting is already correct.');
    if Assigned(FOnFixed) then FOnFixed(Self);
    Exit;
  end;

  { Show the exact before/after and require consent. This writes to the user's
    registry; a "Fix" that silently rewrites a setting turns a visible warning
    into an invisible change, which is a worse state than the warning. }
  if IdeMessageDlg(
       'Change this drag-lint setting?' + sLineBreak + sLineBreak +
       'From:' + sLineBreak + '    ' + Cur + sLineBreak + sLineBreak +
       'To:'   + sLineBreak + '    ' + Prop + sLineBreak + sLineBreak +
       'The change takes effect immediately for new lookups.',
       mtConfirmation, [mbYes, mbNo], 0) <> mrYes then Exit;

  if ApplyDiagFix(FFix, Err) then
  begin
    if Assigned(FOnFixed) then FOnFixed(Self);
  end
  else
    IdeShowMessage('drag-lint: could not apply the fix -- ' + Err);
end;

{ ---- a read-only viewer for the diagnose report ---- }

{ Shown modally so the report cannot be lost behind the IDE while the user is
  copying it into an issue. }
procedure ShowTextReport(const ACaption, AText: string);
var
  Dlg   : TForm       ;
  Memo  : TMemo       ;
  Bar   : TPanel      ;
  BtnCp : TButton     ;
  BtnCl : TButton     ;
  Copier: TDLTextCopier;
begin
  Copier:= TDLTextCopier.Create(AText);
  try
    Dlg:= TForm.CreateNew(nil);
    try
      Dlg.Caption    := ACaption;
      Dlg.Width      := 1000;
      Dlg.Height     := 660;
      Dlg.Position   := poScreenCenter;
      Dlg.BorderStyle:= bsSizeable;
      ApplyIdeTheme(Dlg, TForm);

      Bar:= TPanel.Create(Dlg);
      Bar.Parent    := Dlg;
      Bar.Align     := alBottom;
      Bar.Height    := 40;
      Bar.BevelOuter:= bvNone;

      Memo:= TMemo.Create(Dlg);
      Memo.Parent    := Dlg;
      Memo.Align     := alClient;
      Memo.ScrollBars:= ssBoth;
      Memo.WordWrap  := False;
      Memo.ReadOnly  := True;
      if not ThemeCodeFont(Memo.Font, Dlg.CurrentPPI) then { the report is fixed-width text: the IDE editor font }
      begin
        Memo.Font.Name := 'Consolas';  // theme-ok: fallback outside the IDE or with no editor font -- REVIEWED 2026-12-23 IDETHEME25
        Memo.Font.Size := 9;  // theme-ok: size of the fallback / icon font above -- REVIEWED 2026-12-23 IDETHEME25
      end;
      Memo.Color     := ThemedColor(clWindow);
      Memo.Font.Color:= ThemedColor(clWindowText);
      Memo.Text      := AText;

      BtnCp:= TButton.Create(Dlg);
      BtnCp.Parent := Bar;
      BtnCp.Caption:= 'Copy to clipboard';
      BtnCp.Left   := MARGIN;
      BtnCp.Top    := 7;
      BtnCp.Width  := 150;
      BtnCp.OnClick:= Copier.Click;

      BtnCl:= TButton.Create(Dlg);
      BtnCl.Parent     := Bar;
      BtnCl.Caption    := 'Close';
      BtnCl.ModalResult:= mrOk;
      BtnCl.Cancel     := True;
      BtnCl.Default    := True;
      BtnCl.Left       := MARGIN + 160;
      BtnCl.Top        := 7;
      BtnCl.Width      := 90;

      Dlg.ShowModal;
    finally
      Dlg.Free;
    end;
  finally
    Copier.Free;
  end;
end;

{ ---- TDragLintAboutForm ---- }

constructor TDragLintAboutForm.Create(AOwner: TComponent);
begin
  { CreateNew, not Create: no .dfm exists for this form and none should. }
  inherited CreateNew(AOwner);
  Caption    := 'drag-lint -- About and Status';
  Width      := 1000;
  Height     := 720;
  Position   := poScreenCenter;
  BorderStyle:= bsSizeable;
  Constraints.MinWidth := 660;
  Constraints.MinHeight:= 440;

  FWrappers:= TList.Create;
  FRowObjs := TList.Create;

  FButtons:= TPanel.Create(Self);
  FButtons.Parent    := Self;
  FButtons.Align     := alBottom;
  FButtons.Height    := 106;
  FButtons.BevelOuter:= bvNone;

  FStatusBar:= TLabel.Create(Self);
  FStatusBar.Parent := Self;
  FStatusBar.Align  := alBottom;
  FStatusBar.Layout := tlCenter;
  FStatusBar.Height := 22;

  FScroll:= TScrollBox.Create(Self);
  FScroll.Parent     := Self;
  FScroll.Align      := alClient;
  FScroll.BorderStyle:= bsNone;
  FScroll.ParentColor:= False;

  { Theme the frame and children first, THEN paint the surfaces we own. A
    TScrollBox given a hardcoded clWindow stays white under a dark IDE theme --
    ApplyTheme does not reach a colour we set ourselves. }
  ApplyIdeTheme(Self, TDragLintAboutForm);
  FScroll.Color:= ThemedColor(clWindow);
  Color        := ThemedColor(clBtnFace);

  BuildButtons;
  FInfoRun:= TCliRunSlot.Create;
  BuildContent;
end;

destructor TDragLintAboutForm.Destroy;
var
  I: Integer;
begin
  FreeAndNil(FInfoRun);  { abandons the run in flight: its answer never reaches a dead form }
  ClearContent;   { frees FRowObjs' contents }
  if FRowObjs <> nil then FRowObjs.Free;
  if FWrappers <> nil then
  begin
    for I:= 0 to FWrappers.Count - 1 do
      TObject(FWrappers[I]).Free;
    FWrappers.Free;
  end;
  GAboutForm:= nil;
  inherited Destroy;
end;

procedure TDragLintAboutForm.ClearContent;
var
  I: Integer;
begin
  for I:= FScroll.ControlCount - 1 downto 0 do
    FScroll.Controls[I].Free;
  { Free the invokers the controls above pointed at, in this order: the buttons
    are gone first, so nothing can fire a handler into a freed object. }
  if FRowObjs <> nil then
  begin
    for I:= FRowObjs.Count - 1 downto 0 do TObject(FRowObjs[I]).Free;
    FRowObjs.Clear;
  end;
  FNextTop:= MARGIN;
end;

procedure TDragLintAboutForm.BuildContent;
begin
  { IDE-MAINTHREAD-CLI: the engine is asked off the main thread; what is on screen
    stays there until the answer can replace it. }
  FStatusBar.Caption   := '  Asking the engine...';
  FStatusBar.Font.Color:= ThemedColor(clWindowText);
  FStatusBar.Font.Style:= [];
  RefreshEngineInfo(FInfoRun, RenderContent);
end;

procedure TDragLintAboutForm.RenderContent;

  procedure RenderGroup(const ATitle: string; const ALines: TDiagLines);
  var
    Head: TLabel   ;
    Cap : TLabel   ;
    Val : TLabel   ;
    Rule: TShape   ;
    L   : TDiagLine;
  begin
    Head:= TLabel.Create(Self);
    Head.Parent    := FScroll;
    Head.Left      := MARGIN;
    Head.Top       := FNextTop;
    Head.Caption   := ATitle;
    Head.Font.Style:= [fsBold];
    Head.Font.Size := Font.Size + 1; { one point above the IDE UI font, whatever it is }
    Inc(FNextTop, 20);

    Rule:= TShape.Create(Self);
    Rule.Parent   := FScroll;
    Rule.Left     := MARGIN;
    Rule.Top      := FNextTop;
    Rule.Width    := 880;
    Rule.Height   := 1;
    Rule.Pen.Color:= ThemedColor(clBtnShadow);
    Inc(FNextTop, 8);

    for L in ALines do
    begin
      Cap:= TLabel.Create(Self);
      Cap.Parent    := FScroll;
      Cap.Left      := MARGIN + 8;
      Cap.Top       := FNextTop;
      Cap.Width     := LABEL_W;
      Cap.Caption   := L.Caption;
      Cap.Font.Color:= ThemedColor(clGrayText);

      Val:= TLabel.Create(Self);
      Val.Parent  := FScroll;
      Val.Left    := MARGIN + 8 + LABEL_W;
      Val.Top     := FNextTop;
      Val.Caption := L.Value;
      { The colour IS the message. A status screen that renders a broken
        component in the same ink as a healthy one is a screen nobody reads --
        which is how a stale library index survived months of daily use.

        Every colour goes through ThemedStatusColor, which lifts it to WCAG
        4.5:1 against the ACTIVE theme background. Raw clRed and clGreen are
        close to unreadable on a dark IDE theme, and the colour that carries the
        meaning must not be the one you cannot read. }
      case L.Severity of
        dsBad : begin Val.Font.Color:= ThemedStatusColor(clRed); Val.Font.Style:= [fsBold]; end;
        dsWarn:       Val.Font.Color:= ThemedStatusColor(clMaroon);
        dsOk  :       Val.Font.Color:= ThemedStatusColor(clGreen);
      else
        Val.Font.Color:= ThemedColor(clWindowText);
      end;

      { A finding we can correct gets a button beside it. Only settings with ONE
        unambiguous correct value are offered -- see TDiagFix. }
      if L.Fix <> dfNone then
      begin
        var FixBtn: TButton:= TButton.Create(Self);
        FixBtn.Parent  := FScroll;
        FixBtn.Caption := 'Fix';
        FixBtn.Width   := 46;
        FixBtn.Height  := ROW_H;
        FixBtn.Top     := FNextTop - 2;
        FixBtn.Left    := MARGIN + 8 + LABEL_W - 54;
        FixBtn.Hint    := 'Correct this setting (shows the change before applying)';
        FixBtn.ShowHint:= True;
        var Inv: TDLFixInvoker:= TDLFixInvoker.Create(L.Fix, DoAfterFix);
        FRowObjs.Add(Inv);
        FixBtn.OnClick := Inv.Click;
      end;

      Inc(FNextTop, ROW_H);
    end;
    Inc(FNextTop, GROUP_GAP);
  end;

var
  Conn: TDiagLines;
  Idx : TDiagLines;
  Web : TLabel;
begin
  ClearContent;
  Screen.Cursor:= crHourGlass;
  try
    Web:= TLabel.Create(Self);
    Web.Parent    := FScroll;
    Web.Left      := MARGIN;
    Web.Top       := FNextTop;
    Web.Caption   := 'For help and additional information refer to: ' + DL_WEBSITE_URL;
    Web.Font.Color:= ThemedStatusColor(clHotLight);
    Web.Font.Style:= [fsUnderline];
    Web.Cursor    := crHandPoint;
    Web.Hint      := 'Open ' + DL_WEBSITE_URL + ' in the browser';
    Web.ShowHint  := True;
    Web.OnClick   := DoOpenWebsite;
    Inc(FNextTop, ROW_H + GROUP_GAP);

    RenderGroup('Versions', DiagVersions);
    { Same author, same GitHub account, and this plugin already drives YADF --
      so "which YADF is the IDE actually loading" belongs on the one screen
      that answers that question for everything else. }
    RenderGroup('Related tools', DiagRelatedTools);

    Conn:= DiagConnections;
    RenderGroup('Connections', Conn);

    Idx:= DiagIndexes;
    RenderGroup('Indexes in use', Idx);

    RenderGroup('Configuration', DiagConfiguration);
    RenderGroup('Process'      , DiagProcess      );

    if HasProblem(Conn) or HasProblem(Idx) then
    begin
      FStatusBar.Caption   := '  Problems detected -- the red lines above are the ones that matter.';
      FStatusBar.Font.Color:= ThemedStatusColor(clRed);
      FStatusBar.Font.Style:= [fsBold];
    end
    else
    begin
      FStatusBar.Caption   := '  All resolved components look healthy.';
      FStatusBar.Font.Color:= ThemedStatusColor(clGreen);
      FStatusBar.Font.Style:= [];
    end;
  finally
    Screen.Cursor:= crDefault;
  end;
end;

procedure TDragLintAboutForm.Rebuild;
begin
  BuildContent;
end;

procedure TDragLintAboutForm.AddButton(const ACaption: string; AHandler: TNotifyEvent;
  var ALeft: Integer; var ATop: Integer);
var
  Btn: TButton;
begin
  if ALeft + BTN_W > FButtons.Width - MARGIN then
  begin
    ALeft:= MARGIN;
    Inc(ATop, BTN_H + BTN_GAP);
  end;
  Btn:= TButton.Create(Self);
  Btn.Parent := FButtons;
  Btn.Caption:= ACaption;
  Btn.Left   := ALeft;
  Btn.Top    := ATop;
  Btn.Width  := BTN_W;
  Btn.Height := BTN_H;
  Btn.OnClick:= AHandler;
  Inc(ALeft, BTN_W + BTN_GAP);
end;

procedure TDragLintAboutForm.AddProcButton(const ACaption: string; AProc: Pointer;
  var ALeft: Integer; var ATop: Integer);
var
  Wrap: TDLActionWrapper;
begin
  Wrap:= TDLActionWrapper.Create(TDLPlainProc(AProc));
  FWrappers.Add(Wrap);
  AddButton(ACaption, Wrap.Click, ALeft, ATop);
end;

procedure TDragLintAboutForm.BuildButtons;
var
  L, T: Integer;
begin
  L:= MARGIN;
  T:= 8;
  { This window's own actions first, then the seven moved off the
    "Diagnostics && Tests" menu section. Compile && Diagnose and Compile Buffer
    stayed on the menu -- they are daily actions, not diagnostics. }
  AddButton('Diagnose Current State', DoDiagnose   , L, T);
  AddButton('Copy Report'           , DoCopyReport , L, T);
  AddButton('Refresh'               , DoRefresh    , L, T);

  { Captions match the MENU captions these actions had before the move, exactly.
    Shortening them ("Run Diagnostics" for "Run Diagnostics (didSave)") broke
    every doc that named the old path and made the action harder to recognise
    for anyone who had used it for a year. The docs-sync guard's menu-path check
    caught both renames. }
  AddProcButton('Open Plugin Log'                , @InvokeOpenLog        , L, T);
  AddProcButton('Run Diagnostics (didSave)'      , @InvokeDiagnostics    , L, T);
  AddProcButton('Run AST Checks'                 , @InvokeRunAstChecks   , L, T);
  AddProcButton('Lint Buffer (Unsaved)'          , @InvokeLintBuffer     , L, T);
  AddProcButton('Copy Diagnostics (Current File)', @InvokeCopyDiagnostics, L, T);
  AddProcButton('Recover Buffer-Compile Files'   , @InvokeGhostRecover   , L, T);
  AddProcButton('Import Build Log...'            , @InvokeImportLog      , L, T);

  { Update checking is the ONE action in this window that touches the network,
    so it is a button and never something that happens because the window
    opened. An About box that blocks on a socket is an About box that hangs the
    IDE on a train. }
  AddButton('Check for Updates'      , DoCheckUpdates, L, T);
  AddButton('Website (Help)'         , DoOpenWebsite , L, T);

  AddButton('Close', DoCloseClick, L, T);
end;

{ Opens the website in the default browser. Explicit click only -- like Check
  for Updates, nothing here reaches the network because the window opened. }
procedure TDragLintAboutForm.DoOpenWebsite(Sender: TObject);
begin
  ShellExecute(0, 'open', PChar(DL_WEBSITE_URL), nil, nil, SW_SHOWNORMAL);
end;

{ Ask GitHub for the latest release of every component and report the outcome.

  ON THE UI THREAD, BUT BOUNDED. A background thread would keep the dialog
  responsive, but it would also outlive a dialog the user can close in the
  meantime -- a callback into a freed form. The check is two HTTP GETs with an
  explicit timeout each, initiated by an explicit click, so the bounded wait is
  both shorter to reason about and impossible to orphan. The cursor says it is
  working.

  UNKNOWN IS REPORTED AS UNKNOWN. Offline, rate-limited or renamed repo all
  render as "unknown", never as "up to date" -- the latter is the one answer a
  user will not re-check, and it is the answer they would act on. }
procedure TDragLintAboutForm.DoCheckUpdates(Sender: TObject);
const
  { A modal dialog is waiting. Long enough for a slow link, short enough that a
    dead one does not read as a hang. }
  CHECK_TIMEOUT_MS = 6000;
var
  C       : TDLComponentInfo;
  Tag, Err: string;
  Local   : string;
  Reason  : string;
  SB      : TStringBuilder;
  AnyNew  : Boolean;
  Bpl     : string;
begin
  SB    := TStringBuilder.Create;
  AnyNew:= False;
  Screen.Cursor:= crHourGlass;
  try
    for C in DLUpdateComponents do
    begin
      { The INSTALLED version, per component. drag-lint reports the version of
        the running BPL; YADF the version of the exe beside the registered
        wizard package. }
      if SameText(C.DisplayName, 'drag-lint') then
        Local:= PLUGIN_VERSION
      else
      begin
        Bpl  := FindKnownPackagePath('YADFOT');
        Local:= '';
        if Bpl <> '' then Local:= FileVersionOf(FindYadfTool(Bpl, 'YADF.exe'));
      end;

      Tag:= FetchLatestReleaseTag(C.Repo, CHECK_TIMEOUT_MS, Err);
      if (Tag = '') and (Err <> '') then
        SB.AppendLine(Format('%-12s unknown -- %s', [C.DisplayName, Err]))
      else
      begin
        if IsUpdateAvailable(Tag, Local, Reason) then AnyNew:= True;
        SB.AppendLine(Format('%-12s %s', [C.DisplayName, Reason]));
        if (Bpl <> '') and not SameText(C.DisplayName, 'drag-lint') then
          SB.AppendLine(Format('%-12s   installed : %s', ['', FindYadfTool(Bpl, 'YADF.exe')]));
      end;
      SB.AppendLine(Format('%-12s   releases : %s', ['', C.ReleasesUrl]));
      SB.AppendLine(Format('%-12s   changelog: %s', ['', C.ChangelogUrl]));
      SB.AppendLine('');
    end;

    if AnyNew then
      SB.AppendLine('A newer release exists. Open the releases page above to download it.')
    else
      SB.AppendLine('Nothing newer was found. Lines marked "unknown" were NOT checked ' +
                    'successfully -- they are not a clean bill of health.');

    { ShowTextReport already gives a Copy button, so the URLs above are
      copy-pasteable rather than needing a second dialog to render a link. }
    ShowTextReport('drag-lint: check for updates', SB.ToString);
  finally
    Screen.Cursor:= crDefault;
    SB.Free;
  end;
end;

procedure TDragLintAboutForm.DoRefresh(Sender: TObject);
begin
  BuildContent;
end;

const
  DIAG_LOG_TAIL_LINES = 60;

procedure TDragLintAboutForm.DoDiagnose(Sender: TObject);
begin
  FStatusBar.Caption:= '  Asking the engine...';
  RefreshEngineInfo(FInfoRun,
    procedure
    begin
      FStatusBar.Caption:= '';
      ShowTextReport('drag-lint -- diagnose current state', BuildDiagnoseReport(DIAG_LOG_TAIL_LINES));
    end);
end;

procedure TDragLintAboutForm.DoCopyReport(Sender: TObject);
begin
  FStatusBar.Caption:= '  Asking the engine...';
  RefreshEngineInfo(FInfoRun,
    procedure
    begin
      Clipboard.AsText:= BuildDiagnoseReport(DIAG_LOG_TAIL_LINES);
      FStatusBar.Caption   := '  Diagnose report copied to the clipboard.';
      FStatusBar.Font.Color:= ThemedColor(clWindowText);
      FStatusBar.Font.Style:= [];
    end);
end;

procedure TDragLintAboutForm.DoCloseClick(Sender: TObject);
begin
  Close;
end;

procedure TDragLintAboutForm.DoAfterFix(Sender: TObject);
begin
  { Re-read everything rather than just recolouring the one row: correcting
    ExePath changes which manifest resolves, which can change the library index
    reported two groups above. Showing a fixed setting beside the stale
    consequence it caused would be its own small lie. }
  BuildContent;
  FStatusBar.Caption   := '  Setting updated -- the groups above have been re-read.';
  FStatusBar.Font.Color:= ThemedStatusColor(clGreen);
  FStatusBar.Font.Style:= [];
end;

procedure ShowAboutDialog;
begin
  if GAboutForm = nil then GAboutForm:= TDragLintAboutForm.Create(nil)
  else GAboutForm.Rebuild;
  GAboutForm.Show;
  GAboutForm.BringToFront;
end;

procedure CloseAboutDialog;
begin
  if GAboutForm <> nil then
  begin
    GAboutForm.Hide;
    FreeAndNil(GAboutForm);
  end;
end;

initialization

finalization
{ TEARDOWN BRACKETING. An access violation while the IDE closes leaves NOTHING
  in the log -- the process is going away and the handler that would have said
  so is part of what is being torn down. Bracketing every finalization that
  holds an IDE notifier or interface turns that into a NAMED unit: the last
  'begin' with no matching 'end' is where it died. Cheap, and it is the only
  thing that makes a shutdown AV diagnosable after the fact. }
  DLT('teardown', 'AboutForm: finalization BEGIN');
  if GAboutForm <> nil then FreeAndNil(GAboutForm);

  DLT('teardown', 'AboutForm: finalization END');

end.
