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
  , Vcl.Controls
  , Vcl.StdCtrls
  , Vcl.ExtCtrls
  , DragLint.Plugin.Settings
  , DragLint.Plugin.OptionsFrames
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
    procedure HandleSetKey(Sender: TObject);
    procedure HandleClearKey(Sender: TObject);
    procedure HandleDryRun(Sender: TObject);
    procedure RefreshKeyStatus;
    function CredentialCall(const pAction, pStdin: string; out pOutput: string): Integer;
  protected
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
  , Vcl.Dialogs
  , DragLint.Plugin.ExeResolver
  , DragLint.Plugin.AiDescribeModel
  , DragLint.Plugin.AiDescribeIde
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
  EXIT_NONE = 1;
  PRIVACY_H = 64;

function FileOfSettings: string;
begin
  Result:= AiSettingsFilePath(GetEnvironmentVariable('APPDATA'));
end;

function NewLabel(pParent: TWinControl; const pCaption: string; pY: Integer): TLabel;
begin
  Result:= TLabel.Create(pParent);
  Result.Parent:= pParent;
  Result.SetBounds(MARGIN, pY + 4, LABEL_W, 16);
  Result.Caption:= pCaption;
end;

function NewEdit(pParent: TWinControl; pY: Integer): TEdit;
begin
  Result:= TEdit.Create(pParent);
  Result.Parent:= pParent;
  Result.SetBounds(EDIT_X, pY, EDIT_W, 22);
end;

function NewButton(pParent: TWinControl; const pCaption: string; pX, pY, pW: Integer; pClick: TNotifyEvent): TButton;
begin
  Result:= TButton.Create(pParent);
  Result.Parent:= pParent;
  Result.SetBounds(pX, pY, pW, 24);
  Result.Caption:= pCaption;
  Result.OnClick:= pClick;
end;

procedure TDLAiOptionsFrame.BuildControls;
var
  Y: Integer;
  FHolder: TPanel;
