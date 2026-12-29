unit DragLint.Plugin.AiOptionsFrame;

{ Tools > Options > Third Party > drag-lint > AI description (AIDESC4, spec section 8).

  The fields live in %APPDATA%\drag-lint\settings.json (`aiDescribe`), read and written by DragLint.Plugin.AiDescribeModel.
  The API key is NOT a field: Set key... pipes it to the engine's `ai-credential set` on stdin and the engine stores it in
  Windows Credential Manager; the plugin makes no HTTP call and no Credential Manager call. The root streams from the
  DLPageFrame resource of DragLint.Plugin.OptionsFrames (the HOWTO's code-built-frame rule); every control sits on this
  frame's own holder panel. }

interface

uses
  System.Classes
  , Winapi.Messages
  , Vcl.Controls
  , Vcl.StdCtrls
  , Vcl.ExtCtrls
  , DragLint.Plugin.Settings
  , DragLint.Plugin.OptionsFrames
  , DragLint.Plugin.AiDescribeModel
  ;

type
  /// <summary>The AI description options page: switch, endpoint, model, remote, paths, key buttons, privacy sentence and
  /// "Show what would be sent".</summary>
  /// <remarks>Load/Save are overridden: this page does not use the registry settings record of its siblings. Save is a
  /// read-modify-write of the page's own fields only.</remarks>
  TDLAiOptionsFrame = class(TDLPageFrame)
  private
    FCbEnabled : TCheckBox;
    FEdEndpoint: TEdit;
    FEdModel   : TEdit;
    FCbRemote  : TCheckBox;
    FCbPaths   : TComboBox;
    FEdMaxTok  : TEdit;
    FEdTimeout : TEdit;
    FLblKey    : TLabel;
    FLblPolicy : TLabel;
    FTxtKey    : TLabel;
    FTxtPrivacy: TLabel;
    FBtnDry    : TButton;
    FRead      : TAiPageSettings; { the values Load showed }
    function Shown: TAiPageSettings;
    procedure HandleSetKey(Sender: TObject);
    procedure HandleClearKey(Sender: TObject);
    procedure HandleDryRun(Sender: TObject);
    procedure RefreshKeyStatus;
    procedure StackTexts;
    procedure CMFontChanged(var pMessage: TMessage); message CM_FONTCHANGED;
    function CredentialCall(const pAction, pStdin: string; out pOutput: string): Integer;
  protected
    /// <summary>Keeps the texts below each other on a monitor of another scaling.</summary>
    /// <param name="M">New scaling.</param>
    /// <param name="D">Old scaling.</param>
    /// <param name="isDpiChange">True when the window goes to another monitor.</param>
    procedure ChangeScale(M, D: Integer; isDpiChange: Boolean); override;
    /// <summary>The user's settings.json.</summary>
    /// <returns>Its path.</returns>
    function FilePartPath: string; override;
    /// <summary>Is a field another one than Load showed?</summary>
    /// <returns>True when one was changed.</returns>
    function FilePartEdited: Boolean; override;
    /// <summary>The member the settings are in.</summary>
    /// <returns>aiDescribe.</returns>
    function FilePartKeys: TArray<string>; override;
    /// <summary>Shows the settings of settings.json.</summary>
    /// <param name="pReadable">False switches the fields off.</param>
    procedure ShowFilePart(pReadable: Boolean); override;
    /// <summary>Creates the controls on the holder panel.</summary>
    procedure BuildControls; override;
    /// <summary>Not used (Load is overridden).</summary>
    procedure LoadControls; override;
    /// <summary>Not used (Save is overridden).</summary>
    /// <param name="ASettings">Unused: the page does not write the registry record.</param>
    procedure SaveControls(var ASettings: TDragLintSettings); override;
  public
    /// <summary>Reads settings.json into the controls.</summary>
    procedure Load; override;
    /// <summary>Writes the controls into settings.json.</summary>
    procedure Save; override;
  end;

implementation

uses
  Winapi.Windows
  , System.SysUtils
  , System.UITypes
  , Vcl.Graphics
  , DragLint.Plugin.ExeResolver
  , DragLint.Plugin.AiDescribeIde
  , DragLint.Plugin.ThemeHook
  ;

const
  MARGIN = 8;
  ROW = 26;
  LABEL_W = 110;
  EDIT_X = 124;
  EDIT_W = 320;
  BTN_W = 110;
  CRED_TIMEOUT_MS = 30000;
  DRY_TIMEOUT_MS = 60000;
  CTRL_W = 430;
  CHECK_H = 20;
  LABEL_H = 16;
  EDIT_H = 22;
  BTN_H = 24;
  LABEL_DY = 4;
  LABEL_GAP = 20;
  COMBO_W = 140;
  NUM_W = 80;
  DRY_BTN_W = 170;
  FRAME_W = 460;
  FRAME_H = 480;

function FileOfSettings: string;
begin
  Result:= AiSettingsFilePath(GetEnvironmentVariable('APPDATA'));
end;

/// <summary>The one place a control gets its pixel box: the options page is a fixed-size panel inside the IDE's own Options dialog.</summary>
procedure Place(pCtrl: TControl; pX, pY, pW, pH: Integer);
begin
  pCtrl.SetBounds(pX, pY, pW, pH);
end;

function NewLabel(pParent: TWinControl; const pCaption: string; pY: Integer): TLabel;
begin
  Result:= TLabel.Create(pParent);
  Result.Parent:= pParent;
  Place(Result, MARGIN, pY + LABEL_DY, LABEL_W, LABEL_H);
  Result.Caption:= pCaption;
end;

function NewEdit(pParent: TWinControl; pY: Integer): TEdit;
begin
  Result:= TEdit.Create(pParent);
  Result.Parent:= pParent;
  Place(Result, EDIT_X, pY, EDIT_W, EDIT_H);
end;

function NewButton(pParent: TWinControl; const pCaption: string; pX, pY, pW: Integer; pClick: TNotifyEvent): TButton;
begin
  Result:= TButton.Create(pParent);
  Result.Parent:= pParent;
  Place(Result, pX, pY, pW, BTN_H);
  Result.Caption:= pCaption;
  Result.OnClick:= pClick;
end;

/// <summary>A wrapping text that finds its own height.</summary>
function NewText(pParent: TWinControl; const pText: string; pY: Integer): TLabel;
begin
  Result:= TLabel.Create(pParent);
  Result.Parent:= pParent;
  Result.Caption:= pText;
  Place(Result, MARGIN, pY, CTRL_W, Result.Height);
  Result.Constraints.MinWidth:= CTRL_W; { an auto-sizing label gives up its width otherwise }
  Result.WordWrap:= True;
end;

{ How many lines a text needs depends on the font of the dialog, which comes after BuildControls. }
procedure TDLAiOptionsFrame.StackTexts;

  { The Options window gives the page its larger font first and scales it afterwards: the height of a text, found for
    the narrow page, was then scaled once more and left a gap. Switching AutoSize takes the height of the text again. }
  procedure Refit(pText: TLabel);
  begin
    pText.AutoSize:= False;
    pText.AutoSize:= True;
  end;

begin
  if FBtnDry = nil then Exit;
  Refit(FTxtKey);
  Refit(FTxtPrivacy);
  FTxtPrivacy.Top:= FTxtKey.Top + FTxtKey.Height + ScaleValue(MARGIN);
  FBtnDry.Top:= FTxtPrivacy.Top + FTxtPrivacy.Height + ScaleValue(MARGIN);
end;

procedure TDLAiOptionsFrame.CMFontChanged(var pMessage: TMessage);
begin
  inherited;
  StackTexts;
end;

procedure TDLAiOptionsFrame.ChangeScale(M, D: Integer; isDpiChange: Boolean);
begin
  inherited;
  StackTexts;
end;

procedure TDLAiOptionsFrame.BuildControls;
var
  Y: Integer;
  Holder: TPanel;
begin
  Width:= FRAME_W;
  Height:= FRAME_H;
  Holder:= TPanel.Create(Self);
  Holder.Parent:= Self;
  Holder.Align:= alClient;
  Holder.BevelOuter:= bvNone;
  Y:= MARGIN;
  FCbEnabled:= TCheckBox.Create(Holder);
  FCbEnabled.Parent:= Holder;
  Place(FCbEnabled, MARGIN, Y, CTRL_W, CHECK_H);
  FCbEnabled.Caption:= 'Enable AI-written chart descriptions (off by default)';
  Inc(Y, ROW);
  FLblPolicy:= TWarningLabel.Create(Holder);
  FLblPolicy.Parent:= Holder;
  Place(FLblPolicy, MARGIN, Y, CTRL_W, LABEL_H);
  Inc(Y, LABEL_GAP);
  NewLabel(Holder, 'Endpoint', Y);
  FEdEndpoint:= NewEdit(Holder, Y);
  Inc(Y, ROW);
  NewLabel(Holder, 'Model', Y);
  FEdModel:= NewEdit(Holder, Y);
  Inc(Y, ROW);
  FCbRemote:= TCheckBox.Create(Holder);
  FCbRemote.Parent:= Holder;
  Place(FCbRemote, MARGIN, Y, CTRL_W, CHECK_H);
  FCbRemote.Caption:= 'Allow a remote (non-local) endpoint';
  Inc(Y, ROW);
  NewLabel(Holder, 'Send paths', Y);
  FCbPaths:= TComboBox.Create(Holder);
  FCbPaths.Parent:= Holder;
  FCbPaths.Style:= csDropDownList;
  Place(FCbPaths, EDIT_X, Y, COMBO_W, EDIT_H);
  FCbPaths.Items.CommaText:= 'relative,basename,none';
  Inc(Y, ROW);
  NewLabel(Holder, 'Max tokens', Y);
  FEdMaxTok:= NewEdit(Holder, Y);
  FEdMaxTok.Width:= NUM_W;  // dl:ok control-fixed-bounds@77d6 -- REVIEWED 2026-12-21 AIDESC4: four-digit number box on the fixed-size options page the IDE hosts
  FEdMaxTok.NumbersOnly:= True;
  Inc(Y, ROW);
  NewLabel(Holder, 'Timeout (s)', Y);
  FEdTimeout:= NewEdit(Holder, Y);
  FEdTimeout.Width:= NUM_W;  // dl:ok control-fixed-bounds@fbae -- REVIEWED 2026-12-21 AIDESC4: three-digit number box on the fixed-size options page the IDE hosts
  FEdTimeout.NumbersOnly:= True;
  Inc(Y, ROW);
  NewLabel(Holder, 'API key', Y);
  NewButton(Holder, 'Set key...', EDIT_X, Y, BTN_W, HandleSetKey);
  NewButton(Holder, 'Clear key', EDIT_X + BTN_W + MARGIN, Y, BTN_W, HandleClearKey);
  Inc(Y, ROW);
  FLblKey:= TLabel.Create(Holder);
  FLblKey.Parent:= Holder;
  Place(FLblKey, MARGIN, Y, CTRL_W, LABEL_H);
  Inc(Y, LABEL_GAP);
  FTxtKey:= NewText(Holder, 'The key is stored in Windows Credential Manager. DRAGLINT_AI_KEY in the environment is only the headless '
    + 'fallback and is less secure. A local endpoint such as Ollama needs no key.', Y);
  FTxtPrivacy:= NewText(Holder, AI_PAGE_PRIVACY_SENTENCE, Y);
  FBtnDry:= NewButton(Holder, 'Show what would be sent', MARGIN, Y, DRY_BTN_W, HandleDryRun);
  StackTexts;
end;

procedure TDLAiOptionsFrame.LoadControls;
begin
  { Load is overridden: nothing to copy from the registry record }
end;

procedure TDLAiOptionsFrame.SaveControls(var ASettings: TDragLintSettings);
begin
  { Save is overridden: this page does not touch the registry record }
end;

procedure TDLAiOptionsFrame.Load;
begin
  ReadFilePart; { all of this page is in the file }
end;

function TDLAiOptionsFrame.FilePartKeys: TArray<string>;
begin
  Result:= [AI_SETTINGS_KEY];
end;

procedure TDLAiOptionsFrame.ShowFilePart(pReadable: Boolean);
begin
  var S:= LoadAiPageSettings(FileOfSettings);
  FCbEnabled.Checked:= S.Enabled;
  FEdEndpoint.Text:= S.Endpoint;
  FEdModel.Text:= S.Model;
  FCbRemote.Checked:= S.AllowRemote;
  FCbPaths.ItemIndex:= FCbPaths.Items.IndexOf(S.SendPaths);
  FEdMaxTok.Text:= IntToStr(S.MaxTokens);
  FEdTimeout.Text:= IntToStr(S.TimeoutSec);
  FRead:= S;
  var Off:= AiDescribePolicyOff(GetEnvironmentVariable(AI_PAGE_KILL_SWITCH_ENV));
  FCbEnabled.Enabled:= pReadable and not Off;
  for var Field: TWinControl in TArray<TWinControl>.Create(FEdEndpoint, FEdModel, FCbRemote, FCbPaths, FEdMaxTok, FEdTimeout) do
    Field.Enabled:= pReadable;
  FLblPolicy.Caption:= if Off then AI_PAGE_POLICY_TEXT else '';
  RefreshKeyStatus;
end;

function TDLAiOptionsFrame.Shown: TAiPageSettings;
begin
  var S:= FRead;
  S.Enabled:= FCbEnabled.Checked;
  S.Endpoint:= Trim(FEdEndpoint.Text);
  if S.Endpoint = '' then S.Endpoint:= AI_PAGE_DEFAULT_ENDPOINT;
  S.Model:= Trim(FEdModel.Text);
  S.AllowRemote:= FCbRemote.Checked;
  if FCbPaths.ItemIndex >= 0 then S.SendPaths:= FCbPaths.Items[FCbPaths.ItemIndex];
  S.MaxTokens:= StrToIntDef(FEdMaxTok.Text, S.MaxTokens);
  S.TimeoutSec:= StrToIntDef(FEdTimeout.Text, S.TimeoutSec);
  Result:= S;
end;

function TDLAiOptionsFrame.FilePartPath: string;
begin
  Result:= FileOfSettings;
end;

function TDLAiOptionsFrame.FilePartEdited: Boolean;
begin
  Result:= not SameAiPageSettings(Shown, FRead);
end;

procedure TDLAiOptionsFrame.Save;
begin
  if not MayWriteFile then Exit;
  var S: TAiPageSettings:= Shown;
  SaveAiPageSettings(FileOfSettings, S);
  FRead:= S;
  FilePartSaved;
end;

function TDLAiOptionsFrame.CredentialCall(const pAction, pStdin: string; out pOutput: string): Integer;
var
  Exe: string;
begin
  pOutput:= '';
  if not IsSafeEndpoint(Trim(FEdEndpoint.Text)) then
  begin
    pOutput:= 'the endpoint must be an http:// or https:// URL without spaces or quotes.';
    Exit(-1);
  end;
  if not ResolveEngine(Exe) or not FileExists(Exe) then
  begin
    pOutput:= 'drag-lint.exe was not found.';
    Exit(-1);
  end;
  Result:= RunEngineWithStdin(Exe, BuildCredentialCmdLine(Exe, pAction, Trim(FEdEndpoint.Text)), pStdin, pOutput, CRED_TIMEOUT_MS);
end;

procedure TDLAiOptionsFrame.RefreshKeyStatus;
var
  Output: string;
begin
  var Code:= CredentialCall('status', '', Output);
  FLblKey.Caption:= if Code < 0 then 'key status unknown (engine not found)' else CredentialStatusText(Code);
end;

procedure TDLAiOptionsFrame.HandleSetKey(Sender: TObject);
var
  Secret, Output: string;
begin
  if not PromptSecret('drag-lint AI description', 'API key for ' + Trim(FEdEndpoint.Text) + ' (stored in Windows Credential Manager):', Secret) then
    Exit;
  var Code:= CredentialCall('set', Secret, Output);
  if Code <> 0 then
    IdeShowMessage('drag-lint: the key was not stored (exit ' + IntToStr(Code) + ').' + sLineBreak + Output);
  RefreshKeyStatus;
end;

procedure TDLAiOptionsFrame.HandleClearKey(Sender: TObject);
var
  Output: string;
begin
  CredentialCall('clear', '', Output);
  RefreshKeyStatus;
end;

procedure TDLAiOptionsFrame.HandleDryRun(Sender: TObject);
var
  Exe, Output: string;
begin
  var Bundle:= LastBundleDir;
  if Bundle = '' then
  begin
    IdeShowMessage('drag-lint: ask a Reports question first -- the preview shows the request for the latest chart.');
    Exit;
  end;
  if not ResolveEngine(Exe) or not FileExists(Exe) then
  begin
    IdeShowMessage('drag-lint: drag-lint.exe was not found.');
    Exit;
  end;
  { The engine reads settings.json, so the page values are saved first: the preview shows what a real run would send. }
  Save;
  if FilePartEdited then Exit; { not saved, and Save said why }
  RunEngineWithStdin(Exe, BuildDescribeCmdLine(Exe, Bundle, True), '', Output, DRY_TIMEOUT_MS);
  ShowTextDialog('drag-lint: what would be sent (nothing is sent)', Output);
end;

end.
