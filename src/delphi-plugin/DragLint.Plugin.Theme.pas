unit DragLint.Plugin.Theme;

{ Session 27: IDE light/dark theming, shared.

  This logic already existed, implementation-private, inside
  DragLint.Plugin.HoverForm -- where it was worked out the hard way. When the
  About window needed the same behaviour the choice was to copy it or to share
  it, and this codebase has a written record of what copying costs: DbResolver's
  own header describes two divergent DB resolvers that drifted until they
  disagreed, and this session already found a second library-path resolver doing
  the same thing. So HoverForm now delegates here rather than keeping its copy.

  THE TRAP, preserved from HoverForm's original comment because it is the whole
  reason a first attempt at theming does nothing: the RAD Studio IDE themes
  itself through IOTAIDEThemingServices, NOT the process-global VCL
  TStyleManager. `TStyleManager.IsCustomStyleActive` reads False and the global
  `StyleServices` is the light default even while the IDE is visibly dark. The
  IDE's OWN StyleServices must be pulled from the theming service and mapped
  through THAT. }

interface

uses
  System.SysUtils
  , Vcl.Forms
  , Vcl.Graphics
  ;

/// <summary>Applies the IDE's active theme to a form and its child controls.</summary>
/// <param name="AForm">The form to recolor.</param>
/// <param name="AFormClass">The form's class, registered once with the theme
/// engine so it recognises the class.</param>
/// <remarks>
/// Best-effort and fully guarded: a missing service or a theming-
/// disabled IDE leaves the form on its default colours rather than failing.
/// Main thread only.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.AboutForm.TDragLintAboutForm.Create (DragLint.Plugin.AboutForm.pas), DragLint.Plugin.CallViewWindow.TDragLintCallViewFrame.ThemeOnce (DragLint.Plugin.CallViewWindow.pas), DragLint.Plugin.Cmd.FieldRepo.ChooseOne (DragLint.Plugin.Cmd.FieldRepo.pas), DragLint.Plugin.Cmd.FieldRepo.Confirmed (DragLint.Plugin.Cmd.FieldRepo.pas), DragLint.Plugin.Cmd.FieldRepo.ShowFieldsWithLookup (DragLint.Plugin.Cmd.FieldRepo.pas) (+9 more)</para>
/// <para>Calls: DragLint.Plugin.Theme.AlreadyRegistered, DragLint.Plugin.Theme.TrackLive, DragLint.Plugin.ThemeHook.ThemeUiFont, Supports, TFormAccess</para>
/// <para>Catches: Exception (empty)</para>
/// <para>UI thread only -- touches AForm</para>
/// <seealso cref="DragLint.Plugin.Theme.AlreadyRegistered"/>
/// <seealso cref="DragLint.Plugin.Theme.TrackLive"/>
/// <seealso cref="DragLint.Plugin.ThemeHook.ThemeUiFont"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure ApplyIdeTheme(AForm: TCustomForm; AFormClass: TCustomFormClass);

/// <summary>Maps a system colour (clWindow, clWindowText, ...) through the IDE's
/// ACTIVE theme.</summary>
/// <param name="ASystemColor">A system colour constant.</param>
/// <returns>The themed colour, or ASystemColor when theming is unavailable.</returns>
/// <remarks>
/// Needed for any control that opts out of style hooking
/// (StyleElements := []) to keep custom foreground colours: such a control also
/// loses the themed BACKGROUND and would otherwise paint white under a dark
/// theme. Main thread only.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.AboutForm.TDragLintAboutForm.BuildContent (DragLint.Plugin.AboutForm.pas), DragLint.Plugin.AboutForm.TDragLintAboutForm.Create (DragLint.Plugin.AboutForm.pas), DragLint.Plugin.AboutForm.TDragLintAboutForm.DoCopyReport (DragLint.Plugin.AboutForm.pas), DragLint.Plugin.AboutForm.TDragLintAboutForm.RenderContent.RenderGroup (DragLint.Plugin.AboutForm.pas), DragLint.Plugin.CallViewWindow.TDragLintCallViewFrame.ApplyColours (DragLint.Plugin.CallViewWindow.pas) (+8 more)</para>
/// <para>Calls: Supports</para>
/// <para>Returns: ASystemColor; SS.GetSystemColor(ASystemColor)</para>
/// <para>Catches: Exception (empty)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ThemedColor(ASystemColor: TColor): TColor;