begin
  Width:= 460;
  Height:= 420;
  FHolder:= TPanel.Create(Self);
  FHolder.Parent:= Self;
  FHolder.Align:= alClient;
  FHolder.BevelOuter:= bvNone;
  Y:= MARGIN;
  FCbEnabled:= TCheckBox.Create(FHolder);
  FCbEnabled.Parent:= FHolder;
  FCbEnabled.SetBounds(MARGIN, Y, 430, 20);
  FCbEnabled.Caption:= 'Enable AI-written chart descriptions (off by default)';
  Inc(Y, ROW);
  FLblPolicy:= TLabel.Create(FHolder);
  FLblPolicy.Parent:= FHolder;
  FLblPolicy.SetBounds(MARGIN, Y, 430, 16);
  FLblPolicy.Font.Color:= clMaroon;
  Inc(Y, ROW - 6);
  NewLabel(FHolder, 'Endpoint', Y);
  FEdEndpoint:= NewEdit(FHolder, Y);
  Inc(Y, ROW);
  NewLabel(FHolder, 'Model', Y);
  FEdModel:= NewEdit(FHolder, Y);
  Inc(Y, ROW);
  FCbRemote:= TCheckBox.Create(FHolder);
  FCbRemote.Parent:= FHolder;
  FCbRemote.SetBounds(MARGIN, Y, 430, 20);
  FCbRemote.Caption:= 'Allow a remote (non-local) endpoint';
  Inc(Y, ROW);
  NewLabel(FHolder, 'Send paths', Y);
  FCbPaths:= TComboBox.Create(FHolder);
  FCbPaths.Parent:= FHolder;
  FCbPaths.Style:= csDropDownList;
  FCbPaths.SetBounds(EDIT_X, Y, 140, 22);
  FCbPaths.Items.CommaText:= 'relative,basename,none';
  Inc(Y, ROW);
  NewLabel(FHolder, 'Max tokens', Y);
  FEdMaxTok:= NewEdit(FHolder, Y);
  FEdMaxTok.Width:= 80;
  FEdMaxTok.NumbersOnly:= True;
  Inc(Y, ROW);
  NewLabel(FHolder, 'Timeout (s)', Y);
  FEdTimeout:= NewEdit(FHolder, Y);
  FEdTimeout.Width:= 80;
  FEdTimeout.NumbersOnly:= True;
  Inc(Y, ROW);
  NewLabel(FHolder, 'API key', Y);
  NewButton(FHolder, 'Set key...', EDIT_X, Y, BTN_W, HandleSetKey);
  NewButton(FHolder, 'Clear key', EDIT_X + BTN_W + MARGIN, Y, BTN_W, HandleClearKey);
  Inc(Y, ROW);
  FLblKey:= TLabel.Create(FHolder);
  FLblKey.Parent:= FHolder;
  FLblKey.SetBounds(MARGIN, Y, 430, 16);
  Inc(Y, ROW - 6);
  var Hint:= TLabel.Create(FHolder);
  Hint.Parent:= FHolder;
  Hint.SetBounds(MARGIN, Y, 430, 30);
  Hint.WordWrap:= True;
  Hint.Caption:= 'The key is stored in Windows Credential Manager. DRAGLINT_AI_KEY in the environment is only the headless '
    + 'fallback and is less secure. A local endpoint such as Ollama needs no key.';
  Inc(Y, 40);
  var Privacy:= TLabel.Create(FHolder);
  Privacy.Parent:= FHolder;
  Privacy.SetBounds(MARGIN, Y, 430, PRIVACY_H);
  Privacy.WordWrap:= True;
  Privacy.Caption:= AI_PAGE_PRIVACY_SENTENCE;
  Inc(Y, PRIVACY_H + MARGIN);
  NewButton(FHolder, 'Show what would be sent', MARGIN, Y, 170, HandleDryRun);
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
  var S:= LoadAiPageSettings(FileOfSettings);
  FCbEnabled.Checked:= S.Enabled;
  FEdEndpoint.Text:= S.Endpoint;
  FEdModel.Text:= S.Model;
  FCbRemote.Checked:= S.AllowRemote;
  FCbPaths.ItemIndex:= FCbPaths.Items.IndexOf(S.SendPaths);
  FEdMaxTok.Text:= IntToStr(S.MaxTokens);
  FEdTimeout.Text:= IntToStr(S.TimeoutSec);
  var Off:= AiDescribePolicyOff(GetEnvironmentVariable(AI_PAGE_KILL_SWITCH_ENV));
  FCbEnabled.Enabled:= not Off;
  FLblPolicy.Caption:= if Off then AI_PAGE_POLICY_TEXT else '';
  RefreshKeyStatus;
end;

procedure TDLAiOptionsFrame.Save;
begin
  var S:= LoadAiPageSettings(FileOfSettings);
  S.Enabled:= FCbEnabled.Checked;
  S.Endpoint:= Trim(FEdEndpoint.Text);
  if S.Endpoint = '' then S.Endpoint:= AI_PAGE_DEFAULT_ENDPOINT;
  S.Model:= Trim(FEdModel.Text);
  S.AllowRemote:= FCbRemote.Checked;
  if FCbPaths.ItemIndex >= 0 then S.SendPaths:= FCbPaths.Items[FCbPaths.ItemIndex];
  S.MaxTokens:= StrToIntDef(FEdMaxTok.Text, S.MaxTokens);
  S.TimeoutSec:= StrToIntDef(FEdTimeout.Text, S.TimeoutSec);
  SaveAiPageSettings(FileOfSettings, S);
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
    ShowMessage('drag-lint: the key was not stored (exit ' + IntToStr(Code) + ').' + sLineBreak + Output);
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
    ShowMessage('drag-lint: ask a Reports question first -- the preview shows the request for the latest chart.');
    Exit;
  end;
  if not ResolveEngine(Exe) or not FileExists(Exe) then
  begin
    ShowMessage('drag-lint: drag-lint.exe was not found.');
    Exit;
  end;
  { The engine reads settings.json, so the page values are saved first: the preview shows what a real run would send. }
  Save;
  RunEngineWithStdin(Exe, BuildDescribeCmdLine(Exe, Bundle, True), '', Output, DRY_TIMEOUT_MS);
  ShowTextDialog('drag-lint: what would be sent (nothing is sent)', Output);
end;

end.