/// <summary>A status colour guaranteed readable against the themed background.</summary>
/// <param name="ABase">The intended colour, e.g. clRed for a failure.</param>
/// <returns>ABase, or a lightened/darkened variant meeting WCAG 4.5:1.</returns>
/// <remarks>
/// clRed and clGreen on a dark background fall well below readable
/// contrast, so a status screen that colour-codes severity MUST adjust or the
/// colour that carries the meaning becomes the colour you cannot read.
/// Main thread only.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.AboutForm.TDragLintAboutForm.DoAfterFix (DragLint.Plugin.AboutForm.pas), DragLint.Plugin.AboutForm.TDragLintAboutForm.RenderContent (DragLint.Plugin.AboutForm.pas), DragLint.Plugin.AboutForm.TDragLintAboutForm.RenderContent.RenderGroup (DragLint.Plugin.AboutForm.pas), DragLint.Plugin.Theme.InstallHooks (DragLint.Plugin.Theme.pas)</para>
/// <para>Calls: DRagLint.Hover.Contrast.EnsureReadable, DragLint.Plugin.Theme.ThemedColor</para>
/// <para>Returns: EnsureReadable(ABase, ThemedColor(clWindow), 4.5)</para>
/// <seealso cref="DRagLint.Hover.Contrast.EnsureReadable"/>
/// <seealso cref="DragLint.Plugin.Theme.ThemedColor"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ThemedStatusColor(ABase: TColor): TColor;

/// <summary>Registers what a form must redo when the user switches the IDE theme live.</summary>
/// <param name="AForm">A form already passed to ApplyIdeTheme; nil is ignored.</param>
/// <param name="pReapply">Re-assigns the colours the form set itself (ThemedColor results); nil clears it.</param>
/// <remarks>
/// IDETHEME25: every form passed to ApplyIdeTheme is re-themed (ApplyTheme + repaint) on
/// INTAIDEThemingServicesNotifier.ChangedTheme while it lives; a form that copied ThemedColor values into
/// its own properties also needs pReapply, or it keeps the old theme's colours. The entry goes with the
/// form (free notification). Main thread only.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.CallViewWindow.TDragLintCallViewFrame.ThemeOnce (DragLint.Plugin.CallViewWindow.pas), DragLint.Plugin.CompletionForm.TDragLintCompletionForm.CreateList (DragLint.Plugin.CompletionForm.pas), DragLint.Plugin.HoverForm.TDragLintHoverForm.CreateHover (DragLint.Plugin.HoverForm.pas), DragLint.Plugin.UsagesForm.TDragLintUsagesForm.CreateUsages (DragLint.Plugin.UsagesForm.pas)</para>
/// <para>UI thread only -- touches AForm</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure OnIdeThemeChanged(AForm: TCustomForm; const pReapply: TProc);

implementation

uses
  System.Classes
  , System.Generics.Collections
  , Winapi.Windows
  , Vcl.Themes
  , ToolsAPI
  , DRagLint.Hover.Contrast
  , System.Win.Registry
  , DragLint.Plugin.Fonts
  , DragLint.Plugin.ThemeHook
  ;

type
  TFormAccess = class(TCustomForm);

  { Drops a freed form from the live list (free notification). }
  TThemeWatch = class(TComponent)
  protected
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
  end;

  { Re-themes every live form after a live IDE theme switch. }
  TThemeNotifier = class(TNotifierObject, INTAIDEThemingServicesNotifier)
  public
    procedure ChangingTheme;
    procedure ChangedTheme;
  end;

var
  { Registering the same class twice is harmless but pointless; track the ones
    already handed to the theme engine. }
  GRegistered: array of TCustomFormClass;
  GLive         : TDictionary<TCustomForm, TProc>;
  GWatch        : TThemeWatch;
  GNotifierIndex: Integer = -1;

procedure TThemeWatch.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited Notification(AComponent, Operation);
  if (Operation = opRemove) and Assigned(GLive) and (AComponent is TCustomForm) then
    GLive.Remove(TCustomForm(AComponent));
end;

procedure TThemeNotifier.ChangingTheme;
begin
  { nothing to save: ChangedTheme re-derives every colour }
end;

procedure TThemeNotifier.ChangedTheme;
var
  Theming: IOTAIDEThemingServices;
  Pair   : TPair<TCustomForm, TProc>;
begin
  if not Assigned(GLive) or not Supports(BorlandIDEServices, IOTAIDEThemingServices, Theming) then Exit;
  for Pair in GLive.ToArray do
    try
      ThemeUiFont(TFormAccess(Pair.Key).Font, Pair.Key.PixelsPerInch);
      Theming.ApplyTheme(Pair.Key);
      if Assigned(Pair.Value) then Pair.Value();
      if Pair.Key.HandleAllocated then
        RedrawWindow(Pair.Key.Handle, nil, 0, RDW_INVALIDATE or RDW_ERASE or RDW_ALLCHILDREN or RDW_FRAME);
    except
      { one form failing to re-theme must not stop the others }
    end;
end;

procedure TrackLive(AForm: TCustomForm; const pTheming: IOTAIDEThemingServices);
begin
  if not Assigned(GLive) then GLive:= TDictionary<TCustomForm, TProc>.Create;
  if not Assigned(GWatch) then GWatch:= TThemeWatch.Create(nil);
  if GNotifierIndex < 0 then GNotifierIndex:= pTheming.AddNotifier(TThemeNotifier.Create);
  if GLive.ContainsKey(AForm) then Exit;
  GLive.Add(AForm, nil);
  AForm.FreeNotification(GWatch);
end;

procedure OnIdeThemeChanged(AForm: TCustomForm; const pReapply: TProc);
begin
  if Assigned(AForm) and Assigned(GLive) and GLive.ContainsKey(AForm) then GLive[AForm]:= pReapply;
end;

function AlreadyRegistered(AFormClass: TCustomFormClass): Boolean;
var
  C: TCustomFormClass;
begin
  Result:= False;
  for C in GRegistered do
    if C = AFormClass then Exit(True);
end;

{ The IDE user-interface font (Tools > Options > User Interface > Theme font):
  <BaseRegistryKey>\Theme FontName / FontSize, so a -r profile is honoured. ToolsAPI
  has no call for it; the IDE main form's font is the fallback. }
function IdeUiFont(out AName: string; out ASize: Integer): Boolean;
var
  Svc: IOTAServices;
  Reg: TRegistry;
begin
  AName:= '';
  ASize:= 0;
  if Supports(BorlandIDEServices, IOTAServices, Svc) then
  begin
    Reg:= TRegistry.Create(KEY_READ);
    try
      Reg.RootKey:= HKEY_CURRENT_USER;
      if Reg.OpenKeyReadOnly(Svc.GetBaseRegistryKey + '\Theme') then
      begin
        { the data type is checked first: a Read of the wrong type raises ERegistryException }
        if Reg.GetDataType('FontName') = rdString then AName:= Reg.ReadString('FontName');
        case Reg.GetDataType('FontSize') of
          rdInteger: ASize:= Reg.ReadInteger('FontSize');
          rdString : ASize:= StrToIntDef(Reg.ReadString('FontSize'), 0);
        end;
      end;
    finally
      Reg.Free;
    end;
  end;
  if Assigned(Application.MainForm) and ((AName = '') or (ASize <= 0)) then
  begin
    if AName = '' then AName:= Application.MainForm.Font.Name;
    if ASize <= 0 then ASize:= Application.MainForm.Font.Size;
  end;
  Result:= (AName <> '') and (ASize > 0);
end;

function IdeCodeFont(out AName: string; out ASize: Integer): Boolean;
begin
  Result:= GetIdeEditorFont(AName, ASize);
end;

procedure ApplyIdeTheme(AForm: TCustomForm; AFormClass: TCustomFormClass);
var
  Theming: IOTAIDEThemingServices;
begin
  try
    if AForm = nil then Exit;
    ThemeUiFont(TFormAccess(AForm).Font, AForm.PixelsPerInch);
    if not Supports(BorlandIDEServices, IOTAIDEThemingServices, Theming) then Exit;
    if not Theming.IDEThemingEnabled then Exit;
    if (AFormClass <> nil) and not AlreadyRegistered(AFormClass) then
    begin
      Theming.RegisterFormClass(AFormClass);
      SetLength(GRegistered, Length(GRegistered) + 1);
      GRegistered[High(GRegistered)]:= AFormClass;
    end;
    Theming.ApplyTheme(AForm);
    TrackLive(AForm, Theming);
  except
    { theming is best-effort -- never let it break the window it decorates }
  end;
end;

function ThemedColor(ASystemColor: TColor): TColor;
var
  Theming: IOTAIDEThemingServices;
  SS     : TCustomStyleServices  ;
begin
  Result:= ASystemColor;
  try
    if Supports(BorlandIDEServices, IOTAIDEThemingServices, Theming) and Theming.IDEThemingEnabled then
    begin
      SS:= Theming.StyleServices; { the IDE's active StyleServices, not the global one }
      if (SS <> nil) and SS.Enabled then Result:= SS.GetSystemColor(ASystemColor);
    end;
  except
    { defensive: never let theming break the caller }
  end;
end;

/// <summary>True when the IDE is currently running a dark theme.</summary>
/// <returns>True if the themed window background is dark.</returns>
/// <remarks>
/// Decided from the themed clWindow's luminance rather than a theme
/// NAME: names are not a stable contract and a user can install their own.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Calls: ColorToRGB, DragLint.Plugin.Theme.ThemedColor, GetBValue, GetGValue, GetRValue</para>
/// <para>Returns: ((GetRValue(Rgb) * 299) + (GetGValue(Rgb) * 587) + (GetBValue(Rgb) * 114)) div 1000 &lt; 128</para>
/// <seealso cref="DragLint.Plugin.Theme.ThemedColor"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IsDarkTheme: Boolean;
var
  Bg : TColor;
  Rgb: Longint;
begin
  Bg := ThemedColor(clWindow);
  Rgb:= ColorToRGB(Bg);
  { Rec. 601 luma is enough to answer "is this dark"; the precise WCAG maths
    lives in EnsureReadable, which is what actually fixes the colour. }
  Result:= ((GetRValue(Rgb) * 299) + (GetGValue(Rgb) * 587) + (GetBValue(Rgb) * 114)) div 1000 < 128;
end;

function ThemedStatusColor(ABase: TColor): TColor;
begin
  Result:= EnsureReadable(ABase, ThemedColor(clWindow), 4.5);
end;

procedure DropNotifier;
var
  Theming: IOTAIDEThemingServices;
begin
  try
    if (GNotifierIndex >= 0) and Supports(BorlandIDEServices, IOTAIDEThemingServices, Theming) then
      Theming.RemoveNotifier(GNotifierIndex);
  except
    { package unload: the IDE may already be tearing the service down }
  end;
  GNotifierIndex:= -1;
end;

procedure InstallHooks;
var
  Hooks: TThemeHooks;
begin
  Hooks.Form:= ApplyIdeTheme;
  Hooks.Color:= ThemedColor;
  Hooks.Status:= ThemedStatusColor;
  Hooks.UiFont:= IdeUiFont;
  Hooks.CodeFont:= IdeCodeFont;
  Hooks.Dark:= IsDarkTheme;
  SetThemeHooks(Hooks);
end;

initialization
  InstallHooks;

finalization
  SetThemeHooks(Default(TThemeHooks));
  DropNotifier;
  FreeAndNil(GWatch);
  FreeAndNil(GLive);

end.
